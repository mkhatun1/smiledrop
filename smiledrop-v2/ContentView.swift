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

    private let db = Firestore.firestore()
    private var authListener: AuthStateDidChangeListenerHandle?

    init() {
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                guard let self else { return }

                self.user = user

                if let user {
                    await self.loadProfile(for: user.uid)
                } else {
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

        // Email verification will be enforced in the next step.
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
    }

    func resetPassword(email: String) async throws {
        try await Auth.auth().sendPasswordReset(withEmail: email)
    }

    func loadProfile(for uid: String) async {
        do {
            let snapshot = try await db.collection("users").document(uid).getDocument()
            let data = snapshot.data()

            smileName = data?["smileName"] as? String ?? ""
            country = data?["country"] as? String ?? ""
            hasCompletedProfile = !smileName.isEmpty
        } catch {
            smileName = ""
            country = ""
            hasCompletedProfile = false
        }
    }

    func saveProfile(smileName: String, country: String) async throws {
        guard let user else {
            throw NSError(
                domain: "SmileDrop",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "No signed-in user was found."]
            )
        }

        let cleanSmileName = smileName.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedSmileName = cleanSmileName.lowercased()

        let duplicateQuery = db.collection("users")
            .whereField("smileNameLowercase", isEqualTo: normalizedSmileName)
            .limit(to: 1)

        let duplicateSnapshot = try await duplicateQuery.getDocuments()

        let nameBelongsToAnotherUser = duplicateSnapshot.documents.contains {
            $0.documentID != user.uid
        }

        guard !nameBelongsToAnotherUser else {
            throw NSError(
                domain: "SmileDrop",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "That Smile Name is already taken."]
            )
        }

        try await db.collection("users").document(user.uid).setData([
            "email": user.email ?? "",
            "smileName": cleanSmileName,
            "smileNameLowercase": normalizedSmileName,
            "country": country,
            "createdAt": FieldValue.serverTimestamp()
        ], merge: true)

        self.smileName = cleanSmileName
        self.country = country
        hasCompletedProfile = true
    }

    func signOut() throws {
        try Auth.auth().signOut()
        user = nil
        hasCompletedProfile = false
        smileName = ""
        country = ""
    }
}


// MARK: - Authentication Gate

struct ContentView: View {
    @StateObject private var authManager = AuthManager()

