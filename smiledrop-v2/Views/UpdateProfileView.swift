
//
//  UpdateProfileView.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/23/26.
//

import SwiftUI

struct UpdateProfileView: View {

    @EnvironmentObject private var authManager: AuthManager

    @State private var smileName = ""
    @State private var isSaving = false
    @State private var showMessage = false
    @State private var message = ""
    @State private var showPhoneVerification = false

    private var maskedPhoneNumber: String {

        guard let number = authManager.phoneNumber,
              !number.isEmpty else {

            return "Not added"
        }

        return "•••••• \(number.suffix(4))"
    }

    private var cleanedSmileName: String {

        smileName.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
    }

    private var isSmileNameValid: Bool {

        cleanedSmileName.range(
            of: "^[A-Za-z0-9_]{3,20}$",
            options: .regularExpression
        ) != nil
    }

    private var hasChanges: Bool {

        cleanedSmileName != authManager.smileName
    }

    var body: some View {

        Form {

            // MARK: - Public Profile

            Section {

                TextField("Smile Name", text: $smileName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                HStack {

                    Text("Country")

                    Spacer()

                    Text(
                        authManager.verifiedCountry
                        ?? authManager.country
                    )
                    .foregroundStyle(.secondary)

                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

            } header: {

                Text("Public Profile")

            } footer: {

                VStack(alignment: .leading, spacing: 6) {

                    Text(
                        "Use 3–20 letters, numbers, or underscores for your Smile Name."
                    )
                    .foregroundStyle(
                        smileName.isEmpty || isSmileNameValid
                        ? Color.secondary
                        : Color.red
                    )

                    Text(
                        "Your country is determined by your verified phone number."
                    )
                    .foregroundStyle(.secondary)
                }
            }

            // MARK: - Account Email

            Section("Account Email") {

                Text(authManager.user?.email ?? "")
                    .foregroundStyle(.secondary)

                Text("Your registered email address cannot be changed.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // MARK: - Phone Number

            Section {

                HStack {

                    Text("Phone Number")

                    Spacer()

                    Text(maskedPhoneNumber)
                        .foregroundStyle(.secondary)
                }

                if authManager.isPhoneVerified {

                    Label(
                        "Verified",
                        systemImage: "checkmark.circle.fill"
                    )
                    .font(.subheadline)
                    .foregroundStyle(.green)

                } else {

                    Button {

                        showPhoneVerification = true

                    } label: {

                        HStack {

                            Image(systemName: "phone")
                                .foregroundStyle(.blue)

                            Text("Add Phone Number")
                                .foregroundStyle(.primary)

                            Spacer()

                            Image(systemName: "chevron.right")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

            } header: {

                Text("Phone Number")

            } footer: {

                Text("""
                Your phone number is private and is not \
                shared with other SmileDrop users.
                """)
            }

            // MARK: - Password

            Section {

                NavigationLink {

                    ChangePasswordView()
                        .environmentObject(authManager)

                } label: {

                    HStack(spacing: 12) {

                        Image(systemName: "lock")
                            .foregroundStyle(.blue)

                        Text("Change Password")
                            .foregroundStyle(.primary)
                    }
                }

            } header: {

                Text("Password")

            } footer: {

                Text("Update your account password securely.")
            }

            // MARK: - Save Changes

            Section {

                Button {

                    saveProfile()

                } label: {

                    HStack {

                        Spacer()

                        if isSaving {

                            ProgressView()

                        } else {

                            Text("Save Changes")
                                .font(.headline)
                        }

                        Spacer()
                    }
                }
                .disabled(
                    isSaving ||
                    !hasChanges ||
                    !isSmileNameValid ||
                    authManager.verifiedCountry == nil
                )
            }
        }
        .navigationTitle("Update Profile")
        .navigationBarTitleDisplayMode(.inline)
        .disabled(isSaving)
        .onAppear {

            smileName = authManager.smileName
        }
        .sheet(isPresented: $showPhoneVerification) {

            PhoneVerificationView()
                .environmentObject(authManager)
        }
        .alert("SmileDrop", isPresented: $showMessage) {

            Button("OK", role: .cancel) {}

        } message: {

            Text(message)
        }
    }

    // MARK: - Save Profile

    @MainActor
    private func saveProfile() {

        guard !isSaving else { return }

        guard isSmileNameValid else {

            message = """
            Smile Name must contain 3–20 letters, \
            numbers, or underscores.
            """

            showMessage = true
            return
        }

        guard let verifiedCountry = authManager.verifiedCountry else {

            message = "Please verify your phone number first."

            showMessage = true
            return
        }

        guard hasChanges else {

            message = "No changes were made."

            showMessage = true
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
                    country: verifiedCountry
                )

                smileName = authManager.smileName

                message = "Your profile has been updated successfully."

            } catch {

                message = error.localizedDescription
            }

            showMessage = true
        }
    }
}
