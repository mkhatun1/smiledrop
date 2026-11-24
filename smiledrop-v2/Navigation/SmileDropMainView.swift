import SwiftUI
import FirebaseAuth
import FirebaseFirestore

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