    var body: some View {
        Group {
            if authManager.isLoading {
                ProgressView("Loading Smile Drop...")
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


struct SmileDropMainView: View {
    
    @State private var miraMessageUnread = false
    @State private var miraMessageSaved = false
    @State private var appreciationSent = false
    

    var body: some View {
        TabView {
            HomeView(
                miraMessageSaved: $miraMessageSaved,
                miraMessageUnread: $miraMessageUnread,
                appreciationSent: $appreciationSent
            )
                .tabItem {
                    Image(systemName: "house.fill")
                    Text("Home")
                }

            Text("Send Kindness")
                .tabItem {
                    Image(systemName: "paperplane")
                    Text("Send Kindness")
                }

            InboxView(
                miraMessageSaved: $miraMessageSaved,
                miraMessageUnread: $miraMessageUnread,
                appreciationSent: $appreciationSent
            )
                .tabItem {
                    Image(systemName: "envelope")
                    Text("Inbox")
                }
            .badge(miraMessageUnread ? 1 : 0)
            

            Text("My Smiles")
                .tabItem {
                    Image(systemName: "heart")
                    Text("My Smiles")
                }

            ProfileView()
                .tabItem {
                    Image(systemName: "person")
                    Text("Profile")
                }
        } // close TabView
        .tint(.blue)
    } //Close body
}// close Old ContentView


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
    case miraMessage
    case happy
    case unsure
    case sendSmileDrop
    
    var id: String {
        switch self {
        case .miraMessage:
            return "miraMessage"
        case .happy:
            return "happy"
        case .unsure:
            return "unsure"
        case .sendSmileDrop: return "sendSmileDrop"
        }
    }
}



// MARK: - Home

struct HomeView: View {
    @EnvironmentObject private var authManager: AuthManager

    @Binding var miraMessageSaved: Bool
    @Binding var miraMessageUnread: Bool
    @Binding var appreciationSent: Bool

    private let db = Firestore.firestore()

    @State private var selectedFeeling: String?
    @State private var showSmileMatchPrompt = false
    @State private var isFindingMatch = false
    @State private var matchFound = false
    @State private var matchSearchTask: Task<Void, Never>?
    @State private var activeSmileRequestID: String?
    @State private var requestErrorMessage = ""
    @State private var showRequestError = false
    
//    @State private var showMessage = false
//    @State private var showHappyPopup = false
//    @State private var showUnsurePopup = false
    @State private var activeSheet: ActiveSheet?// replacing above 3 sheets with this single sheet

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                Text("Smile Drop")
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundColor(.blue)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 20)

                VStack(alignment: .leading, spacing: 14) {
                    Text("Good morning! 💙")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundColor(.navy)

                    Text("""
                    Every day is a new chance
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

                if matchFound {
                    MatchFoundCard(
                        openAction: {
                            miraMessageUnread = false      // Remove red badge
                            matchFound = false             // Remove "We found your Smile Match" card
                            selectedFeeling = nil          // Reset Home screen
//                            showMessage = true             // Open Mira's message
                            activeSheet = .miraMessage
                        },
                        laterAction: {
                            matchFound = false
                            selectedFeeling = nil
                        }
                    )
                } else if isFindingMatch {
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
        .alert(
            "Would you like us to find your Smile Match? 💙",
            isPresented: $showSmileMatchPrompt
        ) {
            Button("Yes, find my Smile Match") {
                beginMatchSearch()
            }

            Button("Maybe later", role: .cancel) {
                selectedFeeling = nil
            }
        } message: {
            Text("""
            We'll reach out to someone who might send you a few \
            words of encouragement.
            """)
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {

            case .miraMessage:
                MiraMessageView(
                    appreciationSent: $appreciationSent,
                    messageUnread: $miraMessageUnread
                )
                .presentationDetents([.medium])

            case .happy:
                HappyView {
                    // Open the sending flow after HappyView closes.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        activeSheet = .sendSmileDrop
                    }
                }
                .presentationDetents([.medium])

            case .unsure:
                UnsureView(
                    showSmileMatchPrompt: $showSmileMatchPrompt
                )
                .presentationDetents([.medium])

            case .sendSmileDrop:
                SendSmileDropView {
                    activeSheet = nil
                    selectedFeeling = nil
                }
                .presentationDetents([.large])
            }
        }//close sheet
        .alert("Smile Drop", isPresented: $showRequestError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(requestErrorMessage)
        }
        .task {
            await restoreExistingSmileRequest()
        }
        .onDisappear {
            matchSearchTask?.cancel()
        }
    }//close body

    private func beginMatchSearch() {
        guard let user = authManager.user else {
            showRequestError("Please sign in again before requesting a Smile Match.")
            return
        }

        matchSearchTask?.cancel()
        isFindingMatch = true
        matchFound = false

        matchSearchTask = Task {
            do {
                let document = try await db.collection("smileRequests").addDocument(data: [
                    "requesterID": user.uid,
                    "requesterSmileName": authManager.smileName,
                    "requesterCountry": authManager.country,
                    "feeling": selectedFeeling ?? "low",
                    "status": "waiting",
                    "createdAt": FieldValue.serverTimestamp()
                ])

                guard !Task.isCancelled else {
                    try? await document.delete()
                    return
                }

                await MainActor.run {
                    activeSmileRequestID = document.documentID
                    isFindingMatch = true
                    matchFound = false
                    matchSearchTask = nil
                }
            } catch {
                await MainActor.run {
                    isFindingMatch = false
                    selectedFeeling = nil
                    matchSearchTask = nil
                    showRequestError(error.localizedDescription)
                }
            }
        }
    }

    private func cancelMatchSearch() {
        matchSearchTask?.cancel()
        matchSearchTask = nil

        let requestID = activeSmileRequestID
        activeSmileRequestID = nil
        isFindingMatch = false
        matchFound = false
        selectedFeeling = nil

        guard let requestID else {
            return
        }

        Task {
            do {
                try await db.collection("smileRequests")
                    .document(requestID)
                    .delete()
            } catch {
                await MainActor.run {
                    showRequestError(error.localizedDescription)
                }
            }
        }
    }

    private func restoreExistingSmileRequest() async {
        guard let user = authManager.user else {
            return
        }

        do {
            let snapshot = try await db.collection("smileRequests")
                .whereField("requesterID", isEqualTo: user.uid)
                .limit(to: 10)
                .getDocuments()

            guard let existingRequest = snapshot.documents.first(where: {
                ($0.data()["status"] as? String) == "waiting"
            }) else {
                return
            }

            await MainActor.run {
                activeSmileRequestID = existingRequest.documentID
                selectedFeeling = existingRequest.data()["feeling"] as? String ?? "low"
                isFindingMatch = true
                matchFound = false
            }
        } catch {
            await MainActor.run {
                showRequestError(error.localizedDescription)
            }
        }
    }

    private func showRequestError(_ message: String) {
        requestErrorMessage = message
        showRequestError = true
    }
}//close HomeView


// MARK: - Feeling selection

struct FeelingSelectionCard: View {
    @Binding var selectedFeeling: String?
    @Binding var showSmileMatchPrompt: Bool
//    @Binding var showHappyPopup: Bool
//    @Binding var showUnsurePopup: Bool
    let openHappySheet: () -> Void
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
                    showSmileMatchPrompt = true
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



// MARK: HAPPYCARD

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


// MARK: SMILEDROP VIEW
struct SendSmileDropView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var authManager: AuthManager
    
    private let db = Firestore.firestore()
    
    let onFinished: () -> Void //not seeing in updated version
    
    @State private var isFindingRecipient = false
    @State private var recipientFound = false
    @State private var smileDropSent = false
    @State private var selectedMessage: String?
    
    @State private var requestDocumentID: String?
    @State private var recipientID = ""
    @State private var recipientSmileName = ""
    @State private var recipientCountry = ""
    
    @State private var errorMessage = ""
    @State private var showError = false
    
    private let messageOptions = [
        "You are stronger than you realize. Keep going! 💙",
        "I hope something wonderful finds you today. 😊",
        "Take things one step at a time. You’ve got this! ✨",
        "Someone out here believes in you. 🌎"
    ]
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                
                if smileDropSent {
                    sentConfirmation
                } else if recipientFound {
                    recipientAndMessageSelection
                } else if isFindingRecipient {
                    findingRecipient
                } else {
                    introduction
                }
            } // <-close Vstack
            .padding(24)
        } // <-close ScrollView
        .alert("Smile Drop", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }//<- close body
    
    private var introduction: some View {
        VStack(spacing: 22) {
            Text("💙")
                .font(.system(size: 70))
            
            Text("Share your happiness")
                .font(.title.bold())
                .foregroundColor(.navy)
            
            Text("""
            We'll find someone who recently asked for a little kindness.
            """)
            .multilineTextAlignment(.center)
            .foregroundColor(.gray)
            
            Button("Find Someone") {
                Task {
                    await findRecipient()
                }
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
    }
    
    private var findingRecipient: some View {
        VStack(spacing: 22) {
            ProgressView()
                .scaleEffect(1.5)
                .padding()
            
            Text("Finding someone who could use a Smile Drop...")
                .font(.title2.bold())
                .foregroundColor(.navy)
                .multilineTextAlignment(.center)
            
            Text("We're looking for someone who requested encouragement.")
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)
            
            Button("Cancel") {
                isFindingRecipient = false
            }
            .foregroundColor(.red)
        }
    }
    
    private var recipientDescription: String {
        if recipientCountry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "\(recipientSmileName) requested a Smile Drop."
        }
        
        return "\(recipientSmileName) from \(recipientCountry) requested a Smile Drop."
    }
    
    private var recipientAndMessageSelection: some View {
        VStack(spacing: 20) {
            Text("🌎")
                .font(.system(size: 60))
            
            Text("Someone is waiting for kindness")
                .font(.title2.bold())
                .foregroundColor(.navy)
                .multilineTextAlignment(.center)
            
            //            Text("Alex from Canada 🇨🇦 requested a Smile Drop.")
            Text(recipientDescription) //replacing the hardcoded text
                .font(.headline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
            
            Text("Choose a message")
                .font(.headline)
                .foregroundColor(.navy)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            ForEach(messageOptions, id: \.self) { message in
                Button {
                    selectedMessage = message
                } label: {
                    HStack {
                        Text(message)
                            .multilineTextAlignment(.leading)
                            .foregroundColor(.navy)
                        
                        Spacer()
                        
                        Image(
                            systemName: selectedMessage == message
                            ? "checkmark.circle.fill"
                            : "circle"
                        )
                        .foregroundColor(.blue)
                    }
                    .padding()
                    .background(Color.blue.opacity(0.08))
                    .cornerRadius(14)
                }
                .buttonStyle(.plain)
            }
            
            Button("Send Smile Drop") {
                Task {
                    await sendSmileDrop()
                }
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(
                selectedMessage == nil
                ? Color.gray.opacity(0.4)
                : Color.blue
            )
            .foregroundColor(.white)
            .cornerRadius(14)
            .disabled(selectedMessage == nil)
        }
    }
    
    private var sentConfirmation: some View {
        VStack(spacing: 24) {
            Text("💙")
                .font(.system(size: 72))
            
            Text("Your Smile Drop was sent!")
                .font(.title.bold())
                .foregroundColor(.navy)
                .multilineTextAlignment(.center)
            
            Text("Your kindness is now on its way to \(recipientSmileName).")
                .multilineTextAlignment(.center)
                .foregroundColor(.gray)
            
            Button("Done") {
                dismiss()
                onFinished()
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(14)
        }
    }
    
    @MainActor
    private func findRecipient() async {
        guard let currentUserID = authManager.user?.uid else {
            showErrorMessage("Please sign in again.")
            return
        }
        
        isFindingRecipient = true
        recipientFound = false
        selectedMessage = nil
        
        do {
            let snapshot = try await db.collection("smileRequests")
                .whereField("status", isEqualTo: "waiting")
                .limit(to: 25)
                .getDocuments()
            
            guard let request = snapshot.documents.first(where: { document in
                let requesterID =
                document.data()["requesterID"] as? String ?? ""
                
                return !requesterID.isEmpty &&
                requesterID != currentUserID
            }) else {
                isFindingRecipient = false
                showErrorMessage(
                    "No one is waiting right now. Please try again later."
                )
                return
            }
            
            let data = request.data()
            
            requestDocumentID = request.documentID
            
            recipientID =
            data["requesterID"] as? String ?? ""
            
            recipientSmileName =
            data["requesterSmileName"] as? String
            ?? "A Smile Drop user"
            
            recipientCountry =
            data["requesterCountry"] as? String ?? ""
            
            isFindingRecipient = false
            recipientFound = true
            
        } catch {
            isFindingRecipient = false
            showErrorMessage(error.localizedDescription)
        }
    }
    
    
    @MainActor
    private func sendSmileDrop() async {
        guard let sender = authManager.user else {
            showErrorMessage("Please sign in again.")
            return
        }

        guard let requestDocumentID else {
            showErrorMessage(
                "The Smile Request could not be found. Please search again."
            )
            return
        }

        guard let selectedMessage else {
            showErrorMessage("Please choose a message.")
            return
        }

        guard !recipientID.isEmpty else {
            showErrorMessage(
                "The recipient could not be found. Please search again."
            )
            return
        }

        do {
            let requestReference = db
                .collection("smileRequests")
                .document(requestDocumentID)

            let latestRequest =
                try await requestReference.getDocument()

            let latestStatus =
                latestRequest.data()?["status"] as? String

            guard latestRequest.exists,
                  latestStatus == "waiting" else {

                recipientFound = false
                self.requestDocumentID = nil

                showErrorMessage(
                    "Someone else already answered this request. Please find another person."
                )
                return
            }

            let smileDropReference = db
                .collection("smileDrops")
                .document()

            let batch = db.batch()

            batch.setData([
                "requestID": requestDocumentID,
                "senderID": sender.uid,
                "senderSmileName": authManager.smileName,
                "senderCountry": authManager.country,
                "recipientID": recipientID,
                "recipientSmileName": recipientSmileName,
                "message": selectedMessage,
                "isRead": false,
                "createdAt": FieldValue.serverTimestamp()
            ], forDocument: smileDropReference)

            batch.updateData([
                "status": "matched",
                "matchedBy": sender.uid,
                "smileDropID": smileDropReference.documentID,
                "matchedAt": FieldValue.serverTimestamp()
            ], forDocument: requestReference)

            try await batch.commit()

            smileDropSent = true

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





// MARK: UNSURECARD
struct UnsureView: View {

    @Environment(\.dismiss) var dismiss

    @Binding var showSmileMatchPrompt: Bool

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

            Button("Find my Smile Match"){

                dismiss()

                DispatchQueue.main.asyncAfter(deadline: .now()+0.3){
                    showSmileMatchPrompt = true
                }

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


// MARK: - Mira message updated to add Appreciation

struct MiraMessageView: View {
    @Environment(\.dismiss) private var dismiss
//    @State private var appreciationSent = false //coenting out to add the Appriciation Bool
    @Binding var appreciationSent: Bool
    @Binding var messageUnread: Bool

    let appreciationOptions = [
        "I appreciate your kind words!",
        "Thank you!",
        "You just made my day!"
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                HStack {
                    Spacer()

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundColor(.gray)
                    }
                }

                Text("A Smile Drop from Mira 💙")
                    .font(.title.bold())
                    .foregroundColor(.navy)
                    .multilineTextAlignment(.center)

                Text("""
                Take a deep breath. You are doing better than you think.

                Be patient with yourself today, and remember that even small steps still move you forward.
                """)
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundColor(.navy)
                .padding()

                if appreciationSent {
                    Text("Your appreciation was sent to Mira. 💙")
                        .font(.headline)
                        .foregroundColor(.blue)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.blue.opacity(0.08))
                        .cornerRadius(16)
                } else {
                    Text("Would you like to thank Mira?")
                        .font(.headline)
                        .foregroundColor(.navy)

                    ForEach(appreciationOptions, id: \.self) { reply in
                        Button(reply) {
                            appreciationSent = true
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .foregroundColor(.blue)
                        .cornerRadius(14)
                    }
                }
            }
            .padding()
            
        }
//        .onAppear {
//            messageUnread = false
//        } //closing this to confirm that a message is read only when opened.
    }
}


// MARK: - Inbox

struct InboxView: View {
    @Binding var miraMessageSaved: Bool
    @Binding var miraMessageUnread: Bool
    @Binding var appreciationSent: Bool
    
    @State private var showMessage = false

    var body: some View {
        NavigationStack {
            VStack {
                if miraMessageSaved {
                    Button {
                        miraMessageUnread = false
                        showMessage = true
//                        activeSheet = .miraMessage
                    } label: {
                        HStack(spacing: 14) {
                            Text("💙")
                                .font(.largeTitle)

                            VStack(alignment: .leading, spacing: 5) {
                                Text("Smile Drop from Mira")
                                    .font(.headline)
                                    .foregroundColor(.navy)

                                Text("Mira from Japan sent you a message.")
                                    .font(.subheadline)
                                    .foregroundColor(.gray)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .foregroundColor(.gray)
                        }
                        .padding()
                        .background(Color.white)
                        .cornerRadius(18)
                        .shadow(
                            color: .blue.opacity(0.1),
                            radius: 10
                        )
                    }
                    .buttonStyle(.plain)
                    .padding()
                } else {
                    Text("Your Inbox is empty.")
                        .foregroundColor(.gray)
                        .padding(.top, 40)
                }

                Spacer()
            }
            .frame(maxWidth: .infinity)
            .background(Color.blue.opacity(0.06))
            .navigationTitle("Inbox")
            .sheet(isPresented: $showMessage) {
                MiraMessageView(
                    appreciationSent: $appreciationSent,
                    messageUnread: $miraMessageUnread
                )
                    .presentationDetents([.medium])
            }
        }
    }
}



// MARK: - Profile

struct ProfileView: View {
    @EnvironmentObject private var authManager: AuthManager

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
                }
                .padding()
            }
            .background(Color.blue.opacity(0.06))
            .navigationTitle("Profile")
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
