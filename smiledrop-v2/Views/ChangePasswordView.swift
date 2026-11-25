//
//  ChangePasswordView.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/25/26.
//


import SwiftUI

struct ChangePasswordView: View {

    @EnvironmentObject private var authManager: AuthManager
    @Environment(\.dismiss) private var dismiss

    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""

    @State private var isUpdating = false
    @State private var showAlert = false
    @State private var updateSuccessful = false
    @State private var alertMessage = ""

    private var hasMinimumLength: Bool {

        newPassword.count >= 8
    }

    private var isDifferentPassword: Bool {

        !newPassword.isEmpty &&
        newPassword != currentPassword
    }

    private var passwordsMatch: Bool {

        !newPassword.isEmpty &&
        newPassword == confirmPassword
    }

    private var canUpdate: Bool {

        !currentPassword.isEmpty &&
        hasMinimumLength &&
        isDifferentPassword &&
        passwordsMatch &&
        !isUpdating
    }

    var body: some View {

        ScrollView {

            VStack(spacing: 24) {

                Image(systemName: "lock.shield")
                    .font(.system(size: 55))
                    .foregroundStyle(.blue)

                Text("Change Password")
                    .font(.title2.bold())

                Text("Keep your SmileDrop account secure.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                // Current password

                VStack(alignment: .leading, spacing: 8) {

                    Text("Current Password")
                        .font(.headline)

                    SecureField(
                        "Enter current password",
                        text: $currentPassword
                    )
                    .textContentType(.password)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(14)
                }

                Divider()

                // New password

                VStack(alignment: .leading, spacing: 8) {

                    Text("New Password")
                        .font(.headline)

                    SecureField(
                        "Enter new password",
                        text: $newPassword
                    )
                    .textContentType(.newPassword)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(14)
                }

                // Confirm password

                VStack(alignment: .leading, spacing: 8) {

                    Text("Confirm New Password")
                        .font(.headline)

                    SecureField(
                        "Confirm new password",
                        text: $confirmPassword
                    )
                    .textContentType(.newPassword)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding()
                    .background(.ultraThinMaterial)
                    .cornerRadius(14)
                }

                // Password requirements

                VStack(alignment: .leading, spacing: 10) {

                    requirementRow(
                        "At least 8 characters",
                        isMet: hasMinimumLength
                    )

                    requirementRow(
                        "Different from current password",
                        isMet: isDifferentPassword
                    )

                    requirementRow(
                        "Passwords match",
                        isMet: passwordsMatch
                    )
                }
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )

                // Update password button

                Button {

                    Task {
                        await updatePassword()
                    }

                } label: {

                    Group {

                        if isUpdating {

                            ProgressView()
                                .tint(.white)

                        } else {

                            Text("Update Password")
                                .font(.headline)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                }
                .background(
                    canUpdate
                    ? Color.blue
                    : Color.gray.opacity(0.4)
                )
                .foregroundStyle(.white)
                .cornerRadius(14)
                .disabled(!canUpdate)
            }
            .padding(24)
            .disabled(isUpdating)
        }
        .navigationTitle("Change Password")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isUpdating)
        .alert(
            updateSuccessful
            ? "Password Updated"
            : "Unable to Update Password",
            isPresented: $showAlert
        ) {

            Button("OK") {

                if updateSuccessful {
                    dismiss()
                }
            }

        } message: {

            Text(alertMessage)
        }
    }

    private func requirementRow(
        _ title: String,
        isMet: Bool
    ) -> some View {

        HStack(spacing: 8) {

            Image(
                systemName: isMet
                ? "checkmark.circle.fill"
                : "circle"
            )
            .foregroundStyle(
                isMet ? Color.green : Color.secondary
            )

            Text(title)
                .foregroundStyle(.secondary)
        }
        .font(.footnote)
    }

    @MainActor
    private func updatePassword() async {

        guard canUpdate else { return }

        isUpdating = true
        updateSuccessful = false

        defer {
            isUpdating = false
        }

        do {

            try await authManager.changePassword(
                currentPassword: currentPassword,
                newPassword: newPassword
            )

            currentPassword = ""
            newPassword = ""
            confirmPassword = ""

            updateSuccessful = true

            alertMessage =
                "Your password has been updated successfully."

            showAlert = true

        } catch {

            currentPassword = ""

            alertMessage = error.localizedDescription

            showAlert = true
        }
    }
}
