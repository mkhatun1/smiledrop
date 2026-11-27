//

//  SettingsView.swift

//  smiledrop-v2

//

//  Created by Mahfuza Khatun on 11/23/26.

//





import SwiftUI





struct SettingsView: View {


    let onDeleteRequested: (AccountDeletionFeedback) -> Void
    let onCancelDeletion: () -> Void



    @State private var showSafety = false


    private let privacyURL = URL(string: "https://mkhatun1.github.io/smiledrop-privacy/")!



    private let supportURL = URL(string: "mailto:intellectllc.lv@gmail.com")!



    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 22) {



                Text("Account")

                    .font(.subheadline)

                    .foregroundStyle(.secondary)



                NavigationLink {

                    AccountManagementView(

                        onDeleteRequested: onDeleteRequested,
                        onCancelDeletion: onCancelDeletion

                    )

                } label: {

                    settingsRow(

                        "Manage Account",

                        icon: "person.crop.circle"

                    )

                }

                .buttonStyle(.plain)

                Text("Preferences")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                NavigationLink {
                    AppearanceSettingsView()
                } label: {
                    settingsRow(
                        "Appearance",
                        icon: "circle.lefthalf.filled"
                    )
                }
                .buttonStyle(.plain)
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 16))

                Text("Support")

                    .font(.subheadline)

                    .foregroundStyle(.secondary)



                VStack(spacing: 0) {



                    NavigationLink {

                        FeedbackView()

                    } label: {

                        settingsRow(

                            "Send Feedback",

                            icon: "bubble.left"

                        )

                    }

                    .buttonStyle(.plain)



                    Divider()



                    Link(destination: supportURL) {

                        settingsRow(

                            "Contact Support",

                            icon: "envelope"

                        )

                    }

                    .buttonStyle(.plain)



                    Divider()



                    Button {

                        showSafety = true

                    } label: {

                        settingsRow(

                            "Safety & Community",

                            icon: "shield.checkered"

                        )

                    }

                    .buttonStyle(.plain)



                    Divider()



                    Link(destination: privacyURL) {

                        settingsRow(

                            "Privacy Policy",

                            icon: "lock.shield"

                        )

                    }

                    .buttonStyle(.plain)

                }

                .background(.ultraThinMaterial)

                .clipShape(

                    RoundedRectangle(cornerRadius: 16)

                )

            }

            .padding()

        }

        .background(Color.blue.opacity(0.06))

        .navigationTitle("Settings")

        .navigationBarTitleDisplayMode(.inline)

        .sheet(isPresented: $showSafety) {

            NavigationStack {

                ScrollView {

                    Text("""

                    Smile Drop is a kindness-only community.



                    Harassment, hate, sexual content, threats, scams, and attempts to exchange personal contact information are not allowed.

                    """)

                    .font(.body)

                    .padding()

                }

                .navigationTitle("Safety & Community")

                .navigationBarTitleDisplayMode(.inline)

                .toolbar {

                    ToolbarItem(placement: .confirmationAction) {

                        Button("Done") {

                            showSafety = false

                        }

                    }

                }

            }

        }

    }



    private func settingsRow(

        _ title: String,

        icon: String

    ) -> some View {

        HStack(spacing: 14) {

            Image(systemName: icon)

                .foregroundStyle(.blue)

                .frame(width: 26)



            Text(title)

                .foregroundStyle(.primary)



            Spacer()



            Image(systemName: "chevron.right")

                .foregroundStyle(.secondary)

        }

        .padding()

        .contentShape(Rectangle())

    }

}

//------------------------------------------------------

//AccountManagementView



struct AccountManagementView: View {


    let onDeleteRequested: (AccountDeletionFeedback) -> Void
    let onCancelDeletion: () -> Void


    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 16) {

                Text("Account Management")

                    .font(.headline)

                // MARK: - Profile Information

                NavigationLink {

                    UpdateProfileView()

                } label: {

                    HStack(spacing: 14) {

                        Image(systemName: "person.crop.circle")

                            .foregroundStyle(.blue)



                        Text("Profile Information")

                            .foregroundStyle(.primary)



                        Spacer()



                        Image(systemName: "chevron.right")

                            .foregroundStyle(.secondary)

                    }

                    .padding()

                    .background(.ultraThinMaterial)

                    .clipShape(RoundedRectangle(cornerRadius: 16))

                }

                .buttonStyle(.plain)



                // MARK: - Delete Account Reasons

                NavigationLink {

                    DeleteAccountReasonView(

                        onDeleteRequested: onDeleteRequested,
                        onCancelDeletion: onCancelDeletion

    )

                } label: {

                    HStack {

                        Image(systemName: "trash")

                            .foregroundStyle(.red)



                        Text("Delete Account")

                            .foregroundStyle(.red)



                        Spacer()



                        Image(systemName: "chevron.right")

                            .foregroundStyle(.secondary)

                    }

                    .padding()

                    .background(.ultraThinMaterial)

                    .clipShape(RoundedRectangle(cornerRadius: 16))

                }

                .buttonStyle(.plain)

            }

            .padding()

        }

        .background(Color.blue.opacity(0.06))

        .navigationTitle("Manage Account")

        .navigationBarTitleDisplayMode(.inline)

    }

}



