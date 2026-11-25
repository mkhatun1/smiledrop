
import SwiftUI

struct SmileNameOnboardingView: View {

    @EnvironmentObject private var authManager: AuthManager

    @State private var smileName = ""
    @State private var isSaving = false
    @State private var alertMessage = ""
    @State private var showAlert = false
    @State private var showPhoneVerification = false

    private var cleanedSmileName: String {
        smileName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSmileNameValid: Bool {
        cleanedSmileName.range(
            of: "^[A-Za-z0-9_]{3,20}$",
            options: .regularExpression
        ) != nil
    }

    private var canContinue: Bool {
        isSmileNameValid &&
        authManager.isPhoneVerified &&
        authManager.verifiedCountry != nil &&
        !isSaving
    }

    var body: some View {

        NavigationStack {

            ScrollView {

                VStack(spacing: 24) {

                    Text("💙")
                        .font(.system(size: 72))

                    Text("Complete Your Profile")
                        .font(.system(
                            size: 32,
                            weight: .bold,
                            design: .rounded
                        ))
                        .foregroundColor(.navy)
                        .multilineTextAlignment(.center)

                    Text("Verify your phone number and choose how other Smile Matches will know you.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)

                    // Phone verification

                    VStack(alignment: .leading, spacing: 8) {

                        Text("Phone Number")
                            .font(.headline)
                            .foregroundColor(.navy)

                        if authManager.isPhoneVerified {

                            HStack {

                                Text(authManager.phoneNumber ?? "")

                                Spacer()

                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            }
                            .padding()
                            .background(.ultraThinMaterial)
                            .cornerRadius(14)

                        } else {

                            Button {
                                showPhoneVerification = true
                            } label: {

                                HStack {

                                    Image(systemName: "phone")

                                    Text("Verify Phone Number")

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                }
                                .padding()
                                .background(.ultraThinMaterial)
                                .cornerRadius(14)
                            }
                            .foregroundStyle(.blue)
                        }

                        Text("Your phone number is private and will not be shared with other users.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    // Automatically detected country

                    VStack(alignment: .leading, spacing: 8) {

                        Text("Country")
                            .font(.headline)
                            .foregroundColor(.navy)

                        HStack {

                            Image(systemName: "globe")

                            Text(
                                authManager.verifiedCountry
                                ?? "Automatically detected"
                            )

                            Spacer()

                            Image(systemName: "lock.fill")
                                .font(.caption)
                        }
                        .foregroundStyle(.secondary)
                        .padding()
                        .background(.ultraThinMaterial)
                        .cornerRadius(14)

                        Text("Your country is determined by your verified phone number.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    // Smile Name

                    VStack(alignment: .leading, spacing: 8) {

                        Text("Smile Name")
                            .font(.headline)
                            .foregroundColor(.navy)

                        TextField(
                            "Example: KindSoul",
                            text: $smileName
                        )
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding()
                        .background(.ultraThinMaterial)
                        .cornerRadius(14)
                        .disabled(!authManager.isPhoneVerified)

                        Text("Use 3–20 letters, numbers, or underscores. No spaces.")
                            .font(.footnote)
                            .foregroundColor(
                                smileName.isEmpty || isSmileNameValid
                                ? .gray
                                : .red
                            )
                    }

                    // Complete account

                    Button {
                        saveProfile()
                    } label: {

                        Group {

                            if isSaving {

                                ProgressView()
                                    .tint(.white)

                            } else {

                                Text("Complete Account")
                                    .font(.headline)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                    }
                    .background(
                        canContinue
                        ? Color.blue
                        : Color.gray.opacity(0.4)
                    )
                    .foregroundColor(.white)
                    .cornerRadius(14)
                    .disabled(!canContinue)

                    Button("Sign Out") {
                        try? authManager.signOut()
                    }
                    .foregroundStyle(.secondary)
                    .disabled(isSaving)
                }
                .padding(28)
            }
            .background(Color.blue.opacity(0.06))
            .onAppear {
                if smileName.isEmpty {
                    smileName = authManager.smileName
                }
            }
            .sheet(isPresented: $showPhoneVerification) {

                PhoneVerificationView()
                    .environmentObject(authManager)
            }
            .alert("Smile Drop", isPresented: $showAlert) {

                Button("OK", role: .cancel) {}

            } message: {

                Text(alertMessage)
            }
        }
    }

    private func saveProfile() {

        guard canContinue,
              let country = authManager.verifiedCountry
        else {
            return
        }

        isSaving = true

        Task {

            defer {
                isSaving = false
            }

            do {

                try await authManager.saveProfile(
                    smileName: cleanedSmileName,
                    country: country
                )

            } catch {

                alertMessage = error.localizedDescription
                showAlert = true
            }
        }
    }
}
