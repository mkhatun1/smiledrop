import SwiftUI
import FirebaseAuth
import FirebaseFirestore
@MainActor
final class AuthManager: ObservableObject {
    @Published var user: User?
    @Published var isLoading = true
    @Published var hasCompletedProfile = false
    @Published var smileName = ""
    @Published var country = ""
    @Published private(set) var hasCountryCode = false
    @Published var isEmailVerified = false
    @Published private(set) var isAgeConfirmed = false
    @Published private(set) var phoneNumber: String?
    @Published private(set) var isDeletingAccount = false
    @Published var accountDeletionError: String?
    @Published private(set) var isAccountSuspended = false
    @Published private(set) var isAccountStatusVerified = false
    var isPhoneVerified: Bool {
        guard let phoneNumber else { return false }
        return !phoneNumber.isEmpty
    }
    var verifiedCountry: String? {
        guard let phoneNumber, isPhoneVerified else {
            return nil
        }
        return PhoneNumberService.shared
            .countryName(from: phoneNumber)
    }
    var isAccountReady: Bool {
        guard isAccountStatusVerified,
              !isAccountSuspended,
              isEmailVerified,
              isPhoneVerified,
              isAgeConfirmed,
              hasCompletedProfile,
              hasCountryCode,
              let verifiedCountry else {
            return false
        }
        return country == verifiedCountry
    }
    private let db = Firestore.firestore()
    private var authListener: AuthStateDidChangeListenerHandle?
    private var profileListener: ListenerRegistration?
    private var profileListenerID = UUID()
    private var observedUID: String?
    init() {
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                guard let self else { return }
                guard Auth.auth().currentUser?.uid == user?.uid else { return }
                self.isLoading = true
                if self.observedUID != user?.uid || user?.isEmailVerified != true {
                    self.stopProfileListener()
                }
                self.hasCountryCode = false
                self.user = user
                self.phoneNumber = user?.phoneNumber
                self.isEmailVerified = user?.isEmailVerified ?? false
                if let user, user.isEmailVerified {
                    //adding test code to print user email:id
//                    print("✅ Logged in UID: \(user.uid)")
//                    print("📧 Email: \(user.email ?? "No email")")
                    //----
                    do {
                        _ = try await user.getIDToken(forcingRefresh: true)
                    } catch {
                        print("Unable to refresh authentication token.")
                    }
                    guard Auth.auth().currentUser?.uid == user.uid else { return }
                    await self.loadProfile(for: user.uid)
                    guard self.user?.uid == user.uid else { return }
                } else {
                    self.isAgeConfirmed = false
                    self.hasCompletedProfile = false
                    self.smileName = ""
                    self.country = ""
                }
                self.isLoading = false
            }
        }
    }
    deinit {
        profileListener?.remove()
        if let authListener {
            Auth.auth().removeStateDidChangeListener(authListener)
        }
    }
    func createAccount(
        email: String,
        password: String
    ) async throws {
        let result = try await Auth.auth().createUser(
            withEmail: email,
            password: password
        )
        if user?.uid != result.user.uid { stopProfileListener() }
        user = result.user
        phoneNumber = result.user.phoneNumber
        isEmailVerified = result.user.isEmailVerified
        // Send verification email before granting app access.
        try await result.user.sendEmailVerification()
    }

    func signIn(
        email: String,
        password: String
    ) async throws {

        let identifier = email.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let result: AuthDataResult

        if identifier.contains("@") {

            // Standard email authentication.
            result = try await Auth.auth().signIn(
                withEmail: identifier,
                password: password
            )

        } else {

            // Smile Name authentication.
            let customToken = try await FirebaseFunctionsService.shared
                .signInWithSmileName(
                    smileName: identifier,
                    password: password
                )

            result = try await Auth.auth().signIn(
                withCustomToken: customToken
            )
        }

        if user?.uid != result.user.uid {
            stopProfileListener()
        }

        user = result.user
        phoneNumber = result.user.phoneNumber
        isEmailVerified = result.user.isEmailVerified
    }

    func refreshEmailVerification() async throws {
        guard let currentUser = Auth.auth().currentUser else { return }
        try await currentUser.reload()
        guard let refreshedUser = Auth.auth().currentUser,
              refreshedUser.uid == currentUser.uid else { return }
        _ = try await refreshedUser.getIDToken(forcingRefresh: true)
        guard Auth.auth().currentUser?.uid == refreshedUser.uid else { return }
        user = refreshedUser
        phoneNumber = refreshedUser.phoneNumber
        isEmailVerified = refreshedUser.isEmailVerified
        if refreshedUser.isEmailVerified {
            await loadProfile(for: refreshedUser.uid)
        }
    }
    func resendVerificationEmail() async throws {
        guard let currentUser = Auth.auth().currentUser,
              !currentUser.isEmailVerified else { return }
        try await currentUser.sendEmailVerification()
    }
    func resetPassword(email: String) async throws {
        try await Auth.auth().sendPasswordReset(withEmail: email)
    }
    func changePassword(
        currentPassword: String,
        newPassword: String
    ) async throws {
        guard let currentUser = Auth.auth().currentUser,
              let email = currentUser.email else {
            throw NSError(
                domain: "SmileDrop",
                code: 10,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Please sign in again."
                ]
            )
        }
        guard newPassword.count >= 8,
              newPassword != currentPassword else {
            throw NSError(
                domain: "SmileDrop",
                code: 11,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Please choose a different password with at least 8 characters."
                ]
            )
        }
        let credential = EmailAuthProvider.credential(
            withEmail: email,
            password: currentPassword
        )
        // Verify the user's current password.
        _ = try await currentUser.reauthenticate(
            with: credential
        )
        guard Auth.auth().currentUser?.uid == currentUser.uid else {
            throw NSError(
                domain: "SmileDrop",
                code: 12,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Your account session has changed. Please sign in again."
                ]
            )
        }
        // Update the password.
        try await currentUser.updatePassword(
            to: newPassword
        )
    }
    func confirmAge(dateOfBirth: Date) async throws {
        guard let uid = user?.uid else {
            throw NSError(
                domain: "SmileDrop",
                code: 22,
                userInfo: [
                    NSLocalizedDescriptionKey: "Please sign in again."
                ]
            )
        }
        guard AgeEligibility.isEligible(dateOfBirth) else {
            throw NSError(
                domain: "SmileDrop",
                code: 23,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "You must be at least 13 years old."
                ]
            )
        }
        try await FirebaseFunctionsService.shared.confirmAge(
            dateOfBirth: AgeEligibility.formattedDate(dateOfBirth)
        )
        guard user?.uid == uid else { return }
        isAgeConfirmed = true
    }
    func refreshAgeEligibility() async throws {
        guard let uid = user?.uid else {
            isAgeConfirmed = false
            return
        }
        let eligible = try await FirebaseFunctionsService.shared
            .checkAgeEligibility()
        guard user?.uid == uid else { return }
        isAgeConfirmed = eligible
    }
    private func stopProfileListener() {
        profileListener?.remove()
        profileListener = nil
        profileListenerID = UUID()
        observedUID = nil
        isAccountSuspended = false
        isAccountStatusVerified = false
    }

    private func observeAccountStatus(for uid: String) {
        guard user?.uid == uid, Auth.auth().currentUser?.uid == uid else { return }
        guard observedUID != uid || profileListener == nil else { return }
        stopProfileListener()
        observedUID = uid
        let listenerID = profileListenerID
        profileListener = db.collection("users").document(uid)
            .addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
                Task { @MainActor in
                    guard let self,
                          self.profileListenerID == listenerID,
                          self.user?.uid == uid,
                          Auth.auth().currentUser?.uid == uid else { return }
                    guard error == nil, let snapshot else {
                        self.isAccountStatusVerified = false
                        self.profileListener?.remove()
                        self.profileListener = nil
                        return
                    }
                    let status = snapshot.data()?["accountStatus"] as? String ?? "active"
                    if status != "active" {
                        self.isAccountSuspended = true
                    }
                    guard !snapshot.metadata.isFromCache else { return }
                    self.isAccountSuspended = status != "active"
                    self.isAccountStatusVerified = true
                }
            }
    }

    func retryAccountStatus() {
        guard let uid = user?.uid else { return }
        profileListener?.remove()
        profileListener = nil
        observeAccountStatus(for: uid)
    }

    func loadProfile(for uid: String) async {
        observeAccountStatus(for: uid)
        do {
            let snapshot = try await db
                .collection("users")
                .document(uid)
                .getDocument()
            let data = snapshot.data()
            guard user?.uid == uid else { return }
            smileName = data?["smileName"] as? String ?? ""
            country = data?["country"] as? String ?? ""
            hasCompletedProfile = !smileName.isEmpty
            hasCountryCode = !(data?["countryCode"] as? String ?? "").isEmpty
        } catch {
            guard user?.uid == uid else { return }
            smileName = ""
            country = ""
            hasCompletedProfile = false
            hasCountryCode = false
        }
        guard user?.uid == uid else { return }
        do {
            try await refreshAgeEligibility()
        } catch {
            guard user?.uid == uid else { return }
            isAgeConfirmed = false
            print("Unable to check age eligibility.")
        }
    }
    func saveProfile(
        smileName: String,
        country: String
    ) async throws {
        guard let user else {
            throw NSError(
                domain: "SmileDrop",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Please sign in again."
                ]
            )
        }
        guard let verifiedCountry else {
            throw NSError(
                domain: "SmileDrop",
                code: 3,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Please verify your phone number first."
                ]
            )
        }
        let response = try await FirebaseFunctionsService.shared
            .saveProfile(
                smileName: smileName.trimmingCharacters(
                    in: .whitespacesAndNewlines
                ),
                country: verifiedCountry
            )
        guard response["success"] as? Bool == true else {
            throw NSError(
                domain: "SmileDrop",
                code: 2,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "Unable to save your profile."
                ]
            )
        }
        guard self.user?.uid == user.uid else { return }
        self.smileName = response["smileName"] as? String ?? smileName
        self.country = response["country"] as? String ?? verifiedCountry
        self.hasCompletedProfile = true
        self.hasCountryCode = true
    }
    func signOut() throws {
        try Auth.auth().signOut()
        stopProfileListener()
        user = nil
        phoneNumber = nil
        isEmailVerified = false
        isAgeConfirmed = false
        hasCompletedProfile = false
        hasCountryCode = false
        smileName = ""
        country = ""
    }
    func deleteAccount(
        feedback: AccountDeletionFeedback? = nil
    ) async {
        guard !isDeletingAccount, let uid = user?.uid else {
            return
        }
        accountDeletionError = nil
        isDeletingAccount = true
        defer {
            isDeletingAccount = false
        }
        do {
            let response = try await FirebaseFunctionsService.shared
                .deleteAccount(feedback: feedback)
            guard response["success"] as? Bool == true else {
                throw NSError(
                    domain: "SmileDrop",
                    code: -1,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                            "Account deletion could not be confirmed."
                    ]
                )
            }
            guard user?.uid == uid else { return }
            try signOut()
        } catch {
            accountDeletionError = error.localizedDescription
        }
    }
    func refreshPhoneStatus() async throws {
        guard let currentUser = Auth.auth().currentUser else {
            phoneNumber = nil
            return
        }
        let uid = currentUser.uid
        try await currentUser.reload()
        guard let refreshedUser = Auth.auth().currentUser,
              refreshedUser.uid == uid,
              user?.uid == uid else {
            return
        }
        _ = try await refreshedUser.getIDToken(forcingRefresh: true)
        guard Auth.auth().currentUser?.uid == uid else { return }
        user = refreshedUser
        phoneNumber = refreshedUser.phoneNumber
    }
}
