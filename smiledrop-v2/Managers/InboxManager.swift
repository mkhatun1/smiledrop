import SwiftUI
import FirebaseAuth
import FirebaseFirestore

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
        listenerStartedAt = Date()
        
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
                            createdAt: timestamp?.dateValue(),
                            isAutomatic: data["isAutomatic"] as? Bool ?? false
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
