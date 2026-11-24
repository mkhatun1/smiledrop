import SwiftUI
import FirebaseAuth
import FirebaseFirestore

struct SendSmileDropView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var authManager: AuthManager

    let onFinished: () -> Void

    @State private var selectedMessage: String?
    @State private var customMessage = ""
    @State private var isCustomMessage = false

    @State private var isSending = false
    @State private var deliveryStatus: DeliveryStatus?
    @State private var errorMessage = ""
    @State private var showError = false

    private enum DeliveryStatus {
        case delivered
        case saved
    }

    private let messageOptions = [
        "You are stronger than you realize. Keep going! 💙",
        "I hope something wonderful finds you today. 😊",
        "Take things one step at a time. You’ve got this! ✨",
        "Someone out here believes in you. 🌎"
    ]

    private var currentMessage: String {
        if isCustomMessage {
            return customMessage.trimmingCharacters(
                in: .whitespacesAndNewlines
            )
        }
        return selectedMessage ?? ""
    }

    private var canSend: Bool {
        !isSending &&
        deliveryStatus == nil &&
        !currentMessage.isEmpty &&
        currentMessage.count <= 200
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                if let deliveryStatus {
                    confirmation(for: deliveryStatus)
                } else {
                    messageSelection
                }
            }
            .padding(24)
        }
        .background(Color.blue.opacity(0.06))
        .alert("Smile Drop", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    private var messageSelection: some View {
        VStack(spacing: 20) {
            Text("💙")
                .font(.system(size: 65))

            Text("Share your happiness")
                .font(.title.bold())
                .foregroundStyle(.primary)

            Text(
                "Choose a message of kindness. We'll deliver it to someone waiting for encouragement, or save it for someone who needs it later."
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)

            ForEach(messageOptions, id: \.self) { message in
                Button {
                    selectedMessage = message
                    isCustomMessage = false
                    customMessage = ""
                } label: {
                    HStack(spacing: 12) {
                        Text(message)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(.primary)

                        Spacer()

                        Image(
                            systemName:
                                selectedMessage == message &&
                                !isCustomMessage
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
                .disabled(isSending)
            }

            Button {
                selectedMessage = nil
                isCustomMessage = true
            } label: {
                HStack {
                    Text("Write my own kindness note ✍️")
                        .foregroundStyle(.primary)

                    Spacer()

                    Image(
                        systemName: isCustomMessage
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
            .disabled(isSending)

            if isCustomMessage {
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
                    .disabled(isSending)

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

            Button {
//                //adding debug codes
//                showErrorMessage("TEST: Send Smile Drop button was tapped.")
//
//                print("🔵 TEST: Send Smile Drop button tapped")//end debug code
                
                Task {
                    await sendSmileDrop()
                }
            } label: {
                HStack(spacing: 10) {
                    if isSending {
                        ProgressView()
                            .tint(.white)
                    }

                    Text(
                        isSending
                        ? "Sending..."
                        : "Send Smile Drop"
                    )
                    .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding()
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canSend)

            Button("Maybe Later") {
                dismiss()
            }
            .foregroundStyle(.secondary)
            .disabled(isSending)
        }
    }

    private func confirmation(
        for status: DeliveryStatus
    ) -> some View {
        VStack(spacing: 24) {
            Text("💙")
                .font(.system(size: 72))

            Text(
                status == .delivered
                ? "Your Smile Drop was delivered!"
                : "Your kindness is waiting!"
            )
            .font(.title.bold())
            .multilineTextAlignment(.center)

            Text(
                status == .delivered
                ? "Your message has reached someone who requested encouragement."
                : "Your message is safely saved and will be shared when an eligible Smile Match is found."
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)

            Button("Done") {
                dismiss()
                onFinished()
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue)
            .foregroundStyle(.white)
            .clipShape(
                RoundedRectangle(cornerRadius: 14)
            )
        }
    }

    @MainActor
    private func sendSmileDrop() async {
        guard !isSending else { return }

        guard authManager.user != nil else {
            showErrorMessage("Please sign in again.")
            return
        }

        let message: String

        do {
            message = try SafetyService.shared
                .validateKindnessMessage(currentMessage)
        } catch {
            showErrorMessage(error.localizedDescription)
            return
        }

        isSending = true
        defer { isSending = false }

        do {
            let response = try await FirebaseFunctionsService.shared
                .sendKindness(
                    message: message,
                    isCustom: isCustomMessage
                )

            guard response["success"] as? Bool == true else {
                throw NSError(
                    domain: "SmileDrop",
                    code: -1,
                    userInfo: [
                        NSLocalizedDescriptionKey:
                            "Unable to send your Smile Drop."
                    ]
                )
            }

            deliveryStatus =
                response["matched"] as? Bool == true
                ? .delivered
                : .saved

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
