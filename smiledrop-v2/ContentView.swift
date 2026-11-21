import SwiftUI
import FirebaseAuth
import FirebaseFirestore


// MARK: - Authentication Manager

@MainActor
final class AuthManager: ObservableObject {
    @Published var user: User?
    @Published var isLoading = true
    @Published var hasCompletedProfile = false
    @Published var smileName = ""
    @Published var country = ""
    @Published var isEmailVerified = false

    private let db = Firestore.firestore()
    private var authListener: AuthStateDidChangeListenerHandle?

    init() {
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                guard let self else { return }

                self.user = user
                self.isEmailVerified = user?.isEmailVerified ?? false

                if let user, user.isEmailVerified {
                    
                    //adding test code to print user email:id
//                    print("✅ Logged in UID: \(user.uid)")
//                    print("📧 Email: \(user.email ?? "No email")")
                    //----
                    
                    await self.loadProfile(for: user.uid)
                    guard self.user?.uid == user.uid else { return }
                } else {
                    
                    //adding test code
//                    print("❌ No user logged in")
                    //-----
                    self.hasCompletedProfile = false
                    self.smileName = ""
                    self.country = ""
                }

                self.isLoading = false
            }
        }
    }

    deinit {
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

        user = result.user
        isEmailVerified = result.user.isEmailVerified

        // Send verification email before granting app access.
        try await result.user.sendEmailVerification()
    }

    func signIn(
        email: String,
        password: String
    ) async throws {
        let result = try await Auth.auth().signIn(
            withEmail: email,
            password: password
        )

        user = result.user
        isEmailVerified = result.user.isEmailVerified
    }

    func refreshEmailVerification() async throws {
        guard let currentUser = Auth.auth().currentUser else { return }
        try await currentUser.reload()
        guard let refreshedUser = Auth.auth().currentUser else { return }
        user = refreshedUser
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

    func loadProfile(for uid: String) async {
        do {
            let snapshot = try await db.collection("users").document(uid).getDocument()
            let data = snapshot.data()

            guard user?.uid == uid else { return }
            smileName = data?["smileName"] as? String ?? ""
            country = data?["country"] as? String ?? ""
            hasCompletedProfile = !smileName.isEmpty
        } catch {
            guard user?.uid == uid else { return }
            smileName = ""
            country = ""
            hasCompletedProfile = false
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

        let response = try await FirebaseFunctionsService.shared
            .saveProfile(
                smileName: smileName.trimmingCharacters(
                    in: .whitespacesAndNewlines
                ),
                country: country.trimmingCharacters(
                    in: .whitespacesAndNewlines
                )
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
        self.country = response["country"] as? String ?? country
        self.hasCompletedProfile = true
    }


    func signOut() throws {
        try Auth.auth().signOut()
        user = nil
        isEmailVerified = false
        hasCompletedProfile = false
        smileName = ""
        country = ""
    }
}
//-------------------__

//MARK: - MESSAGE IDENTIFIER
struct SmileDropMessage: Identifiable {
    let id: String
    let senderID: String
    let senderSmileName: String
    let senderCountry: String
    let message: String
    let requestID: String
    let isRead: Bool
    let createdAt: Date?
}

//-----------------


// MARK: INBOXVIEW MANAGER

@MainActor
final class InboxManager: ObservableObject {
@Published var messages: [SmileDropMessage] = []
    @Published var isLoading = true
    @Published var errorMessage: String?
    
    @Published var newlyReceivedMessage: SmileDropMessage?

    private var hasReceivedInitialSnapshot = false
    private var knownMessageIDs: Set<String> = []
    private var listenerStartedAt = Date.distantPast
    private var celebratedMessageIDs: Set<String> = []
    
    var unreadCount: Int {
        messages.filter { !$0.isRead }.count
    }

    private let db = Firestore.firestore()
    private var listener: ListenerRegistration?

    func startListening(for recipientID: String) {
        stopListening()
        
        hasReceivedInitialSnapshot = false
        knownMessageIDs = []
        newlyReceivedMessage = nil
        
        isLoading = true
        errorMessage = nil

        print("Inbox is listening for recipientID: \(recipientID)")

        listener = db.collection("smileDrops")
            .whereField("recipientID", isEqualTo: recipientID)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self else { return }

                Task { @MainActor in
                    self.isLoading = false

                    if let error {
                        self.errorMessage = error.localizedDescription
                        print("Inbox listener error: \(error.localizedDescription)")
                        return
                    }

                    guard let documents = snapshot?.documents else {
                        self.messages = []
                        return
                    }

                    self.messages = documents.compactMap { document in
                        let data = document.data()

                        guard
                            let senderID = data["senderID"] as? String,
                            let senderSmileName = data["senderSmileName"] as? String,
                            let message = data["message"] as? String
                        else {
                            print(
                                "Smile Drop has missing fields:",
                                document.documentID,
                                data
                            )
                            return nil
                        }

                        let timestamp = data["createdAt"] as? Timestamp

                        return SmileDropMessage(
                            id: document.documentID,
                            senderID: senderID,
                            senderSmileName: senderSmileName,
                            senderCountry: data["senderCountry"] as? String ?? "",
                            message: message,
                            requestID: data["requestID"] as? String ?? "",
                            isRead: data["isRead"] as? Bool ?? false,
                            createdAt: timestamp?.dateValue()
                        )
                    }
                    .sorted {
                        ($0.createdAt ?? .distantPast) >
                        ($1.createdAt ?? .distantPast)
                    }

                    // Use server snapshots for celebration detection; cache snapshots
                    // can arrive first and otherwise hide the first real delivery.
                    if snapshot?.metadata.isFromCache == false {
                        let currentIDs = Set(self.messages.map(\.id))
                        let candidates = self.messages.filter { message in
                            guard !message.isRead,
                                  !self.celebratedMessageIDs.contains(message.id),
                                  let createdAt = message.createdAt else { return false }
                            if self.hasReceivedInitialSnapshot {
                                return !self.knownMessageIDs.contains(message.id)
                            }
                            // First server snapshot: only celebrate messages that
                            // arrived around this listener's start, not old unread mail.
                            return createdAt >= self.listenerStartedAt.addingTimeInterval(-5)
                        }
                        if let newest = candidates.first {
                            self.celebratedMessageIDs.insert(newest.id)
                            self.newlyReceivedMessage = newest
                        }
                        self.knownMessageIDs = currentIDs
                        self.hasReceivedInitialSnapshot = true
                    }
                    print("Inbox found \(self.messages.count) Smile Drops")
                }
            }
    }

    func markAsRead(_ message: SmileDropMessage) async {
        guard !message.isRead else { return }

        do {
            try await db.collection("smileDrops")
                .document(message.id)
                .updateData([
                    "isRead": true
                ])

            print("Smile Drop marked as read: \(message.id)")
        } catch {
            errorMessage = error.localizedDescription
            print("Mark-as-read error: \(error.localizedDescription)")
        }
    }

    // Deletes selected documents individually so partial failures are visible.
    func deleteMessages(ids: Set<String>) async -> [String] {
        var failedIDs: [String] = []
        for id in ids {
            do {
                try await db.collection("smileDrops").document(id).delete()
            } catch {
                failedIDs.append(id)
                print("Bulk delete failed for \(id): \(error.localizedDescription)")
            }
        }
        if !failedIDs.isEmpty {
            errorMessage = "Could not delete \(failedIDs.count) selected item(s). Please try again."
        }
        return failedIDs
    }

    func stopListening() {
        listener?.remove()
        listener = nil
        messages = []
        isLoading = false
        errorMessage = nil
        hasReceivedInitialSnapshot = false
        knownMessageIDs = []
        celebratedMessageIDs = []
        newlyReceivedMessage = nil
    }

    deinit {
        listener?.remove()
    }
    
    func deleteMessage(_ message: SmileDropMessage) async {
        do {
            try await db.collection("smileDrops")
                .document(message.id)
                .delete()

            messages.removeAll { $0.id == message.id }

        } catch {
            errorMessage = error.localizedDescription
            print("Could not delete Smile Drop:", error.localizedDescription)
        }
    }
    
}

//MARK: - APPRECIATION INBOX MANAGER
@MainActor
final class AppreciationInboxManager: ObservableObject {
    @Published var appreciations: [AppreciationMessage] = []
    @Published var isLoading = true
    @Published var errorMessage: String?

    private let db = Firestore.firestore()
    private var listener: ListenerRegistration?

    var unreadCount: Int {
        appreciations.filter { !$0.isRead }.count
    }

    func startListening(for userID: String) {
        stopListening()

        isLoading = true
        errorMessage = nil

        print("Listening for appreciations addressed to: \(userID)")

        listener = db.collection("appreciations")
            .whereField("recipientID", isEqualTo: userID)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self else { return }

                Task { @MainActor in
                    self.isLoading = false

                    if let error {
                        self.errorMessage = error.localizedDescription
                        print(
                            "Appreciation listener error:",
                            error.localizedDescription
                        )
                        return
                    }

                    let documents = snapshot?.documents ?? []

                    self.appreciations = documents.compactMap { document in
                        let data = document.data()

                        guard
                            let senderID = data["senderID"] as? String,
                            let message = data["message"] as? String
                        else {
                            print(
                                "Invalid appreciation document:",
                                document.documentID,
                                data
                            )
                            return nil
                        }

                        return AppreciationMessage(
                            id: document.documentID,
                            smileDropID: data["smileDropID"] as? String ?? "",
                            senderID: senderID,
                            senderSmileName:
                                data["senderSmileName"] as? String
                                ?? "Smile Match",
                            senderCountry:
                                data["senderCountry"] as? String ?? "",
                            message: message,
                            isRead: data["isRead"] as? Bool ?? false,
                            createdAt:
                                (data["createdAt"] as? Timestamp)?.dateValue()
                        )
                    }
                    .sorted {
                        ($0.createdAt ?? .distantPast) >
                        ($1.createdAt ?? .distantPast)
                    }

                    print(
                        "Received \(self.appreciations.count) appreciations"
                    )
                }
            }
    }

    func markAsRead(_ appreciation: AppreciationMessage) async {
        guard !appreciation.isRead else { return }

        do {
            try await db.collection("appreciations")
                .document(appreciation.id)
                .updateData([
                    "isRead": true
                ])
        } catch {
            errorMessage = error.localizedDescription
            print(
                "Could not mark appreciation as read:",
                error.localizedDescription
            )
        }
    }

    // Deletes selected documents individually so partial failures are visible.
    func deleteAppreciations(ids: Set<String>) async -> [String] {
        var failedIDs: [String] = []
        for id in ids {
            do {
                try await db.collection("appreciations").document(id).delete()
            } catch {
                failedIDs.append(id)
                print("Bulk delete failed for \(id): \(error.localizedDescription)")
            }
        }
        if !failedIDs.isEmpty {
            errorMessage = "Could not delete \(failedIDs.count) selected item(s). Please try again."
        }
        return failedIDs
    }

    func stopListening() {
        listener?.remove()
        listener = nil
        appreciations = []
    }

    deinit {
        listener?.remove()
    }
    
    func deleteAppreciation(
        _ appreciation: AppreciationMessage
    ) async {
        do {
            try await db.collection("appreciations")
                .document(appreciation.id)
                .delete()

            appreciations.removeAll {
                $0.id == appreciation.id
            }

        } catch {
            errorMessage = error.localizedDescription
            print(
                "Could not delete appreciation:",
                error.localizedDescription
            )
        }
    }
}



