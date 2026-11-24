import SwiftUI
import FirebaseAuth
import FirebaseFirestore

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
