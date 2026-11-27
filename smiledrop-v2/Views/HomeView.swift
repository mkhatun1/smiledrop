import SwiftUI
import FirebaseAuth
import FirebaseFirestore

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
    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion
    @ObservedObject var smileRequestManager: SmileRequestManager

    private let db = Firestore.firestore()

    @State private var selectedFeeling: String?
    @State private var showSmileMatchPrompt = false
    @State private var requestErrorMessage = ""
    @State private var isShowingRequestError = false
    @State private var activeSheet: ActiveSheet?
    @State private var showSendSmileDrop = false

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

        
        .allowsHitTesting(activeSheet == nil)
        .accessibilityHidden(activeSheet != nil)
        .overlay {
            if let sheet = activeSheet {
                GeometryReader { geometry in
                    ZStack {
                        Color.black.opacity(0.40)
                            .ignoresSafeArea()
                            .transition(.opacity)

                        Group {
                            switch sheet {

                            case .happy:
                                HappyView(
                                    onDismiss: closePopup,
                                    onSendSmileDrop: {
                                        activeSheet = nil

                                        DispatchQueue.main.asyncAfter(
                                            deadline: .now() + 0.35
                                        ) {
                                            showSendSmileDrop = true
                                        }
                                    }
                                )

                            case .low:
                                LowView(
                                    onDismiss: closePopup,
                                    onFindSmileMatch: {
                                        activeSheet = nil
                                        beginMatchSearch()
                                    }
                                )

                            case .unsure:
                                UnsureView(
                                    onDismiss: closePopup,
                                    onFindSmileMatch: {
                                        activeSheet = nil
                                        beginMatchSearch()
                                    }
                                )

                            case .sendSmileDrop:
                                EmptyView()
                            }
                        }
                        .id(sheet.id)
                        .frame(maxWidth: 400)
                        .background(.regularMaterial)
                        .clipShape(
                            RoundedRectangle(cornerRadius: 26)
                        )
                        .shadow(
                            color: .black.opacity(0.20),
                            radius: 24,
                            x: 0,
                            y: 10
                        )
                        .padding(.horizontal, 24)
                        .transition(
                            reduceMotion
                            ? .opacity
                            : .scale(scale: 0.80)
                                .combined(with: .opacity)
                        )
                        .accessibilityAddTraits(.isModal)
                    }
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity
                    )
                }
                .zIndex(100)
            }
        }
        .animation(
            reduceMotion
            ? .easeInOut(duration: 0.20)
            : .spring(response: 0.35, dampingFraction: 0.80),
            value: activeSheet?.id
        )
        .sheet(isPresented: $showSendSmileDrop, onDismiss: {
            selectedFeeling = nil
        }) {
            SendSmileDropView(
                onFinished: {
                    showSendSmileDrop = false
                    selectedFeeling = nil
                },
                onDismiss: {
                    showSendSmileDrop = false
                    selectedFeeling = nil
                }
            )
            .presentationDetents([.large])
        }
        
        .alert("Smile Drop", isPresented: $isShowingRequestError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(requestErrorMessage)
        }
    }//close body

 
    private func closePopup() {
        activeSheet = nil
        selectedFeeling = nil
    }
   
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