// MARK: - Send Kindness Manager


@MainActor
final class SendKindnessManager: ObservableObject {
    @Published var isSending = false
    @Published var successMessage: String?
    @Published var errorMessage: String?

    func submitKindness(
        message: String,
        senderID: String,
        senderSmileName: String,
        senderCountry: String,
        isCustom: Bool
    ) async {
        guard !isSending else { return }

        isSending = true
        errorMessage = nil
        successMessage = nil
        defer { isSending = false }

        do {
            let cleanMessage = try SafetyService.shared
                .validateKindnessMessage(message)

            let response = try await FirebaseFunctionsService.shared
                .sendKindness(
                    message: cleanMessage,
                    isCustom: isCustom
                )

            guard response["success"] as? Bool == true else {
                throw NSError(
                    domain: "SmileDrop",
                    code: -1,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                            "The Smile Drop could not be sent."
                    ]
                )
            }

            if response["matched"] as? Bool == true {
                successMessage =
                    "Your Smile Drop was delivered! 💙"
            } else {
                successMessage =
                    "Your Smile Drop is saved and ready to brighten someone's day. 💙"
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}



// MARK: - Send Kindness View

struct SendKindnessView: View {
    @EnvironmentObject private var authManager: AuthManager

    @ObservedObject var sendKindnessManager: SendKindnessManager

    @State private var selectedMessage: String?
    @State private var customMessage = ""
    @State private var showCustomMessage = false

    private let readyMadeMessages = [
        "You are stronger than you realize.Keep going! 💙",
        "You matter, and the world is better with you in it. ✨",
        "Whatever today brings, you do not have to face it without hope. 💖"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Send a little kindness to someone who may need it.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    ForEach(readyMadeMessages, id: \.self) { message in
                        kindnessOption(message)
                    }

                    customOption

                    if let errorMessage = sendKindnessManager.errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    if let successMessage =
                        sendKindnessManager.successMessage {

                        Text(successMessage)
                            .font(.subheadline)
                            .foregroundStyle(.green)
                    }

                    Button {
                        submitSelectedMessage()
                    } label: {
                        HStack {
                            if sendKindnessManager.isSending {
                                ProgressView()
                            }

                            Text(
                                sendKindnessManager.isSending
                                ? "Sending..."
                                : "Send Smile Drop"
                            )
                            .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(
                        sendKindnessManager.isSending ||
                        currentMessage.isEmpty
                    )
                }
                .padding()
            }
            .background(Color.blue.opacity(0.06))
            .navigationTitle("Send Kindness")
        }
    }

    private func kindnessOption(_ message: String) -> some View {
        Button {
            selectedMessage = message
            showCustomMessage = false
        } label: {
            HStack(spacing: 14) {
                Text(message)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(.primary)

                Spacer()
                
                Image(
                    systemName:
                        selectedMessage == message && !showCustomMessage
                        ? "checkmark.circle.fill"
                        : "circle"
                )
//                .font(.title2)
                .foregroundColor(.blue)


            }//close HStack
            
            .padding()
//            .background(.ultraThinMaterial)
            .background(Color.blue.opacity(0.08))
//            .clipShape(
//                RoundedRectangle(cornerRadius: 14)
//            )
            .cornerRadius(14)
        }//close label
        .buttonStyle(.plain)
    }

//    -------------------------
    
    private var customOption: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                selectedMessage = nil
                showCustomMessage = true
            } label: {
                HStack(spacing: 14) {
                    Text("Write your own kindness note ✍️")
                        .foregroundStyle(.primary)

                    Spacer()

                    Image(
                        systemName: showCustomMessage
                            ? "checkmark.circle.fill"
                            : "circle"
                    )
                    .foregroundStyle(.blue)
                }
                .padding()
                .background(Color.blue.opacity(0.08))
                .clipShape(
                    RoundedRectangle(cornerRadius: 14)
                )
            }
            .buttonStyle(.plain)
            if showCustomMessage {
                VStack(alignment: .leading, spacing: 8) {
                    Text(
                        "Keep it kind. Don't include contact information, threats, sexual content, harassment, or hate."
                    )
                    .font(.caption)
                    .foregroundStyle(.red)

                    TextField(
                        "Write a short kindness note...",
                        text: $customMessage,
                        axis: .vertical
                    )
                    .lineLimit(3...5)
                    .padding()
                    .background(.ultraThinMaterial)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 14)
                    )

                    Text("\(customMessage.count)/200")
                        .font(.caption)
                        .foregroundStyle(
                            customMessage.count > 200
                                ? Color.red
                                : Color.secondary
                        )
                        .frame(
                            maxWidth: .infinity,
                            alignment: .trailing
                        )
                }
            }
        }
    }

    private var currentMessage: String {
        if showCustomMessage {
            return customMessage
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return selectedMessage ?? ""
    }//close currentMessage Variable

    private func submitSelectedMessage() {
        guard let userID = authManager.user?.uid else {
            sendKindnessManager.errorMessage =
                "You must be signed in."
            return
        }

        let message = currentMessage

        Task {
            await sendKindnessManager.submitKindness(
                message: message,
                senderID: userID,
                senderSmileName: authManager.smileName,
                senderCountry: authManager.country,
                isCustom: showCustomMessage
            )

            if sendKindnessManager.successMessage != nil {
                selectedMessage = nil
                customMessage = ""
                showCustomMessage = false
            }//close If clause
        }//close Task
    }//close submitSelectedMessage function
}//close SendKindnessView View


// MARK: - Authentication Gate

struct ContentView: View {
    @StateObject private var authManager = AuthManager()
    var body: some View {
        Group {
            if authManager.isLoading {
                ProgressView("Loading Smile Drop...")
            } else if authManager.user != nil && !authManager.isEmailVerified {
                EmailVerificationView()
                    .environmentObject(authManager)
            } else if authManager.user != nil && !authManager.hasCompletedProfile {
                SmileNameOnboardingView()
                    .environmentObject(authManager)
            } else if authManager.user != nil {
                SmileDropMainView()
                    .environmentObject(authManager)
            } else {
                AuthenticationView()
                    .environmentObject(authManager)
            }
        }
    }
}


//-----------close customOptions variable



// MARK: - Email Verification Gate

struct EmailVerificationView: View {
    @EnvironmentObject private var authManager: AuthManager
    @State private var working = false
    @State private var notice = ""
    @State private var showNotice = false

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "envelope.badge.shield.half.filled")
                .font(.system(size: 58))
                .foregroundStyle(.blue)
            Text("Verify your email")
                .font(.title.bold())
            Text("We sent a verification link to \(authManager.user?.email ?? "your email"). Open the link, then return here.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("I've Verified My Email") {
                Task {
                    working = true
                    defer { working = false }
                    do {
                        try await authManager.refreshEmailVerification()
                        if !authManager.isEmailVerified {
                            notice = "Your email is not verified yet. Open the verification link, then try again."
                            showNotice = true
                        }
                    } catch {
                        notice = error.localizedDescription
                        showNotice = true
                    }
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(working)
            Button("Resend Verification Email") {
                Task {
                    working = true
                    defer { working = false }
                    do {
                        try await authManager.resendVerificationEmail()
                        notice = "Verification email sent. Check your inbox and spam folder."
                    } catch {
                        notice = error.localizedDescription
                    }
                    showNotice = true
                }
            }
            .disabled(working)
            Button("Sign Out") {
                do { try authManager.signOut() }
                catch {
                    notice = error.localizedDescription
                    showNotice = true
                }
            }
            .disabled(working)
        }
        .padding(28)
        .frame(maxWidth: 440)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .alert("SmileDrop", isPresented: $showNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(notice)
        }
    }
}


// MARK: - Smile Drop Celebration

struct SmileDropCelebrationView: View {
    let openAction: () -> Void
    let laterAction: () -> Void

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @State private var animate = false

    private let symbols = [
        "heart.fill", "sparkle", "star.fill",
        "heart.fill", "sparkle", "star.fill",
        "heart.fill", "sparkle", "star.fill",
        "heart.fill", "sparkle", "star.fill"
    ]

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            GeometryReader { geometry in
                ForEach(symbols.indices, id: \.self) { index in
                    Image(systemName: symbols[index])
                        .font(.system(size: CGFloat(15 + index % 4 * 5)))
                        .foregroundStyle(
                            index.isMultiple(of: 3)
                            ? Color.yellow
                            : Color.cyan
                        )
                        .position(
                            x: geometry.size.width *
                                CGFloat(index % 4 + 1) / 5,
                            y: animate
                                ? -40
                                : geometry.size.height + 40
                        )
                        .opacity(animate ? 0 : 1)
                        .animation(
                            reduceMotion
                            ? nil
                            : .easeOut(
                                duration: Double(2.2 + Double(index % 4) * 0.35)
                            )
                            .delay(Double(index) * 0.12)
                            .repeatForever(autoreverses: false),
                            value: animate
                        )
                }
            }
            .allowsHitTesting(false)

