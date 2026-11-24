import SwiftUI
import FirebaseAuth
import FirebaseFirestore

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
