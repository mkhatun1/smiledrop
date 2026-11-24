import SwiftUI
import FirebaseAuth
import FirebaseFirestore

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