            VStack(spacing: 22) {
                Image(systemName: "heart.circle.fill")
                    .font(.system(size: 86))
                    .foregroundStyle(.blue)
                    .symbolRenderingMode(.hierarchical)
                    .scaleEffect(animate && !reduceMotion ? 1.1 : 1)
                    .animation(
                        .easeInOut(duration: 0.8)
                            .repeatForever(autoreverses: true),
                        value: animate
                    )

                Text("You received a\nSmile Drop! 💙")
                    .font(.system(
                        size: 29,
                        weight: .bold,
                        design: .rounded
                    ))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)

                Text("Someone just sent a little kindness your way.")
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)

                Button(action: openAction) {
                    Text("Open My Smile Drop")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.borderedProminent)

                Button("Maybe Later", action: laterAction)
                    .foregroundStyle(.secondary)
            }
            .padding(28)
            .frame(maxWidth: 340)
            .background(.regularMaterial)
            .clipShape(
                RoundedRectangle(cornerRadius: 28)
            )
            .shadow(
                color: .blue.opacity(0.25),
                radius: 25
            )
            .padding(.horizontal, 20)
        }
        .onAppear {
            animate = true
        }
    }
}





// MARK: - Smile Name Onboarding

struct SmileNameOnboardingView: View {
    @EnvironmentObject private var authManager: AuthManager

    @State private var smileName = ""
    @State private var country = ""
    @State private var isSaving = false
    @State private var alertMessage = ""
    @State private var showAlert = false

    private let countries = [
        "United States",
        "Canada",
        "United Kingdom",
        "India",
        "Bangladesh",
        "Japan",
        "Australia",
        "Germany",
        "France",
        "Other"
    ]

    private var cleanedSmileName: String {
        smileName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSmileNameValid: Bool {
        let pattern = "^[A-Za-z0-9_]{3,20}$"
        return cleanedSmileName.range(
            of: pattern,
            options: .regularExpression
        ) != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Text("💙")
                        .font(.system(size: 72))

                    Text("Choose your Smile Name")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundColor(.navy)
                        .multilineTextAlignment(.center)

                    Text("""
                    This is how other Smile Matches will know you.
                    Your email and real name will remain private.
                    """)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.gray)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Smile Name")
                            .font(.headline)
                            .foregroundColor(.navy)

                        TextField("Example: KindSoul", text: $smileName)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding()
//                            .background(Color.white)
                            .background(.ultraThinMaterial) //update all placeholder from white to thinMaterial
                            .cornerRadius(14)

                        Text("Use 3–20 letters, numbers, or underscores. No spaces.")
                            .font(.footnote)
                            .foregroundColor(
                                smileName.isEmpty || isSmileNameValid
                                ? .gray
                                : .red
                            )
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Country")
                            .font(.headline)
                            .foregroundColor(.navy)

                        Picker("Select your country", selection: $country) {
                            Text("Select your country")
                                .tag("")

                            ForEach(countries, id: \.self) { countryName in
                                Text(countryName)
                                    .tag(countryName)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
//                        .background(Color.white)
                        .background(.ultraThinMaterial) //update all placeholder from white to thinMaterial
                        .cornerRadius(14)
                    }

                    Button {
                        saveProfile()
                    } label: {
                        Group {
                            if isSaving {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text("Continue")
                                    .font(.headline)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                    }
                    .background(
                        isSmileNameValid && !country.isEmpty
                        ? Color.blue
                        : Color.gray.opacity(0.4)
                    )
                    .foregroundColor(.white)
                    .cornerRadius(14)
                    .disabled(
                        !isSmileNameValid ||
                        country.isEmpty ||
                        isSaving
                    )

                    Button("Sign Out") {
                        try? authManager.signOut()
                    }
                    .foregroundColor(.gray)
                }
                .padding(28)
            }
            .background(Color.blue.opacity(0.06))
            .alert("Smile Drop", isPresented: $showAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage)
            }
        }
    }

    private func saveProfile() {
        guard isSmileNameValid else {
            showError("Choose a Smile Name with 3–20 letters, numbers, or underscores.")
            return
        }

        guard !country.isEmpty else {
            showError("Please select your country.")
            return
        }

        isSaving = true

        Task {
            do {
                try await authManager.saveProfile(
                    smileName: cleanedSmileName,
                    country: country
                )
            } catch {
                showError(error.localizedDescription)
            }

            isSaving = false
        }
    }

    private func showError(_ message: String) {
        alertMessage = message
        showAlert = true
    }
}



// MARK: SMILEDROPMAIN VIEW

struct SmileDropMainView: View {

    @EnvironmentObject private var authManager: AuthManager

    @StateObject private var smileRequestManager =
        SmileRequestManager()

    @StateObject private var inboxManager =
        InboxManager()
    
    @StateObject private var appreciationInboxManager =
        AppreciationInboxManager()
    
    @StateObject private var sendKindnessManager =
        SendKindnessManager()
    @State private var celebrationMessage: SmileDropMessage?
    @State private var openedMessage: SmileDropMessage?
    
    var body: some View {
        TabView {
            homeTab
            sendKindnessTab
            inboxTab
            mySmilesTab
            profileTab
        }
        .tint(.blue)
        
        // add Firestore listner
        .task(id: authManager.user?.uid) {
            guard let userID = authManager.user?.uid else {
                smileRequestManager.stopListening()
                inboxManager.stopListening()
                appreciationInboxManager.stopListening()
                return
            }

            smileRequestManager.startListening(for: userID)
            inboxManager.startListening(for: userID)
            appreciationInboxManager.startListening(for: userID)
        }
        
        .onChange(of: inboxManager.newlyReceivedMessage?.id) { _, newID in
            guard newID != nil,
                  let message = inboxManager.newlyReceivedMessage else {
                return
            }

            celebrationMessage = message
        }
        .overlay {
            if celebrationMessage != nil {
                SmileDropCelebrationView(
                    openAction: {
                        guard let message = celebrationMessage else { return }

                        celebrationMessage = nil
                        inboxManager.newlyReceivedMessage = nil
                        openedMessage = message

                        Task {
                            await inboxManager.markAsRead(message)
                        }
                    },
                    laterAction: {
                        celebrationMessage = nil
                        inboxManager.newlyReceivedMessage = nil
                    }
                )
                .zIndex(100)
            }
        }
        .sheet(item: $openedMessage) { message in
            SmileDropMessageView(message: message)
                .environmentObject(authManager)
                .presentationDetents([.medium, .large])
        }
    }//Close body
    
    private var homeTab: some View {
        HomeView(
            smileRequestManager: smileRequestManager
        )
        .tabItem {
            Label("Home", systemImage: "house.fill")
        }
    }

    private var sendKindnessTab: some View {
        SendKindnessView(
            sendKindnessManager: sendKindnessManager
        )
        .tabItem {
            Label(
                "Send Kindness",
                systemImage: "paperplane.fill"
            )
        }
    }

    private var inboxTab: some View {
        InboxView(
//            inboxManager: inboxManager
            appreciationInboxManager: appreciationInboxManager
        )
        .tabItem {
            Label(
                "Inbox",
//                systemImage: inboxManager.unreadCount > 0
                systemImage:
                    appreciationInboxManager.unreadCount > 0
                    ? "envelope.fill"
                    : "envelope"
            )
        }
//        .badge(inboxManager.unreadCount)
        .badge(appreciationInboxManager.unreadCount)
    }

    private var mySmilesTab: some View {

        MySmilesView(
//            appreciationInboxManager: appreciationInboxManager
            inboxManager: inboxManager //moving sd messages from Inbox to MySmiles Box
        )
        .tabItem {
            Label(
                "My Smiles",
                systemImage: inboxManager.unreadCount > 0
//                systemImage: appreciationInboxManager.unreadCount > 0
                    ? "heart.fill"
                    : "heart"
            )
        }
//        .badge(appreciationInboxManager.unreadCount)
        .badge(inboxManager.unreadCount)
    }


    private var profileTab: some View {
        ProfileView()
            .tabItem {
                Label("Profile", systemImage: "person")
            }
    }
}// close old ContentView->new SmileDropMainView
    



// MARK: - Login and Registration

struct AuthenticationView: View {
    @EnvironmentObject private var authManager: AuthManager

    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""

    @State private var isCreatingAccount = false
    @State private var isWorking = false

    @State private var message = ""
    @State private var showMessage = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer(minLength: 50)

                Text("💙")
                    .font(.system(size: 72))

                Text("Smile Drop")
                    .font(.system(
                        size: 38,
                        weight: .bold,
                        design: .rounded
                    ))
                    .foregroundColor(.blue)

                Text(
                    isCreatingAccount
                    ? "Create your safe space"
                    : "Welcome back"
                )
                .font(.title2.bold())
                .foregroundColor(.navy)

