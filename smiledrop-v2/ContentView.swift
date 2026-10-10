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
    
    var unreadCount: Int {
        messages.filter { !$0.isRead }.count
    }

    private let db = Firestore.firestore()
    private var listener: ListenerRegistration?

    func startListening(for recipientID: String) {
        stopListening()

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

    func stopListening() {
        listener?.remove()
        listener = nil
        messages = []
        isLoading = false
        errorMessage = nil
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

    private let db = Firestore.firestore()

    func submitKindness(
        message: String,
        senderID: String,
        senderSmileName: String,
        senderCountry: String,
        isCustom: Bool
    ) async {
        
        let cleanMessage: String

        do {
            cleanMessage = try SafetyService.shared
                .validateKindnessMessage(message)
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        
        isSending = true
        errorMessage = nil
        successMessage = nil
        
        //        do {
        //            try await db.collection("kindnessPool").addDocument(data: [
        //                "message": cleanMessage,
        //                "senderID": senderID,
        //                "senderSmileName": senderSmileName,
        //                "senderCountry": senderCountry,
        //                "isCustom": isCustom,
        //                "status": "available",
        //                "createdAt": FieldValue.serverTimestamp()
        //            ])
        //
        //            successMessage = "Your Smile Drop is ready to brighten someone's day."
        //        } catch {
        //            errorMessage = error.localizedDescription
        //        }
        
        do {
            let poolDocument = try await db.collection("kindnessPool")
                .addDocument(data: [
                    "message": cleanMessage,
                    "senderID": senderID,
                    "senderSmileName": senderSmileName,
                    "senderCountry": senderCountry,
                    "isCustom": isCustom,
                    "status": "available",
                    "createdAt": FieldValue.serverTimestamp()
                ])
            
            try await routeKindnessToWaitingUser(
                poolDocumentID: poolDocument.documentID,
                senderID: senderID
            )
            
            successMessage =
            "Your Smile Drop is ready to brighten someone's day."
            
        } catch {
            errorMessage = error.localizedDescription
        }
        isSending = false
        
    }
    
    private func routeKindnessToWaitingUser(
        poolDocumentID: String,
        senderID: String
    ) async throws {
        let waitingSnapshot = try await db.collection("smileRequests")
            .whereField("status", isEqualTo: "waiting")
            .getDocuments()

//        let eligibleRequests = waitingSnapshot.documents.filter { document in
//            let requesterID = document.data()["requesterID"] as? String
//            return requesterID != nil && requesterID != senderID
//        }
//        guard let selectedRequest = eligibleRequests.randomElement() else {
//            // Nobody is waiting right now.
//            // Leave the kindnessPool document as "available".
//            return
//        }

        //replacing the above elibilerequester with updated code to reflect blocked users
        var eligibleRequests: [QueryDocumentSnapshot] = []

        for document in waitingSnapshot.documents {

            guard let requesterID =
                    document.data()["requesterID"] as? String
            else {
                continue
            }

            guard requesterID != senderID else {
                continue
            }

            let blocked =
                try await SafetyService.shared.usersAreBlocked(
                    userA: senderID,
                    userB: requesterID
                )

            if !blocked {
                eligibleRequests.append(document)
            }
        }

        guard let selectedRequest =
                eligibleRequests.randomElement()
        else {
            // Nobody eligible is currently waiting.
            // Leave the kindnessPool message available.
            return
        }//----------------
        
        
       

        let requestData = selectedRequest.data()

        guard let requesterID = requestData["requesterID"] as? String else {
            throw NSError(
                domain: "SmileDrop",
                code: 10,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        "The selected Smile Drop request has no requester ID."
                ]
            )
        }

        let poolReference = db.collection("kindnessPool")
            .document(poolDocumentID)

        let requestReference = db.collection("smileRequests")
            .document(selectedRequest.documentID)

        let smileDropReference = db.collection("smileDrops")
            .document()

        try await db.runTransaction { transaction, errorPointer in
            do {
                let poolSnapshot = try transaction.getDocument(poolReference)
                let latestRequestSnapshot = try transaction.getDocument(
                    requestReference
                )

                guard
                    let poolData = poolSnapshot.data(),
                    let message = poolData["message"] as? String,
                    let originalSenderID = poolData["senderID"] as? String
                else {
                    throw NSError(
                        domain: "SmileDrop",
                        code: 11,
                        userInfo: [
                            NSLocalizedDescriptionKey:
                                "The kindness message could not be loaded."
                        ]
                    )
                }

                let poolStatus = poolData["status"] as? String
                let requestStatus =
                    latestRequestSnapshot.data()?["status"] as? String

                guard poolStatus == "available" else {
                    throw NSError(
                        domain: "SmileDrop",
                        code: 12,
                        userInfo: [
                            NSLocalizedDescriptionKey:
                                "This Smile Drop has already been used."
                        ]
                    )
                }

                guard requestStatus == "waiting" else {
                    throw NSError(
                        domain: "SmileDrop",
                        code: 13,
                        userInfo: [
                            NSLocalizedDescriptionKey:
                                "This request has already been matched."
                        ]
                    )
                }

                transaction.setData([
                    "message": message,
                    "senderID": originalSenderID,
                    "senderSmileName":
                        poolData["senderSmileName"] as? String
                        ?? "Smile Match",
                    "senderCountry":
                        poolData["senderCountry"] as? String
                        ?? "",
                    "recipientID": requesterID,
                    "isRead": false,
                    "source": "kindnessPool",
                    "kindnessPoolID": poolDocumentID,
                    "smileRequestID": selectedRequest.documentID,
                    "createdAt": FieldValue.serverTimestamp()
                ], forDocument: smileDropReference)

                transaction.updateData([
                    "status": "used",
                    "recipientID": requesterID,
                    "smileRequestID": selectedRequest.documentID,
                    "deliveredSmileDropID": smileDropReference.documentID,
                    "usedAt": FieldValue.serverTimestamp()
                ], forDocument: poolReference)

                transaction.updateData([
                    "status": "matched",
                    "matchedSmileDropID": smileDropReference.documentID,
                    "kindnessPoolID": poolDocumentID,
                    "matchedAt": FieldValue.serverTimestamp()
                ], forDocument: requestReference)

                return nil

            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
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
    @StateObject private var inboxManager = InboxManager()
    @StateObject private var requestManager = SmileRequestManager()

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


//-----------close customOptions variable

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
    case unsure
    case sendSmileDrop
    
    var id: String {
        switch self {
//        case .miraMessage:
//            return "miraMessage"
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
                    Text("Good morning! 💙")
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
        .alert("Smile Drop", isPresented: $isShowingRequestError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(requestErrorMessage)
        }
    }//close body

    //Updated matchsearch func. replace old MiraMessage part with SmileRequestManager
    private func beginMatchSearch() {
        guard let user = authManager.user else {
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
                let requestReference = try await db.collection("smileRequests")
                    .addDocument(data: [
                        "requesterID": user.uid,
                        "requesterSmileName": authManager.smileName,
                        "requesterCountry": authManager.country,
                        "feeling": feeling,
                        "status": "waiting",
                        "createdAt": FieldValue.serverTimestamp()
                    ])

                await matchAvailableKindness(
                    requestID: requestReference.documentID,
                    requesterID: user.uid
                )

                /*
                 SmileRequestManager is already listening to Firestore.
                 It will automatically detect the new waiting request
                 and show FindingStatusCard.
                 */
            } catch {
                await MainActor.run {
                    selectedFeeling = nil
                    showRequestError(error.localizedDescription)
                }
            }
        }
    }

    //Match with available SD
    @MainActor
    private func matchAvailableKindness(
        requestID: String,
        requesterID: String
    ) async {

        do {
            let snapshot = try await db.collection("kindnessPool")
                .whereField("status", isEqualTo: "available")
                .limit(to: 25)
                .getDocuments()

//            // Do not send someone's own pooled Smile Drop back to them.
//            let eligibleMessages = snapshot.documents.filter { document in
//                let senderID =
//                    document.data()["senderID"] as? String ?? ""
//
//                return !senderID.isEmpty &&
//                       senderID != requesterID
//            }
//
//            guard let selectedPoolMessage =
//                    eligibleMessages.randomElement()
//            else {
//                print("No pooled Smile Drops currently available.")
//                return
//            }
            
            //adding updated code to refelect blocked user cheking
            var eligibleMessages: [QueryDocumentSnapshot] = []

            for document in snapshot.documents {

                let senderID =
                    document.data()["senderID"] as? String ?? ""

                guard
                    !senderID.isEmpty,
                    senderID != requesterID
                else {
                    continue
                }

                let blocked =
                    try await SafetyService.shared.usersAreBlocked(
                        userA: requesterID,
                        userB: senderID
                    )

                if !blocked {
                    eligibleMessages.append(document)
                }
            }

            guard let selectedPoolMessage =
                    eligibleMessages.randomElement()
            else {
                print(
                    "No eligible pooled Smile Drops are available."
                )
                return
            }//------

            let poolReference = db.collection("kindnessPool")
                .document(selectedPoolMessage.documentID)

            let requestReference = db.collection("smileRequests")
                .document(requestID)

            let smileDropReference = db.collection("smileDrops")
                .document()

            try await db.runTransaction { transaction, errorPointer in
                do {
                    let latestPool =
                        try transaction.getDocument(poolReference)

                    let latestRequest =
                        try transaction.getDocument(requestReference)

                    guard
                        let poolData = latestPool.data(),
                        poolData["status"] as? String == "available"
                    else {
                        throw NSError(
                            domain: "SmileDrop",
                            code: 20,
                            userInfo: [
                                NSLocalizedDescriptionKey:
                                    "That pooled Smile Drop is no longer available."
                            ]
                        )
                    }

                    guard
                        latestRequest.data()?["status"] as? String
                            == "waiting"
                    else {
                        throw NSError(
                            domain: "SmileDrop",
                            code: 21,
                            userInfo: [
                                NSLocalizedDescriptionKey:
                                    "This Smile Drop request is no longer waiting."
                            ]
                        )
                    }

                    guard
                        let message =
                            poolData["message"] as? String,
                        let senderID =
                            poolData["senderID"] as? String
                    else {
                        throw NSError(
                            domain: "SmileDrop",
                            code: 22,
                            userInfo: [
                                NSLocalizedDescriptionKey:
                                    "The stored Smile Drop is invalid."
                            ]
                        )
                    }

                    // Create the actual delivered Smile Drop.
                    transaction.setData([
                        "requestID": requestID,
                        "senderID": senderID,
                        "senderSmileName":
                            poolData["senderSmileName"] as? String
                            ?? "Smile Match",
                        "senderCountry":
                            poolData["senderCountry"] as? String
                            ?? "",
                        "recipientID": requesterID,
                        "message": message,
                        "isRead": false,
                        "source": "kindnessPool",
                        "kindnessPoolID":
                            selectedPoolMessage.documentID,
                        "createdAt":
                            FieldValue.serverTimestamp()
                    ], forDocument: smileDropReference)

                    // Mark the request as fulfilled.
                    transaction.updateData([
                        "status": "matched",
                        "smileDropID":
                            smileDropReference.documentID,
                        "kindnessPoolID":
                            selectedPoolMessage.documentID,
                        "matchedAt":
                            FieldValue.serverTimestamp()
                    ], forDocument: requestReference)

                    // Mark pooled message as used.
                    transaction.updateData([
                        "status": "used",
                        "recipientID": requesterID,
                        "requestID": requestID,
                        "smileDropID":
                            smileDropReference.documentID,
                        "usedAt":
                            FieldValue.serverTimestamp()
                    ], forDocument: poolReference)

                    return nil

                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }

            print("✅ Stored Smile Drop delivered from kindnessPool")

        } catch {
            print(
                "❌ Could not match pooled Smile Drop:",
                error.localizedDescription
            )
        }
    }//Close availableKindness function
    
    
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
    
    private let db = Firestore.firestore()
    
    let onFinished: () -> Void //not seeing in updated version
    
    @State private var isFindingRecipient = false
    @State private var recipientFound = false
    @State private var smileDropSent = false
    @State private var selectedMessage: String?
//    @State private var messageToDelete: SmileDropMessage?
    
    @State private var requestDocumentID: String?
    @State private var recipientID = ""
    @State private var recipientSmileName = ""
    @State private var recipientCountry = ""
    
    @State private var errorMessage = ""
    @State private var showError = false
    
    @State private var showKindnessPoolOptions = false
    @State private var customMessage = ""
    @State private var isCustomMessage = false
    @State private var kindnessSaved = false
    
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
                } else if kindnessSaved {
                    kindnessSavedConfirmation
                } else if showKindnessPoolOptions {
                    kindnessPoolSelection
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
//                .contextMenu {
//                    Button(role: .destructive) {
//                        messageToDelete = message
//                    } label: {
//                        Label("Delete Smile Drop", systemImage: "trash")
//                    }
//                }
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
    
    private var kindnessPoolSelection: some View {
        VStack(spacing: 20) {

            Text("💙")
                .font(.system(size: 60))

            Text("No one is waiting right now")
                .font(.title2.bold())
                .foregroundColor(.navy)
                .multilineTextAlignment(.center)

            Text(
                "You can leave a Smile Drop now, and we'll share it with someone who needs encouragement later."
            )
            .foregroundColor(.gray)
            .multilineTextAlignment(.center)

            Text("Choose a message")
                .font(.headline)
                .foregroundColor(.navy)
                .frame(maxWidth: .infinity, alignment: .leading)

            // Use only the first 3 ready-made messages
            ForEach(Array(messageOptions.prefix(3)), id: \.self) { message in
                Button {
                    selectedMessage = message
                    isCustomMessage = false
                    customMessage = ""
                } label: {
                    HStack {
                        Text(message)
                            .multilineTextAlignment(.leading)
                            .foregroundColor(.navy)

                        Spacer()

                        Image(
                            systemName:
                                selectedMessage == message &&
                                !isCustomMessage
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

            // Fourth option: custom message
            Button {
                selectedMessage = nil
                isCustomMessage = true
            } label: {
                HStack {
                    Text("Write my own kindness note ✍️")
                        .foregroundColor(.navy)

                    Spacer()

                    Image(
                        systemName: isCustomMessage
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

            if isCustomMessage {

                VStack(alignment: .leading, spacing: 8) {

                    Text(
                        "Keep it kind. Don't include contact information, threats, sexual content, harassment, or hate."
                    )
                    .font(.caption)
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
                                ? .red
                                : .secondary
                        )
                        .frame(
                            maxWidth: .infinity,
                            alignment: .trailing
                        )
                }
            }

            Button("Save Smile Drop for Someone") {
                Task {
                    await saveToKindnessPool()
                }
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(
                poolMessageIsValid
                    ? Color.blue
                    : Color.gray.opacity(0.4)
            )
            .foregroundColor(.white)
            .cornerRadius(14)
            .disabled(!poolMessageIsValid)

            Button("Maybe Later") {
                dismiss()
            }
            .foregroundColor(.gray)
        }
    }//Close kindnessPoolSelection variable
    
    
    private var poolMessageIsValid: Bool {
        if isCustomMessage {
            let cleanMessage =
                customMessage.trimmingCharacters(
                    in: .whitespacesAndNewlines
                )

            return !cleanMessage.isEmpty &&
                cleanMessage.count <= 200
        }

        return selectedMessage != nil
    }// Close poolMessageIsValid variable
    
    
    @MainActor
    private func saveToKindnessPool() async {
        guard let sender = authManager.user else {
            showErrorMessage("Please sign in again.")
            return
        }

        let rawMessage: String

        if isCustomMessage {
            rawMessage = customMessage
        } else {
            guard let selectedMessage else {
                showErrorMessage("Please choose a message.")
                return
            }

            rawMessage = selectedMessage
        }

        let message: String

        do {
            message = try SafetyService.shared
                .validateKindnessMessage(rawMessage)
        } catch {
            showErrorMessage(error.localizedDescription)
            return
        }

        do {
            try await db.collection("kindnessPool")
                .addDocument(data: [
                    "message": message,
                    "senderID": sender.uid,
                    "senderSmileName": authManager.smileName,
                    "senderCountry": authManager.country,
                    "isCustom": isCustomMessage,
                    "status": "available",
                    "createdAt": FieldValue.serverTimestamp()
                ])

            kindnessSaved = true
            showKindnessPoolOptions = false

        } catch {
            showErrorMessage(error.localizedDescription)
        }
    }//Close saveToKindnessPool function
    
    
    private var kindnessSavedConfirmation: some View {
        VStack(spacing: 24) {
            Text("💙")
                .font(.system(size: 72))

            Text("Your kindness is waiting!")
                .font(.title.bold())
                .foregroundColor(.navy)

            Text(
                "We'll share your Smile Drop with someone who needs encouragement."
            )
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
    }//close kindnessSavedConfirmation
    
    
    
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
            
            
            var eligibleRequests: [QueryDocumentSnapshot] = []
            
            // filter block relationships
            
            for document in snapshot.documents {

                let requesterID =
                    document.data()["requesterID"] as? String ?? ""

                guard
                    !requesterID.isEmpty,
                    requesterID != currentUserID
                else {
                    continue
                }

                let blocked =
                    try await SafetyService.shared.usersAreBlocked(
                        userA: currentUserID,
                        userB: requesterID
                    )

                if !blocked {
                    eligibleRequests.append(document)
                }
            }

            guard let request = eligibleRequests.randomElement() else {
                isFindingRecipient = false
                showKindnessPoolOptions = true
                selectedMessage = nil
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





// MARK: UNSURE CARD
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
                                    selectedAppreciation = appreciation

                                    Task {
                                        await appreciationInboxManager
                                            .markAsRead(appreciation)
                                    }
                                } label: {
                                    HStack(spacing: 14) {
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
                                    selectedMessage = message

                                    Task {
                                        await inboxManager.markAsRead(message)
                                    }
                                } label: {
                                    HStack(spacing: 14) {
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
        guard let user = authManager.user else {
            deleteErrorMessage = "No signed-in account was found."
            showDeleteError = true
            return
        }

        let userID = user.uid

        isDeletingAccount = true

        do {
            let db = Firestore.firestore()

            // 1. Delete the user's profile.
            try await db.collection("users")
                .document(userID)
                .delete()

            // 2. Delete outstanding Smile Drop requests.
            let requestSnapshot = try await db.collection("smileRequests")
                .whereField("requesterID", isEqualTo: userID)
                .getDocuments()

            for document in requestSnapshot.documents {
                try await document.reference.delete()
            }

            // 3. Delete unused kindnessPool messages created by this user.
            let kindnessSnapshot = try await db.collection("kindnessPool")
                .whereField("senderID", isEqualTo: userID)
                .whereField("status", isEqualTo: "available")
                .getDocuments()

            for document in kindnessSnapshot.documents {
                try await document.reference.delete()
            }

            // 4. Delete received Smile Drops belonging to this user.
            let receivedSmileDrops = try await db.collection("smileDrops")
                .whereField("recipientID", isEqualTo: userID)
                .getDocuments()

            for document in receivedSmileDrops.documents {
                try await document.reference.delete()
            }

            // 5. Delete appreciations addressed to this user.
            let receivedAppreciations = try await db
                .collection("appreciations")
                .whereField("recipientID", isEqualTo: userID)
                .getDocuments()

            for document in receivedAppreciations.documents {
                try await document.reference.delete()
            }

            // 6. Delete the Firebase Authentication account.
            try await user.delete()

            isDeletingAccount = false

        } catch {
            isDeletingAccount = false

            let nsError = error as NSError

            if nsError.code == AuthErrorCode.requiresRecentLogin.rawValue {
                deleteErrorMessage =
                    "For security, please sign out, sign back in, and then try deleting your account again."
            } else {
                deleteErrorMessage = error.localizedDescription
            }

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
