
import SwiftUI

struct SmileNameOnboardingView: View {

    @EnvironmentObject private var authManager: AuthManager

    @State private var smileName = ""
    @State private var isSaving = false
    @State private var alertMessage = ""
    @State private var showAlert = false
    @State private var showPhoneVerification = false
    @State private var dateOfBirth = Date()

    // MARK: - Existing Profile

    private var existingSmileName: String {
        authManager.smileName.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
    }

    private var isExistingUser: Bool {
        !existingSmileName.isEmpty
    }

    private var cleanedSmileName: String {
        if isExistingUser {
            return existingSmileName
        }

        return smileName.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
    }

    // MARK: - Validation

    private var isSmileNameValid: Bool {
        cleanedSmileName.range(
            of: "^[A-Za-z0-9_]{3,20}$",
            options: .regularExpression
        ) != nil
    }

    private var isAgeValid: Bool {
        authManager.isAgeConfirmed ||
        AgeEligibility.isEligible(dateOfBirth)
    }

    private var canContinue: Bool {
        (isExistingUser || isSmileNameValid) &&
        authManager.isPhoneVerified &&
        authManager.verifiedCountry != nil &&
        isAgeValid &&
        !isSaving
    }

    // MARK: - User Interface

    var body: some View {

        NavigationStack {

            ScrollView {

                VStack(spacing: 24) {

                    Text("💙")
                        .font(.system(size: 72))

                    Text(
                        isExistingUser
                        ? "Complete Verification"
                        : "Complete Your Profile"
                    )
                    .font(.system(
                        size: 32,
                        weight: .bold,
                        design: .rounded
                    ))
                    .foregroundColor(.navy)
                    .multilineTextAlignment(.center)

                    Text(
                        isExistingUser
                        ? "Complete your remaining verification steps to continue using SmileDrop."
                        : "Verify your account and choose how other Smile Matches will know you."
                    )
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)

                    // MARK: - Date of Birth

                    if !authManager.isAgeConfirmed {

                        VStack(alignment: .leading, spacing: 8) {

                            Text("Date of Birth")
                                .font(.headline)
                                .foregroundColor(.navy)

                            DatePicker(
                                "Date of Birth",
                                selection: $dateOfBirth,
                                in: ...Date(),
                                displayedComponents: .date
                            )
                            .labelsHidden()
                            .frame(
                                maxWidth: .infinity,
                                alignment: .leading
                            )
                            .padding()
                            .background(.ultraThinMaterial)
                            .cornerRadius(14)

                            Text("You must be at least 13 years old. Your date of birth remains private.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)

                            if !AgeEligibility.isEligible(dateOfBirth) {

                                Text("Please select a valid date of birth.")
                                    .font(.footnote)
                                    .foregroundStyle(.red)
                            }
                        }
                    }

                    // MARK: - Phone Verification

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

                    // MARK: - Country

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

                    // MARK: - Smile Name (New Profiles Only)

                    if !isExistingUser {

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
                    }

                    // MARK: - Complete Account

                    Button {

                        saveProfile()

                    } label: {

                        Group {

                            if isSaving {

                                ProgressView()
                                    .tint(.white)

                            } else {

                                Text(
                                    isExistingUser
                                    ? "Complete Verification"
                                    : "Complete Account"
                                )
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

                    // MARK: - Sign Out

                    Button("Sign Out") {

                        try? authManager.signOut()
                    }
                    .foregroundStyle(.secondary)
                    .disabled(isSaving)
                }
                .padding(28)
            }
            .background(Color.blue.opacity(0.06))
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

    // MARK: - Save Profile

    private func saveProfile() {

        guard canContinue,
              let country = authManager.verifiedCountry
        else {
            return
        }

        let nameToSave = cleanedSmileName

        isSaving = true

        Task {

            defer {
                isSaving = false
            }

            do {

                if !authManager.isAgeConfirmed {

                    try await authManager.confirmAge(
                        dateOfBirth: dateOfBirth
                    )
                }

                try await authManager.saveProfile(
                    smileName: nameToSave,
                    country: country
                )

            } catch {

                alertMessage = error.localizedDescription
                showAlert = true
            }
        }
    }
}