                Text(
                    isCreatingAccount
                    ? "Your private login information will never be shown to other users."
                    : "Sign in to continue spreading kindness."
                )
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)
                .padding(.horizontal)

                VStack(spacing: 16) {
                    TextField("Email address", text: $email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .autocorrectionDisabled()
                        .padding()
//                        .background(Color.white)
                        .background(.ultraThinMaterial) //update all placeholder from white to thinMaterial
                        .cornerRadius(14)

                    SecureField("Password", text: $password)
                        .textContentType(
                            isCreatingAccount
                            ? .newPassword
                            : .password
                        )
                        .padding()
//                        .background(Color.white)
                        .background(.ultraThinMaterial) //update all placeholder from white to thinMaterial
                        .cornerRadius(14)

                    if isCreatingAccount {
                        SecureField(
                            "Confirm password",
                            text: $confirmPassword
                        )
                        .textContentType(.newPassword)
                        .padding()
//                        .background(Color.white)
                        .background(.ultraThinMaterial) //update all placeholder from white to thinMaterial
                        .cornerRadius(14)
                    }
                }

                Button {
                    authenticate()
                } label: {
                    Group {
                        if isWorking {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Text(
                                isCreatingAccount
                                ? "Create Account"
                                : "Sign In"
                            )
                            .font(.headline)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                }
                .background(Color.blue)
                .foregroundColor(.white)
                .cornerRadius(14)
                .disabled(isWorking)

                if !isCreatingAccount {
                    Button("Forgot Password?") {
                        resetPassword()
                    }
                    .foregroundColor(.blue)
                    .disabled(isWorking)
                }

                Button {
                    isCreatingAccount.toggle()
                    password = ""
                    confirmPassword = ""
                } label: {
                    Text(
                        isCreatingAccount
                        ? "Already have an account? Sign In"
                        : "New to Smile Drop? Create Account"
                    )
                    .font(.headline)
                }
                .foregroundColor(.navy)

                Text("""
                Your email remains private. You will choose whether \
                other users see a first name, Smile Name, or an \
                anonymous identity.
                """)
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)
                .padding(.top)
            }
            .padding(28)
        }
        .background(Color.blue.opacity(0.06))
        .alert("Smile Drop", isPresented: $showMessage) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    private func authenticate() {
        let cleanEmail = email.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !cleanEmail.isEmpty, !password.isEmpty else {
            showAlert("Please enter your email and password.")
            return
        }

        if isCreatingAccount {
            guard password.count >= 6 else {
                showAlert(
                    "Your password must contain at least 6 characters."
                )
                return
            }

            guard password == confirmPassword else {
                showAlert("The passwords do not match.")
                return
            }
        }

        isWorking = true

        Task {
            do {
                if isCreatingAccount {
                    try await authManager.createAccount(
                        email: cleanEmail,
                        password: password
                    )
                } else {
                    try await authManager.signIn(
                        email: cleanEmail,
                        password: password
                    )
                }
            } catch {
                showAlert(readableMessage(for: error))
            }

            isWorking = false
        }
    }

    private func resetPassword() {
        let cleanEmail = email.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !cleanEmail.isEmpty else {
            showAlert("Enter your email address first.")
            return
        }

        isWorking = true

        Task {
            do {
                try await authManager.resetPassword(email: cleanEmail)

                showAlert(
                    "A password reset email was sent to \(cleanEmail)."
                )
            } catch {
                showAlert(readableMessage(for: error))
            }

            isWorking = false
        }
    }

    private func showAlert(_ text: String) {
        message = text
        showMessage = true
    }

    private func readableMessage(for error: Error) -> String {
        let nsError = error as NSError

        guard let code = AuthErrorCode(
            rawValue: nsError.code
        ) else {
            return error.localizedDescription
        }

        switch code {
        case .invalidEmail:
            return "Please enter a valid email address."

        case .emailAlreadyInUse:
            return "An account already exists with this email."

        case .weakPassword:
            return "Please choose a stronger password."

        case .wrongPassword, .invalidCredential:
            return "The email or password is incorrect."

        case .userNotFound:
            return "No account was found with this email."

        case .networkError:
            return "Please check your internet connection."

        case .tooManyRequests:
            return "Too many attempts. Please wait and try again."

        default:
            return error.localizedDescription
        }
    }
}




// MARK: - REPLACE ALL SHEETS WITH A SINGLE ACTIVE SHEET

enum ActiveSheet: Identifiable {
//    case miraMessage
    case happy
    case low
    case unsure
    case sendSmileDrop
    
    var id: String {
        switch self {
//        case .miraMessage:
//            return "miraMessage"
        case .happy:
            return "happy"
        case .low:
            return "low"
        case .unsure:
            return "unsure"
        case .sendSmileDrop: return "sendSmileDrop"
        }
    }
}



// MARK: - Home

struct HomeView: View {
    @EnvironmentObject private var authManager: AuthManager
    @ObservedObject var smileRequestManager: SmileRequestManager

    private let db = Firestore.firestore()

    @State private var selectedFeeling: String?
    @State private var showSmileMatchPrompt = false
    @State private var requestErrorMessage = ""
    @State private var isShowingRequestError = false
    @State private var activeSheet: ActiveSheet?// replacing multiple sheets with a single sheet

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                Text("Smile Drop")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundColor(.blue)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 20)

                VStack(alignment: .leading, spacing: 14) {
                    Text("Hi There! 💙")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundColor(.navy)

                    Text("""
                    Everyday is a new chance
                    to be kind, to grow, and
                    to make a difference.
                    """)
                    .font(.title3)
                    .foregroundColor(.gray)

                    Text("You’ve got this! ✨")
                        .font(.title3.bold())
                        .foregroundColor(.blue)
                }
                .padding(.horizontal, 28)

                // replacing old mira message match found loop with smile request manager loop StatusCard
                if smileRequestManager.activeRequest != nil {
                    FindingStatusCard {
                        cancelMatchSearch()
                    }
                } else {
                    FeelingSelectionCard(
                        selectedFeeling: $selectedFeeling,
                        showSmileMatchPrompt: $showSmileMatchPrompt,
                        openHappySheet: {
                            activeSheet = .happy
                        },
                        openLowSheet: {
                            activeSheet = .low
                        },
                        openUnsureSheet: {
                            activeSheet = .unsure
                        }
                    )
                }

                Text("""
                Your feelings and privacy are always important to us. \
                This is a safe space. 💙
                """)
                .font(.subheadline)
                .foregroundColor(.navy)
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color.blue.opacity(0.08))
                .cornerRadius(18)
                .padding(.horizontal)

                Spacer()
            }
            .padding(.bottom, 30)
        }
        .background(Color.blue.opacity(0.06))
//        .alert(
//            "Would you like us to find your Smile Match? 💙",
//            isPresented: $showSmileMatchPrompt
//        ) {
//            Button("Yes, find my Smile Match") {
//                beginMatchSearch()
//            }
//
//            Button("Maybe later", role: .cancel) {
//                selectedFeeling = nil
//            }
//        } message: {
//            Text("""
//            We'll reach out to someone who might send you a few \
//            words of encouragement.
//            """)
//        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {

            case .happy:
                HappyView {
                    // Open the sending flow after HappyView closes.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        activeSheet = .sendSmileDrop
                    }
                }
                .presentationDetents([.medium])
                
            case .low:
                LowView {
                    activeSheet = nil
                    beginMatchSearch()
                }
                .presentationDetents([.medium])

            case .unsure:
                UnsureView {
                    activeSheet = nil
                    beginMatchSearch()
                }
                .presentationDetents([.medium])

            case .sendSmileDrop:
                SendSmileDropView {
                    activeSheet = nil
                    selectedFeeling = nil
                }
                .presentationDetents([.large])
            }
        }//close sheet
        .alert("Smile Drop", isPresented: $isShowingRequestError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(requestErrorMessage)
        }
    }//close body

    //Updated matchsearch func. replace old MiraMessage part with SmileRequestManager
   
    private func beginMatchSearch() {
        guard authManager.user != nil else {
            showRequestError(
                "Please sign in again before requesting a Smile Match."
            )
            return
        }

        guard smileRequestManager.activeRequest == nil else {
            showRequestError(
                "You already have an active Smile Match request."
            )
            return
        }

        let feeling = selectedFeeling ?? "low"

        Task {
            do {
                let response = try await FirebaseFunctionsService.shared
                    .createSmileRequest(feeling: feeling)

                guard response["success"] as? Bool == true,
                      response["requestId"] as? String != nil else {
                    throw NSError(
                        domain: "SmileDrop",
                        code: -1,
                        userInfo: [
                            NSLocalizedDescriptionKey:
                                "Your Smile Match request could not be created."
                        ]
                    )
                }

                // SmileRequestManager observes waiting requests.
                // A matched Smile Drop will appear in the Inbox.

            } catch {
                selectedFeeling = nil
                showRequestError(error.localizedDescription)
            }
        }
    }

//}

//    //Match with available SD
//    @MainActor
//    private func matchAvailableKindness(
//        requestID: String,
//        requesterID: String
//    ) async {
//
//        do {
//            let snapshot = try await db.collection("kindnessPool")
//                .whereField("status", isEqualTo: "available")
//                .limit(to: 25)
//                .getDocuments()
//
////            // Do not send someone's own pooled Smile Drop back to them.
////            let eligibleMessages = snapshot.documents.filter { document in
////                let senderID =
////                    document.data()["senderID"] as? String ?? ""
////
////                return !senderID.isEmpty &&
////                       senderID != requesterID
////            }
////
////            guard let selectedPoolMessage =
////                    eligibleMessages.randomElement()
////            else {
////                print("No pooled Smile Drops currently available.")
////                return
////            }
//
//            //adding updated code to refelect blocked user cheking
//            var eligibleMessages: [QueryDocumentSnapshot] = []
//
//            for document in snapshot.documents {
//
//                let senderID =
//                    document.data()["senderID"] as? String ?? ""
//
//                guard
//                    !senderID.isEmpty,
//                    senderID != requesterID
//                else {
//                    continue
//                }
//
//                let blocked =
//                    try await SafetyService.shared.usersAreBlocked(
//                        userA: requesterID,
//                        userB: senderID
//                    )
//
//                if !blocked {
//                    eligibleMessages.append(document)
//                }
//            }
//
//            guard let selectedPoolMessage =
//                    eligibleMessages.randomElement()
//            else {
//                print(
//                    "No eligible pooled Smile Drops are available."
//                )
//                return
//            }//------

