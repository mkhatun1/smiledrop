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
    @State private var country = ""
    @State private var isSaving = false
    @State private var showMessage = false
    @State private var message = ""

    var body: some View {
        Form {
            Section("Public Profile") {
                TextField("Smile Name", text: $smileName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                TextField("Country", text: $country)
            }

            Section("Account Email") {
                Text(authManager.user?.email ?? "")
                    .foregroundStyle(.secondary)

                Text("Your registered email address cannot be changed.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Password") {
                Button {
                    sendPasswordReset()
                } label: {
                    HStack {
                        Image(systemName: "lock")
                            .foregroundStyle(.blue)

                        Text("Change Password")
                            .foregroundStyle(.primary)

                        Spacer()

                        Image(systemName: "chevron.right")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            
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
                .disabled(isSaving)
            }
        }
        .navigationTitle("Update Profile")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            smileName = authManager.smileName
            country = authManager.country
        }
        .alert("SmileDrop", isPresented: $showMessage) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    private func saveProfile() {
        let cleanName = smileName.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        let cleanCountry = country.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !cleanName.isEmpty, !cleanCountry.isEmpty else {
            message = "Smile Name and Country cannot be empty."
            showMessage = true
            return
        }

        // TODO: Connect to the existing Firebase profile-update
        // Cloud Function, preserving Smile Name uniqueness checks.
        message = "Profile editing is not connected yet."
        showMessage = true
    }
    
    private func sendPasswordReset() {
        guard let email = authManager.user?.email,
              !email.isEmpty else {
            message = "No account email was found."
            showMessage = true
            return
        }

        Task {
            do {
                try await authManager.resetPassword(email: email)
                message = "A password reset email has been sent to \(email)."
            } catch {
                message = error.localizedDescription
            }

            showMessage = true
        }
    }
}
