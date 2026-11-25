import SwiftUI
import FirebaseAuth
import FirebaseFirestore

struct SendKindnessView: View {
    @EnvironmentObject private var authManager: AuthManager

    @ObservedObject var sendKindnessManager: SendKindnessManager

    @State private var selectedMessage: String?
    @State private var customMessage = ""
    @State private var showCustomMessage = false

    private let readyMadeMessages = [
        "You are stronger than you realize. Keep going! 💙",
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