//            let poolReference = db.collection("kindnessPool")
//                .document(selectedPoolMessage.documentID)
//
//            let requestReference = db.collection("smileRequests")
//                .document(requestID)
//
//            let smileDropReference = db.collection("smileDrops")
//                .document()
//
//            try await db.runTransaction { transaction, errorPointer in
//                do {
//                    let latestPool =
//                        try transaction.getDocument(poolReference)
//
//                    let latestRequest =
//                        try transaction.getDocument(requestReference)
//
//                    guard
//                        let poolData = latestPool.data(),
//                        poolData["status"] as? String == "available"
//                    else {
//                        throw NSError(
//                            domain: "SmileDrop",
//                            code: 20,
//                            userInfo: [
//                                NSLocalizedDescriptionKey:
//                                    "That pooled Smile Drop is no longer available."
//                            ]
//                        )
//                    }
//
//                    guard
//                        latestRequest.data()?["status"] as? String
//                            == "waiting"
//                    else {
//                        throw NSError(
//                            domain: "SmileDrop",
//                            code: 21,
//                            userInfo: [
//                                NSLocalizedDescriptionKey:
//                                    "This Smile Drop request is no longer waiting."
//                            ]
//                        )
//                    }
//
//                    guard
//                        let message =
//                            poolData["message"] as? String,
//                        let senderID =
//                            poolData["senderID"] as? String
//                    else {
//                        throw NSError(
//                            domain: "SmileDrop",
//                            code: 22,
//                            userInfo: [
//                                NSLocalizedDescriptionKey:
//                                    "The stored Smile Drop is invalid."
//                            ]
//                        )
//                    }
//
//                    // Create the actual delivered Smile Drop.
//                    transaction.setData([
//                        "requestID": requestID,
//                        "senderID": senderID,
//                        "senderSmileName":
//                            poolData["senderSmileName"] as? String
//                            ?? "Smile Match",
//                        "senderCountry":
//                            poolData["senderCountry"] as? String
//                            ?? "",
//                        "recipientID": requesterID,
//                        "message": message,
//                        "isRead": false,
//                        "source": "kindnessPool",
//                        "kindnessPoolID":
//                            selectedPoolMessage.documentID,
//                        "createdAt":
//                            FieldValue.serverTimestamp()
//                    ], forDocument: smileDropReference)
//
//                    // Mark the request as fulfilled.
//                    transaction.updateData([
//                        "status": "matched",
//                        "smileDropID":
//                            smileDropReference.documentID,
//                        "kindnessPoolID":
//                            selectedPoolMessage.documentID,
//                        "matchedAt":
//                            FieldValue.serverTimestamp()
//                    ], forDocument: requestReference)
//
//                    // Mark pooled message as used.
//                    transaction.updateData([
//                        "status": "used",
//                        "recipientID": requesterID,
//                        "requestID": requestID,
//                        "smileDropID":
//                            smileDropReference.documentID,
//                        "usedAt":
//                            FieldValue.serverTimestamp()
//                    ], forDocument: poolReference)
//
//                    return nil
//
//                } catch {
//                    errorPointer?.pointee = error as NSError
//                    return nil
//                }
//            }
//
//            print("✅ Stored Smile Drop delivered from kindnessPool")
//
//        } catch {
//            print(
//                "❌ Could not match pooled Smile Drop:",
//                error.localizedDescription
//            )
//        }
//    }//Close availableKindness function
//
    
    //Updated cancelMatchsearch with smilerequestManager
    private func cancelMatchSearch() {
        guard let requestID = smileRequestManager.activeRequest?.id else {
            selectedFeeling = nil
            return
        }

        Task {
            do {
                try await db.collection("smileRequests")
                    .document(requestID)
                    .delete()

                await MainActor.run {
                    selectedFeeling = nil
                }

                /*
                 SmileRequestManager will detect that the request
                 was deleted and set activeRequest to nil.
                 */
            } catch {
                await MainActor.run {
                    showRequestError(error.localizedDescription)
                }
            }
        }
    }

    private func showRequestError(_ message: String) {
        requestErrorMessage = message
        isShowingRequestError = true
    }
}//close HomeView


// MARK: - Feeling selection

struct FeelingSelectionCard: View {
    @Binding var selectedFeeling: String?
    @Binding var showSmileMatchPrompt: Bool
//    @Binding var showHappyPopup: Bool
//    @Binding var showUnsurePopup: Bool
    let openHappySheet: () -> Void
    let openLowSheet: () -> Void
    let openUnsureSheet: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Text("How are you feeling today?")
                .font(.title.bold())
                .foregroundColor(.navy)
            
            Text("Your feeling helps us find the right kindness for you. 💙")
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)
            
            Text("Please choose one to continue")
                .font(.headline)
                .foregroundColor(.blue)
            
            HStack(spacing: 12) {
                FeelingCard(
                    title: "I’m feeling\nvery happy",
                    emoji: "😊",
                    color: .green,
                    selected: selectedFeeling == "happy"
                ) {
                    selectedFeeling = "happy"
                    openHappySheet()
                }
                
                FeelingCard(
                    title: "I’m feeling\na little low",
                    emoji: "😐",
                    color: .orange,
                    selected: selectedFeeling == "low"
                ) {
                    selectedFeeling = "low"
                    openLowSheet()
                }
                
                FeelingCard(
                    title: "I’m feeling\nunsure",
                    emoji: "😕",
                    color: .blue,
                    selected: selectedFeeling == "unsure"
                ) {
                    selectedFeeling = "unsure"
                    openUnsureSheet()
                }
            } // close HStack
        } //close VStack
        
        .padding()
        .background(Color.white)
        .cornerRadius(24)
        .shadow(
            color: .blue.opacity(0.12),
            radius: 16,
            x: 0,
            y: 8
        )
        .padding(.horizontal)
    } //Close body
}//close FeelingSelectionCard



// MARK: HAPPY CARD

struct HappyView: View {
    @Environment(\.dismiss) private var dismiss

    let onSendSmileDrop: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Text("😊")
                .font(.system(size: 70))

            Text("That's wonderful!")
                .font(.title.bold())
                .foregroundColor(.navy)

            Text("Your happiness might be exactly what someone else needs today.")
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)

            Button("Send a Smile Drop") {
                dismiss()
                onSendSmileDrop()
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(14)

            Button("Maybe Later") {
                dismiss()
            }
            .foregroundColor(.gray)
        }//<-close Vstack
        .padding()
    }//<-close body
}// <- close HappyView

// MARK: - Smile Request Model

struct SmileRequest: Identifiable {
    let id: String
    let feeling: String
    let status: String
    let createdAt: Date?
}


// MARK: - Smile Request Manager

@MainActor
final class SmileRequestManager: ObservableObject {
    @Published var activeRequest: SmileRequest?
    @Published var isLoading = true
    @Published var errorMessage: String?

    private let db = Firestore.firestore()
    private var listener: ListenerRegistration?

    func startListening(for userID: String) {
        stopListening()

        isLoading = true
        errorMessage = nil

        listener = db.collection("smileRequests")
            .whereField("requesterID", isEqualTo: userID)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self else { return }

                Task { @MainActor in
                    self.isLoading = false

                    if let error {
                        self.errorMessage = error.localizedDescription
                        print(
                            "Smile request listener error:",
                            error.localizedDescription
                        )
                        return
                    }

                    let requests = snapshot?.documents.compactMap {
                        document -> SmileRequest? in

                        let data = document.data()
                        let status = data["status"] as? String ?? ""

                        guard status == "waiting" else {
                            return nil
                        }

                        return SmileRequest(
                            id: document.documentID,
                            feeling: data["feeling"] as? String ?? "",
                            status: status,
                            createdAt: (data["createdAt"] as? Timestamp)?
                                .dateValue()
                        )
                    } ?? []

                    self.activeRequest = requests.sorted {
                        ($0.createdAt ?? .distantPast) >
                        ($1.createdAt ?? .distantPast)
                    }
                    .first
                }
            }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
        activeRequest = nil
    }

    deinit {
        listener?.remove()
    }
}



// MARK: SMILEDROP VIEW

struct SendSmileDropView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var authManager: AuthManager

    let onFinished: () -> Void

    @State private var selectedMessage: String?
    @State private var customMessage = ""
    @State private var isCustomMessage = false

    @State private var isSending = false
    @State private var deliveryStatus: DeliveryStatus?
    @State private var errorMessage = ""
    @State private var showError = false

    private enum DeliveryStatus {
        case delivered
        case saved
    }

    private let messageOptions = [
        "You are stronger than you realize. Keep going! 💙",
        "I hope something wonderful finds you today. 😊",
        "Take things one step at a time. You’ve got this! ✨",
        "Someone out here believes in you. 🌎"
    ]

    private var currentMessage: String {
        if isCustomMessage {
            return customMessage.trimmingCharacters(
                in: .whitespacesAndNewlines
            )
        }
        return selectedMessage ?? ""
    }

    private var canSend: Bool {
        !isSending &&
        deliveryStatus == nil &&
        !currentMessage.isEmpty &&
        currentMessage.count <= 200
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                if let deliveryStatus {
                    confirmation(for: deliveryStatus)
                } else {
                    messageSelection
                }
            }
            .padding(24)
        }
        .background(Color.blue.opacity(0.06))
        .alert("Smile Drop", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    private var messageSelection: some View {
        VStack(spacing: 20) {
            Text("💙")
                .font(.system(size: 65))

            Text("Share your happiness")
                .font(.title.bold())
                .foregroundStyle(.primary)

            Text(
                "Choose a message of kindness. We'll deliver it to someone waiting for encouragement, or save it for someone who needs it later."
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)

            ForEach(messageOptions, id: \.self) { message in
                Button {
                    selectedMessage = message
                    isCustomMessage = false
                    customMessage = ""
                } label: {
                    HStack(spacing: 12) {
                        Text(message)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(.primary)

                        Spacer()

                        Image(
                            systemName:
                                selectedMessage == message &&
                                !isCustomMessage
                                ? "checkmark.circle.fill"
                                : "circle"
                        )
                        .foregroundStyle(.blue)
                    }
                    .padding()
                    .background(Color.blue.opacity(0.08))
                    .clipShape(
                        RoundedRectangle(cornerRadius: 14)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isSending)
            }

            Button {
                selectedMessage = nil
                isCustomMessage = true
            } label: {
                HStack {
                    Text("Write my own kindness note ✍️")
                        .foregroundStyle(.primary)

                    Spacer()

                    Image(
                        systemName: isCustomMessage
                        ? "checkmark.circle.fill"
                        : "circle"
                    )
                    .foregroundStyle(.blue)
                }
                .padding()
                .background(Color.blue.opacity(0.08))
                .clipShape(
                    RoundedRectangle(cornerRadius: 14)
                )
            }
            .buttonStyle(.plain)
            .disabled(isSending)

            if isCustomMessage {
                VStack(alignment: .leading, spacing: 8) {
                    Text(
                        "Keep it kind. Don't include contact information, threats, sexual content, harassment, or hate."
                    )
                    .font(.caption)
                    .foregroundStyle(.red)

                    TextField(
                        "Write a short kindness note...",
                        text: $customMessage,
                        axis: .vertical
                    )
                    .lineLimit(3...5)
                    .padding()
                    .background(.ultraThinMaterial)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 14)
                    )
                    .disabled(isSending)

                    Text("\(customMessage.count)/200")
                        .font(.caption)
                        .foregroundStyle(
                            customMessage.count > 200
                            ? Color.red
                            : Color.secondary
                        )
                        .frame(
                            maxWidth: .infinity,
                            alignment: .trailing
                        )
                }
            }

            Button {
//                //adding debug codes
//                showErrorMessage("TEST: Send Smile Drop button was tapped.")
//
//                print("🔵 TEST: Send Smile Drop button tapped")//end debug code
                
                Task {
                    await sendSmileDrop()
                }
            } label: {
                HStack(spacing: 10) {
                    if isSending {
                        ProgressView()
                            .tint(.white)
                    }

                    Text(
                        isSending
                        ? "Sending..."
                        : "Send Smile Drop"
                    )
                    .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding()
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canSend)

            Button("Maybe Later") {
                dismiss()
            }
            .foregroundStyle(.secondary)
            .disabled(isSending)
        }
    }

    private func confirmation(
        for status: DeliveryStatus
    ) -> some View {
        VStack(spacing: 24) {
            Text("💙")
                .font(.system(size: 72))

            Text(
                status == .delivered
                ? "Your Smile Drop was delivered!"
                : "Your kindness is waiting!"
            )
            .font(.title.bold())
            .multilineTextAlignment(.center)

            Text(
                status == .delivered
                ? "Your message has reached someone who requested encouragement."
                : "Your message is safely saved and will be shared when an eligible Smile Match is found."
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)

            Button("Done") {
                dismiss()
                onFinished()
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue)
            .foregroundStyle(.white)
            .clipShape(
                RoundedRectangle(cornerRadius: 14)
            )
        }
    }

    @MainActor
    private func sendSmileDrop() async {
        guard !isSending else { return }

        guard authManager.user != nil else {
            showErrorMessage("Please sign in again.")
            return
        }

        let message: String

        do {
            message = try SafetyService.shared
                .validateKindnessMessage(currentMessage)
        } catch {
            showErrorMessage(error.localizedDescription)
            return
        }

        isSending = true
        defer { isSending = false }

        do {
            let response = try await FirebaseFunctionsService.shared
                .sendKindness(
                    message: message,
                    isCustom: isCustomMessage
                )

            guard response["success"] as? Bool == true else {
                throw NSError(
                    domain: "SmileDrop",
                    code: -1,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                            "Unable to send your Smile Drop."
                    ]
                )
            }

            deliveryStatus =
                response["matched"] as? Bool == true
                ? .delivered
                : .saved

        } catch {
            showErrorMessage(error.localizedDescription)
        }
    }

    @MainActor
    private func showErrorMessage(_ message: String) {
        errorMessage = message
        showError = true
    }
}

