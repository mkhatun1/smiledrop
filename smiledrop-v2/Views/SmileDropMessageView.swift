import SwiftUI
import FirebaseAuth
import FirebaseFirestore

struct SmileDropMessageView: View {
    let message: SmileDropMessage

    @EnvironmentObject private var authManager: AuthManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var showSafetyOptions = false
    @State private var showReportReasons = false
    @State private var showBlockConfirmation = false

//features/report-user
    @State private var safetyMessage = ""
    @State private var showSafetyResult = false
    
    @StateObject private var appreciationManager =
        AppreciationManager()

    private let appreciationOptions = [
        "I appreciate your kind words!",
        "Thank you!",
        "You just made my day!"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Text("💙")
                        .font(.system(size: 60))

                    Text(
                        "Smile Drop from \(message.senderSmileName)"
                    )
                    .font(.title2)
                    .bold()
                    .multilineTextAlignment(.center)

                    if !message.senderCountry.isEmpty {
                        Text(message.senderCountry)
                            .foregroundStyle(.secondary)
                    }

                    Text(message.message)
                        .font(.title3)
                        .multilineTextAlignment(.center)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(.ultraThinMaterial)
                        .clipShape(
                            RoundedRectangle(cornerRadius: 18)
                        )
                    
                    if !message.isAutomatic {
                        appreciationSection
                        
                        //adding report/block user button for safety
                        
                        Button {
                            showSafetyOptions = true
                        } label: {
                            Label(
                                "Safety Options",
                                systemImage: "shield"
                            )
                            .font(.subheadline)
                        }
                        .foregroundStyle(.secondary)// -> report user code ends here
                        
                        //add block sender dialog
                        .confirmationDialog(
                            "Safety Options",
                            isPresented: $showSafetyOptions,
                            titleVisibility: .visible
                        ) {
                            
                            Button("Report This Smile Drop") {
                                showReportReasons = true
                            }
                            
                            Button(
                                "Block Sender",
                                role: .destructive
                            ) {
                                showBlockConfirmation = true
                            }
                            
                            Button("Cancel", role: .cancel) {}
                        }
                        .tint(colorScheme == .dark ? .white : .blue)
                        //end block sender
                        
                        //provide reasons for blocking the user
                        
                        .confirmationDialog(
                            "Why are you reporting this message?",
                            isPresented: $showReportReasons,
                            titleVisibility: .visible
                        ) {
                            ForEach(ReportReason.allCases) { reason in
                                Button(reason.rawValue) {
                                    Task {
                                        await reportMessage(reason)
                                    }
                                }
                            }
                            
                            Button("Cancel", role: .cancel) {}
                        }//close the block user confirmation code
                        
                        //--------block sender------------
                        .alert(
                            "Block this sender?",
                            isPresented: $showBlockConfirmation
                        ) {
                            Button("Cancel", role: .cancel) {}
                            
                            Button("Block", role: .destructive) {
                                Task {
                                    await blockSender()
                                }
                            }
                            
                        } message: {
                            Text(
                                "Smile Drop will prevent future matches between you and this person."
                            )
                        }//close block sender with the above text
                        
                        //add safety message alert
                        .alert(
                            "Smile Drop",
                            isPresented: $showSafetyResult
                        ) {
                            Button("OK", role: .cancel) {}
                        } message: {
                            Text(safetyMessage)
                        }//close safetymessage alert
                    } // End non-automatic message options
//features/report-user
                }
                .padding()
            }
            .navigationTitle("Smile Drop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .task {
                if !message.isAutomatic {
                    await appreciationManager.loadAppreciation(
                        for: message.id
                    )
                }
            }
        }
    }

    @ViewBuilder
    private var appreciationSection: some View {
        if let sentAppreciation =
            appreciationManager.sentAppreciation {

            VStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title)
                    .foregroundStyle(.green)

                Text("Appreciation sent")
                    .font(.headline)

                Text(sentAppreciation)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial)
            .clipShape(
                RoundedRectangle(cornerRadius: 18)
            )

        } else {
            VStack(spacing: 12) {
                Text("Send appreciation")
                    .font(.headline)

                ForEach(
                    appreciationOptions,
                    id: \.self
                ) { option in
                    Button {
                        sendAppreciation(option)
                    } label: {
                        Text(option)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(
                        appreciationManager.isSending
                    )
                }

                if appreciationManager.isSending {
                    ProgressView(
                        "Sending appreciation..."
                    )
                }

                if let errorMessage =
                    appreciationManager.errorMessage {

                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    private func sendAppreciation(_ text: String) {
        guard let currentUserID =
            authManager.user?.uid else {

            appreciationManager.errorMessage =
                "No signed-in user was found."
            return
        }

        Task {
            await appreciationManager.sendAppreciation(
                smileDrop: message,
                appreciationText: text,
                currentUserID: currentUserID,
                currentSmileName: authManager.smileName,
                currentCountry: authManager.country
            )
        }
    }
    
    //add report user function
    @MainActor
    private func reportMessage(
        _ reason: ReportReason
    ) async {
        do {
            try await SafetyService.shared.reportSmileDrop(
                smileDrop: message,
                reason: reason
            )

            safetyMessage =
                "Thank you. Your report has been submitted for review."

            showSafetyResult = true

        } catch {
            safetyMessage =
                "We couldn't submit the report. Please try again."

            showSafetyResult = true
        }
    }// close report user function
    
    //add block sender function
    @MainActor
    private func blockSender() async {
        do {
            try await SafetyService.shared.blockUser(
                blockedUserID: message.senderID
            )

            safetyMessage = "This sender has been blocked."
            showSafetyResult = true

        } catch {
            safetyMessage =
                "We couldn't block this sender. Please try again."

            showSafetyResult = true
        }
    }//close block sender
    
}
