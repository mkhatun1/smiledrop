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
    @State private var showPhoneVerification = false
    
    
    private var maskedPhoneNumber: String {

        guard let number = authManager.phoneNumber,
              !number.isEmpty else {
            return "Not added"
        }

        return "•••••• \(number.suffix(4))"
    }
    
    
    private var hasChanges: Bool {
        smileName.trimmingCharacters(in: .whitespacesAndNewlines)
            != authManager.smileName ||
        country.trimmingCharacters(in: .whitespacesAndNewlines)
            != authManager.country
    }
    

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
                .disabled(isSaving || !hasChanges)
            }
        }
        .navigationTitle("Update Profile")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            smileName = authManager.smileName
            country = authManager.country
        }
        
        .sheet(isPresented: $showPhoneVerification) {

            NavigationStack {

                VStack(spacing: 20) {

                    Image(systemName: "phone.badge.checkmark")
                        .font(.system(size: 50))
                        .foregroundStyle(.blue)

                    Text("Verify Your Phone Number")
                        .font(.title2.bold())

                    Text("Phone verification is coming soon.")
                        .foregroundStyle(.secondary)
                }
                .padding()
                .navigationTitle("Phone Verification")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {

                    ToolbarItem(placement: .cancellationAction) {

                        Button("Cancel") {
                            showPhoneVerification = false
                        }
                    }
                }
            }
        }
        
        .alert("SmileDrop", isPresented: $showMessage) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    @MainActor
    private func saveProfile() {

        guard !isSaving else { return }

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

        guard cleanName.count >= 3, cleanName.count <= 30 else {
            message = "Smile Name must be between 3 and 30 characters."
            showMessage = true
            return
        }

        guard cleanCountry.count >= 2, cleanCountry.count <= 80 else {
            message = "Please enter a valid country."
            showMessage = true
            return
        }

        guard cleanName != authManager.smileName ||
              cleanCountry != authManager.country else {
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
                    smileName: cleanName,
                    country: cleanCountry
                )

                smileName = authManager.smileName
                country = authManager.country

                message = "Your profile has been updated successfully."

            } catch {
                message = error.localizedDescription
            }

            showMessage = true
        }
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