// MARK: LOW CARD

struct LowView: View {
    @Environment(\.dismiss) private var dismiss

    let onFindSmileMatch: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Text("💙")
                .font(.system(size: 70))

            Text("It's okay to feel low.")
                .font(.title.bold())
                .foregroundColor(.navy)

            Text("You don't have to face every difficult moment alone. A little kindness can make a difference.")
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)

            Button("Find my Smile Match") {
                dismiss()
                onFindSmileMatch()
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(14)

            Button("Maybe Later") {
                dismiss()
            }
            .foregroundColor(.gray)
        }
        .padding()
    }
}





// MARK: UNSURE CARD
struct UnsureView: View {

    @Environment(\.dismiss) var dismiss

    let onFindSmileMatch: () -> Void

    var body: some View {

        VStack(spacing:24){

            Text("💙")
                .font(.system(size:70))

            Text("Hang in there.")
                .font(.title.bold())

            Text("""
You don't have to have everything figured out today.

You're doing better than you think.
""")
            .multilineTextAlignment(.center)

            Button("Find my Smile Match") {
                dismiss()
                onFindSmileMatch()
            }
            
            .frame(maxWidth:.infinity)
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(14)

            Button("Maybe Later"){
                dismiss()
            }

        } //<- close VStack
        .padding()
    } //<- close body
} //<- close UnsureView




// MARK FEELINGCARD

struct FeelingCard: View {
    let title: String
    let emoji: String
    let color: Color
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 14) {
                Text(emoji)
                    .font(.system(size: 42))

                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .multilineTextAlignment(.center)
                    .foregroundColor(color)

                Circle()
                    .stroke(
                        selected ? color : Color.gray.opacity(0.5),
                        lineWidth: 2
                    )
                    .frame(width: 24, height: 24)
                    .overlay {
                        Circle()
                            .fill(selected ? color : Color.clear)
                            .frame(width: 12, height: 12)
                    }
                } //<- close VStack
                .padding()
                .frame(maxWidth: .infinity, minHeight: 170)
                .background(color.opacity(0.08))
                .cornerRadius(18)
                .overlay {
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(
                            selected ? color : color.opacity(0.25),
                            lineWidth: 1.5
                        )
                }
        } //<- close Button action
        .buttonStyle(.plain)
    } //<- clsoe body
}//<- close FeelingCard


// MARK: - Finding status

struct FindingStatusCard: View {
    let cancelAction: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Text("🌎")
                .font(.system(size: 70))

            Text("Finding your Smile Match...")
                .font(.title.bold())
                .foregroundColor(.navy)
                .multilineTextAlignment(.center)

            Text("""
            We’re reaching out to someone who may send you a few \
            words of encouragement.
            """)
            .multilineTextAlignment(.center)
            .foregroundColor(.gray)

            Text("We’ll let you know when we find your match. 💙")
                .font(.headline)
                .multilineTextAlignment(.center)
                .foregroundColor(.blue)

            Button("Cancel Request") {
                cancelAction()
            }
            .font(.headline)
            .foregroundColor(.red)
            .padding(.top, 6)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color.white)
        .cornerRadius(24)
        .shadow(
            color: .blue.opacity(0.12),
            radius: 16,
            x: 0,
            y: 8
        )
        .padding(.horizontal)
    }
}


// MARK: - Match found

struct MatchFoundCard: View {
    let openAction: () -> Void
    let laterAction: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Text("💙")
                .font(.system(size: 64))

            Text("We found your Smile Match!")
                .font(.title.bold())
                .foregroundColor(.navy)
                .multilineTextAlignment(.center)

            Text("Mira from Japan 🇯🇵 has sent you a Smile Drop.")
                .font(.headline)
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)

            Text("Would you like to open it?")
                .foregroundColor(.navy)

            Button("Open Smile Drop") {
                openAction()
            }
            .font(.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue)
            .cornerRadius(14)

            Button("Maybe Later") {
                laterAction()
            }
            .foregroundColor(.gray)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Color.white)
        .cornerRadius(24)
        .shadow(
            color: .blue.opacity(0.12),
            radius: 16,
            x: 0,
            y: 8
        )
        .padding(.horizontal)
    }
}





//MARK: - APPRECIATION INDENTIFIER
struct AppreciationMessage: Identifiable {
    let id: String
    let smileDropID: String
    let senderID: String
    let senderSmileName: String
    let senderCountry: String
    let message: String
    let isRead: Bool
    let createdAt: Date?
}

// MARK: - Appreciation Manager

@MainActor
final class AppreciationManager: ObservableObject {
    @Published var isSending = false
    @Published var sentAppreciation: String?
    @Published var errorMessage: String?

    private let db = Firestore.firestore()

    func loadAppreciation(for smileDropID: String) async {
        errorMessage = nil

        do {
            let document = try await db.collection("appreciations")
                .document(smileDropID)
                .getDocument()

            sentAppreciation = document.data()?["message"] as? String
        } catch {
            errorMessage = error.localizedDescription
            print(
                "Load appreciation error:",
                error.localizedDescription
            )
        }
    }

    func sendAppreciation(
        smileDrop: SmileDropMessage,
        appreciationText: String,
        currentUserID: String,
        currentSmileName: String,
        currentCountry: String
    ) async {
        guard sentAppreciation == nil else {
            return
        }

        isSending = true
        errorMessage = nil

        do {
            try await db.collection("appreciations")
                .document(smileDrop.id)
                .setData([
                    "smileDropID": smileDrop.id,
                    "requestID": smileDrop.requestID,

                    "senderID": currentUserID,
                    "senderSmileName": currentSmileName,
                    "senderCountry": currentCountry,

                    "recipientID": smileDrop.senderID,

                    "message": appreciationText,
                    "isRead": false,
                    "createdAt": FieldValue.serverTimestamp()
                ])

            sentAppreciation = appreciationText

            print(
                "Appreciation sent to:",
                smileDrop.senderID
            )
        } catch {
            errorMessage = error.localizedDescription
            print(
                "Send appreciation error:",
                error.localizedDescription
            )
        }

        isSending = false
    }
}


// MARK: - UPDATED Inbox VIEW

struct InboxView: View {
    @ObservedObject var appreciationInboxManager:
        AppreciationInboxManager

    @State private var selectedAppreciation:
        AppreciationMessage?
    @State private var appreciationToDelete: AppreciationMessage?
    
    @State private var isSelecting = false
    @State private var selectedIDs: Set<String> = []
    @State private var showBulkDeleteConfirmation = false
    @State private var isBulkDeleting = false
    @State private var bulkDeleteError = ""
    @State private var showBulkDeleteError = false

