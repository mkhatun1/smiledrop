
//
//  ChangePasswordView.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/25/26.
//

import SwiftUI
import UIKit

struct ChangePasswordView: View {

    @EnvironmentObject private var authManager: AuthManager
    @Environment(\.dismiss) private var dismiss

    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""

    @State private var showCurrentPassword = false
    @State private var showNewPassword = false
    @State private var showConfirmPassword = false

    @State private var isUpdating = false
    @State private var showAlert = false
    @State private var updateSuccessful = false
    @State private var alertMessage = ""

    // MARK: - Password Validation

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

    // MARK: - Main View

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

                // Current Password

                VStack(alignment: .leading, spacing: 8) {

                    Text("Current Password")
                        .font(.headline)

                    passwordField(
                        "Enter current password",
                        text: $currentPassword,
                        isVisible: $showCurrentPassword,
                        contentType: .password
                    )
                }

                Divider()

                // New Password

                VStack(alignment: .leading, spacing: 8) {

                    Text("New Password")
                        .font(.headline)

                    passwordField(
                        "Enter new password",
                        text: $newPassword,
                        isVisible: $showNewPassword,
                        contentType: .newPassword
                    )
                }

                // Confirm New Password

                VStack(alignment: .leading, spacing: 8) {

                    Text("Confirm New Password")
                        .font(.headline)

                    passwordField(
                        "Confirm new password",
                        text: $confirmPassword,
                        isVisible: $showConfirmPassword,
                        contentType: .newPassword
                    )
                }

                // Password Requirements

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

                // Update Password Button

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

    // MARK: - Reusable Password Field

    private func passwordField(
        _ placeholder: String,
        text: Binding<String>,
        isVisible: Binding<Bool>,
        contentType: UITextContentType
    ) -> some View {

        HStack(spacing: 12) {

            Group {

                if isVisible.wrappedValue {

                    TextField(
                        placeholder,
                        text: text
                    )

                } else {

                    SecureField(
                        placeholder,
                        text: text
                    )
                }
            }
            .textContentType(contentType)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()

            Button {

                isVisible.wrappedValue.toggle()

            } label: {

                Image(
                    systemName: isVisible.wrappedValue
                    ? "eye.slash"
                    : "eye"
                )
                .font(.system(size: 18))
                .foregroundStyle(.secondary)
                .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                isVisible.wrappedValue
                ? "Hide password"
                : "Show password"
            )
        }
        .padding()
        .background(.ultraThinMaterial)
        .cornerRadius(14)
    }

    // MARK: - Password Requirement Row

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

    // MARK: - Update Password

    @MainActor
    private func updatePassword() async {

        guard canUpdate else { return }

        isUpdating = true
        updateSuccessful = false

        showCurrentPassword = false
        showNewPassword = false
        showConfirmPassword = false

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
