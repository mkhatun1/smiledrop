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
    @State private var isCreatingSmileRequest = false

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
                if isCreatingSmileRequest ||
                    smileRequestManager.activeRequest != nil {
                    FindingStatusCard {
                        cancelMatchSearch()
                    }
                    .disabled(isCreatingSmileRequest)
                }
                else {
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

        guard !isCreatingSmileRequest else {
            return
        }

        guard smileRequestManager.activeRequest == nil else {
            showRequestError(
                "You already have an active Smile Match request."
            )
            return
        }

        let feeling = selectedFeeling ?? "low"

        isCreatingSmileRequest = true

        Task {
            defer {
                isCreatingSmileRequest = false
            }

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
            } catch {
                selectedFeeling = nil
                showRequestError(error.localizedDescription)
            }
        }
    }
    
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