    var body: some View {
        NavigationStack {
            Group {
                if appreciationInboxManager.isLoading {
                    ProgressView("Loading appreciations...")

                } else if let errorMessage =
                    appreciationInboxManager.errorMessage {

                    VStack(spacing: 12) {
                        Text("Unable to load your Inbox.")
                            .font(.headline)

                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }
                    .padding()

                } else if appreciationInboxManager
                    .appreciations.isEmpty {

                    Text("Your Inbox is empty.")
                        .foregroundStyle(.secondary)
                        .padding(.top, 40)

                } else {
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            ForEach(
                                appreciationInboxManager.appreciations
                            ) { appreciation in

                                Button {
                                    if isSelecting {
                                        if selectedIDs.contains(appreciation.id) {
                                            selectedIDs.remove(appreciation.id)
                                        } else {
                                            selectedIDs.insert(appreciation.id)
                                        }
                                        return
                                    }
                                    selectedAppreciation = appreciation

                                    Task {
                                        await appreciationInboxManager
                                            .markAsRead(appreciation)
                                    }
                                } label: {
                                    HStack(spacing: 14) {
                                        if isSelecting {
                                            Image(systemName: selectedIDs.contains(appreciation.id)
                                                ? "checkmark.circle.fill" : "circle")
                                                .foregroundStyle(.blue)
                                                .font(.title3)
                                        }
                                        Text("💙")
                                            .font(.largeTitle)

                                        VStack(
                                            alignment: .leading,
                                            spacing: 5
                                        ) {
                                            Text(
                                                "Appreciation from \(appreciation.senderSmileName)"
                                            )
                                            .font(.headline)
                                            .foregroundStyle(.primary)

                                            Text(appreciation.message)
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                        }

                                        Spacer()

                                        if !appreciation.isRead {
                                            Circle()
                                                .fill(.red)
                                                .frame(
                                                    width: 10,
                                                    height: 10
                                                )
                                        }

                                        Image(
                                            systemName: "chevron.right"
                                        )
                                        .foregroundStyle(.secondary)
                                    }
                                    .padding()
                                    .background(.ultraThinMaterial)
                                    .clipShape(
                                        RoundedRectangle(
                                            cornerRadius: 18
                                        )
                                    )
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        appreciationToDelete = appreciation
                                    } label: {
                                        Label("Delete Appreciation", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
            .background(Color.blue.opacity(0.06))
            .navigationTitle("Inbox")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(isSelecting ? "Cancel" : "Edit") {
                        isSelecting.toggle()
                        selectedIDs.removeAll()
                    }
                    .disabled(isBulkDeleting || appreciationInboxManager.appreciations.isEmpty)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if isSelecting {
                    HStack {
                        Button(selectedIDs.count == appreciationInboxManager.appreciations.count
                               ? "Deselect All" : "Select All") {
                            if selectedIDs.count == appreciationInboxManager.appreciations.count {
                                selectedIDs.removeAll()
                            } else {
                                selectedIDs = Set(appreciationInboxManager.appreciations.map(\.id))
                            }
                        }
                        Spacer()
                        Button("Delete Selected (\(selectedIDs.count))", role: .destructive) {
                            showBulkDeleteConfirmation = true
                        }
                        .disabled(selectedIDs.isEmpty || isBulkDeleting)
                    }
                    .padding()
                    .background(.regularMaterial)
                }
            }
            .confirmationDialog(
                "Delete selected appreciations?",
                isPresented: $showBulkDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete \(selectedIDs.count) appreciations", role: .destructive) {
                    let ids = selectedIDs
                    isBulkDeleting = true
                    Task {
                        let failed = await appreciationInboxManager.deleteAppreciations(ids: ids)
                        isBulkDeleting = false
                        if failed.isEmpty {
                            selectedIDs.removeAll()
                            isSelecting = false
                        } else {
                            selectedIDs = Set(failed)
                            bulkDeleteError = "\(failed.count) item(s) could not be deleted. The remaining selected items can be retried."
                            showBulkDeleteError = true
                        }
                    }
                }
            } message: {
                Text("This will permanently delete the selected appreciations. This cannot be undone.")
            }
            .alert("Bulk Deletion Incomplete", isPresented: $showBulkDeleteError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(bulkDeleteError)
            }

            .sheet(item: $selectedAppreciation) {
                appreciation in

                AppreciationMessageView(
                    appreciation: appreciation
                )
                .presentationDetents([.medium])
            }
            
            .alert(
                "Delete Appreciation?",
                isPresented: Binding(
                    get: { appreciationToDelete != nil },
                    set: { isPresented in
                        if !isPresented {
                            appreciationToDelete = nil
                        }
                    }
                )
            ) {
                Button("Cancel", role: .cancel) {
                    appreciationToDelete = nil
                }

                Button("Delete", role: .destructive) {
                    guard let appreciation = appreciationToDelete else {
                        return
                    }

                    Task {
                        await appreciationInboxManager
                            .deleteAppreciation(appreciation)

                        appreciationToDelete = nil
                    }
                }
            } message: {
                Text("This appreciation reply will be permanently removed.")
            }
        }
    }
}


// MARK: - MySmilesView
//replaced to store SD in here and move Appreciations in Inbox
struct MySmilesView: View {
    @ObservedObject var inboxManager: InboxManager

    @State private var selectedMessage: SmileDropMessage?
    @State private var messageToDelete: SmileDropMessage?

    @State private var isSelecting = false
    @State private var selectedIDs: Set<String> = []
    @State private var showBulkDeleteConfirmation = false
    @State private var isBulkDeleting = false
    @State private var bulkDeleteError = ""
    @State private var showBulkDeleteError = false

    var body: some View {
        NavigationStack {
            Group {
                if inboxManager.isLoading {
                    ProgressView("Loading Smile Drops...")

                } else if let errorMessage = inboxManager.errorMessage {
                    VStack(spacing: 12) {
                        Text("Unable to load your Smile Drops.")
                            .font(.headline)

                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }
                    .padding()

                } else if inboxManager.messages.isEmpty {
                    Text("No Smile Drops received yet.")
                        .foregroundStyle(.secondary)

                } else {
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            ForEach(inboxManager.messages) { message in
                                Button {
                                    if isSelecting {
                                        if selectedIDs.contains(message.id) {
                                            selectedIDs.remove(message.id)
                                        } else {
                                            selectedIDs.insert(message.id)
                                        }
                                        return
                                    }
                                    selectedMessage = message

                                    Task {
                                        await inboxManager.markAsRead(message)
                                    }
                                } label: {
                                    HStack(spacing: 14) {
                                        if isSelecting {
                                            Image(systemName: selectedIDs.contains(message.id)
                                                ? "checkmark.circle.fill" : "circle")
                                                .foregroundStyle(.blue)
                                                .font(.title3)
                                        }
                                        Text("💙")
                                            .font(.largeTitle)

                                        VStack(
                                            alignment: .leading,
                                            spacing: 5
                                        ) {
                                            Text(
                                                "Smile Drop from \(message.senderSmileName)"
                                            )
                                            .font(.headline)
                                            .foregroundStyle(.primary)

                                            if message.senderCountry.isEmpty {
                                                Text(
                                                    "You received a motivational message."
                                                )
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                            } else {
                                                Text(
                                                    "\(message.senderSmileName) from \(message.senderCountry) sent you a Smile Drop."
                                                )
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                            }
                                        }

                                        Spacer()

                                        if !message.isRead {
                                            Circle()
                                                .fill(.red)
                                                .frame(
                                                    width: 10,
                                                    height: 10
                                                )
                                        }

                                        Image(
                                            systemName: "chevron.right"
                                        )
                                        .foregroundStyle(.secondary)
                                    }
                                    .padding()
                                    .background(.ultraThinMaterial)
                                    .clipShape(
                                        RoundedRectangle(
                                            cornerRadius: 18
                                        )
                                    )
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        messageToDelete = message
                                    } label: {
                                        Label("Delete Smile Drop", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding()
                    }
                }
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
            .background(Color.blue.opacity(0.06))
            .navigationTitle("My Smiles")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(isSelecting ? "Cancel" : "Edit") {
                        isSelecting.toggle()
                        selectedIDs.removeAll()
                    }
                    .disabled(isBulkDeleting || inboxManager.messages.isEmpty)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if isSelecting {
                    HStack {
                        Button(selectedIDs.count == inboxManager.messages.count
                               ? "Deselect All" : "Select All") {
                            if selectedIDs.count == inboxManager.messages.count {
                                selectedIDs.removeAll()
                            } else {
                                selectedIDs = Set(inboxManager.messages.map(\.id))
                            }
                        }
                        Spacer()
                        Button("Delete Selected (\(selectedIDs.count))", role: .destructive) {
                            showBulkDeleteConfirmation = true
                        }
                        .disabled(selectedIDs.isEmpty || isBulkDeleting)
                    }
                    .padding()
                    .background(.regularMaterial)
                }
            }
            .confirmationDialog(
                "Delete selected Smile Drops?",
                isPresented: $showBulkDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete \(selectedIDs.count) Smile Drops", role: .destructive) {
                    let ids = selectedIDs
                    isBulkDeleting = true
                    Task {
                        let failed = await inboxManager.deleteMessages(ids: ids)
                        isBulkDeleting = false
                        if failed.isEmpty {
                            selectedIDs.removeAll()
                            isSelecting = false
                        } else {
                            selectedIDs = Set(failed)
                            bulkDeleteError = "\(failed.count) item(s) could not be deleted. The remaining selected items can be retried."
                            showBulkDeleteError = true
                        }
                    }
                }
            } message: {
                Text("This will permanently delete the selected smile drops. This cannot be undone.")
            }
            .alert("Bulk Deletion Incomplete", isPresented: $showBulkDeleteError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(bulkDeleteError)
            }

            .sheet(item: $selectedMessage) { message in
                SmileDropMessageView(message: message)
                    .presentationDetents([.medium, .large])
            }
            .alert(
                "Delete Smile Drop?",
                isPresented: Binding(
                    get: { messageToDelete != nil },
                    set: { isPresented in
                        if !isPresented {
                            messageToDelete = nil
                        }
                    }
                )
            ) {
                Button("Cancel", role: .cancel) {
                    messageToDelete = nil
                }

                Button("Delete", role: .destructive) {
                    guard let message = messageToDelete else { return }

                    Task {
                        await inboxManager.deleteMessage(message)
                        messageToDelete = nil
                    }
                }
            } message: {
                Text("This Smile Drop will be permanently removed.")
            }
        }
    }
}//-> Close MySmilesView



// MARK: Smile MESSAGE OPEN VIEW

struct SmileDropMessageView: View {
    let message: SmileDropMessage

    @EnvironmentObject private var authManager: AuthManager
    @Environment(\.dismiss) private var dismiss
    
    @State private var showSafetyOptions = false
    @State private var showReportReasons = false
    @State private var showBlockConfirmation = false

//features/report-user
    @State private var safetyMessage = ""
    @State private var showSafetyResult = false
    
    @StateObject private var appreciationManager =
        AppreciationManager()

    private let appreciationOptions = [
        "I appreciate your kind words!",
        "Thank you!",
        "You just made my day!"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Text("💙")
                        .font(.system(size: 60))

                    Text(
                        "Smile Drop from \(message.senderSmileName)"
                    )
                    .font(.title2)
                    .bold()
                    .multilineTextAlignment(.center)

                    if !message.senderCountry.isEmpty {
                        Text(message.senderCountry)
                            .foregroundStyle(.secondary)
                    }

                    Text(message.message)
                        .font(.title3)
                        .multilineTextAlignment(.center)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(.ultraThinMaterial)
                        .clipShape(
                            RoundedRectangle(cornerRadius: 18)
                        )
                    
                    appreciationSection
                    
                    //adding report/block user button for safety
                    
                    Button {
                        showSafetyOptions = true
                    } label: {
                        Label(
                            "Safety Options",
                            systemImage: "shield"
                        )
                        .font(.subheadline)
                    }
                    .foregroundStyle(.secondary)// -> report user code ends here

                    //add block sender dialog
                    .confirmationDialog(
                        "Safety Options",
                        isPresented: $showSafetyOptions,
                        titleVisibility: .visible
                    ) {

                        Button("Report This Smile Drop") {
                            showReportReasons = true
                        }

                        Button(
                            "Block Sender",
                            role: .destructive
                        ) {
                            showBlockConfirmation = true
                        }

                        Button("Cancel", role: .cancel) {}
                    }
                    
                    //end block sender

                    //provide reasons for blocking the user
                    
                    .confirmationDialog(
                        "Why are you reporting this message?",
                        isPresented: $showReportReasons,
                        titleVisibility: .visible
                    ) {
                        ForEach(ReportReason.allCases) { reason in
                            Button(reason.rawValue) {
                                Task {
                                    await reportMessage(reason)
                                }
                            }
                        }

                        Button("Cancel", role: .cancel) {}
                    }//close the block user confirmation code
                    
                    //--------block sender------------
                    .alert(
                        "Block this sender?",
                        isPresented: $showBlockConfirmation
                    ) {
                        Button("Cancel", role: .cancel) {}

                        Button("Block", role: .destructive) {
                            Task {
                                await blockSender()
                            }
                        }

                    } message: {
                        Text(
                            "Smile Drop will prevent future matches between you and this person."
                        )
                    }//close block sender with the above text
                    
                    //add safety message alert
                    .alert(
                        "Smile Drop",
                        isPresented: $showSafetyResult
                    ) {
                        Button("OK", role: .cancel) {}
                    } message: {
                        Text(safetyMessage)
                    }//close safetymessage alert
                    
//features/report-user
                }
                .padding()
            }
            .navigationTitle("Smile Drop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .task {
                await appreciationManager.loadAppreciation(
                    for: message.id
                )
            }
        }
    }

    @ViewBuilder
    private var appreciationSection: some View {
        if let sentAppreciation =
            appreciationManager.sentAppreciation {

            VStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title)
                    .foregroundStyle(.green)

                Text("Appreciation sent")
                    .font(.headline)

                Text(sentAppreciation)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial)
            .clipShape(
                RoundedRectangle(cornerRadius: 18)
            )

        } else {
            VStack(spacing: 12) {
                Text("Send appreciation")
                    .font(.headline)

                ForEach(
                    appreciationOptions,
                    id: \.self
                ) { option in
                    Button {
                        sendAppreciation(option)
                    } label: {
                        Text(option)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(
                        appreciationManager.isSending
                    )
                }

                if appreciationManager.isSending {
                    ProgressView(
                        "Sending appreciation..."
                    )
                }

                if let errorMessage =
                    appreciationManager.errorMessage {

                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    private func sendAppreciation(_ text: String) {
        guard let currentUserID =
            authManager.user?.uid else {

            appreciationManager.errorMessage =
                "No signed-in user was found."
            return
        }

        Task {
            await appreciationManager.sendAppreciation(
                smileDrop: message,
                appreciationText: text,
                currentUserID: currentUserID,
                currentSmileName: authManager.smileName,
                currentCountry: authManager.country
            )
        }
    }
    
    //add report user function
    @MainActor
    private func reportMessage(
        _ reason: ReportReason
    ) async {
        do {
            try await SafetyService.shared.reportSmileDrop(
                smileDrop: message,
                reason: reason
            )

            safetyMessage =
                "Thank you. Your report has been submitted for review."

            showSafetyResult = true

        } catch {
            safetyMessage =
                "We couldn't submit the report. Please try again."

            showSafetyResult = true
        }
    }// close report user function
    
    //add block sender function
    @MainActor
    private func blockSender() async {
        do {
            try await SafetyService.shared.blockUser(
                blockedUserID: message.senderID
            )

            safetyMessage = "This sender has been blocked."
            showSafetyResult = true

        } catch {
            safetyMessage =
                "We couldn't block this sender. Please try again."

            showSafetyResult = true
        }
    }//close block sender
    
}


//MARK: - APPRECIATION MESSAGE VIEW
struct AppreciationMessageView: View {
    let appreciation: AppreciationMessage

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Text("💙")
                    .font(.system(size: 60))

                Text(
                    "Appreciation from \(appreciation.senderSmileName)"
                )
                .font(.title2)
                .bold()
                .multilineTextAlignment(.center)

                if !appreciation.senderCountry.isEmpty {
                    Text(appreciation.senderCountry)
                        .foregroundStyle(.secondary)
                }

                Text(appreciation.message)
                    .font(.title3)
                    .multilineTextAlignment(.center)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(.ultraThinMaterial)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 18)
                    )

                Spacer()
            }
            .padding()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}


// MARK: - Profile

struct ProfileView: View {
    @EnvironmentObject private var authManager: AuthManager
    
