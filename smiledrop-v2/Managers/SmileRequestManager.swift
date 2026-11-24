import SwiftUI
import FirebaseAuth
import FirebaseFirestore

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