struct DeleteAccountReasonView: View {


    let onDeleteRequested: (AccountDeletionFeedback) -> Void
    let onCancelDeletion: () -> Void


    @State private var selectedReason: String?

    @State private var additionalDetails = ""
    @State private var showDeleteConfirmation = false

    private var canContinue: Bool {
        guard let selectedReason else { return false }

        if selectedReason == "Other" {
            return !additionalDetails
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .isEmpty
        }

        return true
    }

    private let reasons = [

        "I don't find the app useful",

        "I don't use the app enough",

        "Privacy concerns",

        "I found a better alternative",

        "Technical issues / bugs",
        
        "Prefer not to say",

        "Other"

    ]



    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 24) {

                Text("Why are you leaving SmileDrop?")

                    .font(.title2.bold())

                    .foregroundStyle(.primary)



                Text("Your feedback helps us improve. Please select your reson for leaving us.")

                    .font(.subheadline)

                    .foregroundStyle(.secondary)



                VStack(spacing: 0) {

                    ForEach(reasons, id: \.self) { reason in

                        Button {

                            selectedReason = reason

                        } label: {

                            HStack {

                                Text(reason)

                                    .foregroundStyle(.primary)



                                Spacer()



                                Image(systemName:

                                    selectedReason == reason

                                    ? "largecircle.fill.circle"

                                    : "circle"

                                )

                                .foregroundStyle(

                                    selectedReason == reason

                                    ? Color.blue

                                    : Color.secondary

                                )

                            }

                            .padding()

                            .contentShape(Rectangle())

                        }

                        .buttonStyle(.plain)



                        if reason != reasons.last {

                            Divider().padding(.leading)

                        }

                    }

                }

                .background(.ultraThinMaterial)

                .clipShape(RoundedRectangle(cornerRadius: 18))



                if selectedReason != nil {

                    VStack(alignment: .leading, spacing: 10) {

                        Text("Anything else you'd like to share? ")

                            .font(.subheadline)

                            .foregroundStyle(.secondary)


                        TextEditor(text: $additionalDetails)
                            .frame(minHeight: 100)
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .background(.ultraThinMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .onChange(of: additionalDetails) { _, newValue in
                                if newValue.count > 1000 {
                                    additionalDetails = String(newValue.prefix(1000))
                                }
                            }

                        HStack {
                            Text("Please do not include personal or contact information.")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Spacer()

                            Text("\(additionalDetails.count)/1000")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Text("Limited feedback and account statistics may be retained for up to 24 months to help improve SmileDrop.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                    }

                }

            }

            .padding()

        }

        .safeAreaInset(edge: .bottom) {

            Button {
                guard canContinue else { return }
                showDeleteConfirmation = true
            } label: {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .disabled(!canContinue)
            .opacity(canContinue ? 1.0 : 0.5)

            .padding()

            .background(.regularMaterial)

        }

        .background(Color.blue.opacity(0.06))

        .navigationTitle("Delete Account")

        .navigationBarTitleDisplayMode(.inline)

        
        .alert(
            "Permanently Delete Account?",
            isPresented: $showDeleteConfirmation
        ) {

            Button("Cancel Deletion", role: .cancel) {
                onCancelDeletion()
            }

            Button("Permanently Delete Account", role: .destructive) {

                guard let selectedReason else { return }

                let feedback = AccountDeletionFeedback(
                    reason: selectedReason,
                    additionalDetails: additionalDetails
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                )

                onDeleteRequested(feedback)
            }

        } message: {

            Text(
                """
                Your account, email address, phone number and date of birth will be deleted.

                Limited feedback and account statistics may be retained for up to 24 months for product improvement. Certain safety records may also be retained.

                This action cannot be undone.
                """
            )
        }

    }

}