    @State private var showDeleteConfirmation = false
    @State private var isDeletingAccount = false
    @State private var deleteErrorMessage = ""
    @State private var showDeleteError = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    Text("💙")
                        .font(.system(size: 70))
                        .padding(.top, 20)

                    Text(authManager.smileName)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundColor(.navy)

                    Text(authManager.country)
                        .foregroundColor(.gray)

                    VStack(spacing: 0) {
                        profileRow(
                            icon: "person.crop.circle",
                            title: "Smile Name",
                            value: authManager.smileName
                        )

                        Divider()

                        profileRow(
                            icon: "globe",
                            title: "Country",
                            value: authManager.country
                        )

                        Divider()

                        profileRow(
                            icon: "envelope",
                            title: "Private email",
                            value: authManager.user?.email ?? ""
                        )
                    }
//                    .background(Color.white)
                    .background(.ultraThinMaterial) //updating the backgroundcolor to be adjustable
                    .cornerRadius(18)
                    .shadow(color: .blue.opacity(0.08), radius: 10)

                    Text("Your email is private and is not shown to other users.")
                        .font(.footnote)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)

                    //adding safety card
                    VStack(alignment: .leading, spacing: 12) {

                        Label(
                            "Safety & Community",
                            systemImage: "shield.checkered"
                        )
                        .font(.headline)
                        .foregroundStyle(.primary)

                        Text(
                            """
                            Smile Drop is a kindness-only community. \
                            Harassment, hate, sexual content, threats, \
                            scams, and attempts to exchange personal \
                            contact information are not allowed.
                            """
                        )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(.ultraThinMaterial)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 18)
                    )
                    //------------close safety card----------
                    
                    //----------add privacy policy link-----------
                    
                    Link(destination: URL(
                        string: "https://mkhatun1.github.io/smiledrop-privacy/"
                    )!) {
                        Label("Privacy Policy", systemImage: "lock.shield")
                        Text("How we handle and protect your information")
                            .foregroundStyle(.secondary)

                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .foregroundStyle(.secondary)
//                    }
                    .padding()
                    .background(.ultraThinMaterial)
                    .clipShape(
                        RoundedRectangle(cornerRadius: 18)
                    )
                    }
                    //-----------close privacy policy--------
                    
                    
                    //-------add support email-----
                    Link(
                        destination: URL(
                            string: "mailto:intellectllc.lv@gmail.com"
                        )!
                    ) {
                        HStack {
                            Image(systemName: "envelope")
                                .foregroundStyle(.blue)

                            Text("Contact Smile Drop Support")
                                .foregroundStyle(.primary)

                            Spacer()

                            Image(systemName: "arrow.up.right")
                                .foregroundStyle(.secondary)
                        }
                        .padding()
                        .background(.ultraThinMaterial)
                        .clipShape(
                            RoundedRectangle(cornerRadius: 18)
                        )
                    }//---close support email
                    
                    
                    Button(role: .destructive) {
                        try? authManager.signOut()
                    } label: {
                        Text("Sign Out")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(14)
                    
                    
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        HStack {
                            if isDeletingAccount {
                                ProgressView()
                            }

                            Text(
                                isDeletingAccount
                                ? "Deleting Account..."
                                : "Delete Account"
                            )
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                        }
                        .padding()
                    }
                    .disabled(isDeletingAccount)
                    .background(Color.red.opacity(0.18))
                    .cornerRadius(14)
                    
                }
                .padding()
            }
            .background(Color.blue.opacity(0.06))
            .navigationTitle("Profile")
            
            .confirmationDialog(
                "Delete Account?",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button(
                    "Permanently Delete Account",
                    role: .destructive
                ) {
                    Task {
                        await deleteAccount()
                    }
                }

                Button("Cancel", role: .cancel) {}
            } message: {
                Text(
                    "Your profile and account data will be permanently deleted. This cannot be undone."
                )
            }
            .alert(
                "Unable to Delete Account",
                isPresented: $showDeleteError
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(deleteErrorMessage)
            }
        }
    }

    private func profileRow(
        icon: String,
        title: String,
        value: String
    ) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.gray)

                Text(value)
                    .font(.headline)
                    .foregroundColor(.navy)
            }

            Spacer()
        }
        .padding()
    }
    

    @MainActor
    private func deleteAccount() async {
        guard authManager.user != nil else {
            deleteErrorMessage = "No signed-in account was found."
            showDeleteError = true
            return
        }

        guard !isDeletingAccount else { return }

        isDeletingAccount = true
        defer { isDeletingAccount = false }

        do {
            let response = try await FirebaseFunctionsService.shared
                .deleteAccount()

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

            // Backend has deleted the Firebase account.
            // Clear the local authentication session.
            try? Auth.auth().signOut()

        } catch {
            deleteErrorMessage = error.localizedDescription
            showDeleteError = true
        }
    }

    
}


// MARK: - Colors

extension Color {
    /// Dark navy in Light Mode and high-contrast white in Dark Mode.
    /// Every view already using `.foregroundColor(.navy)` will adapt automatically.
    static let navy = Color(
        uiColor: UIColor { traits in
            if traits.userInterfaceStyle == .dark {
                return UIColor.white
            } else {
                return UIColor(
                    red: 0.03,
                    green: 0.11,
                    blue: 0.32,
                    alpha: 1.0
                )
            }
        }
    )
}


#Preview {
    ContentView()
}
