//
//  ProfileView.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/22/26.
//

import SwiftUI
import FirebaseAuth

// MARK: - Profile
struct ProfileView: View {
    @EnvironmentObject private var authManager: AuthManager

    @State private var showDeleteConfirmation = false
    @State private var isDeletingAccount = false
    @State private var deleteErrorMessage = ""
    @State private var showDeleteError = false

    private let privacyURL = URL(string: "https://mkhatun1.github.io/smiledrop-privacy/")!
    private let supportURL = URL(string: "mailto:intellectllc.lv@gmail.com")!

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    Text("💙")
                        .font(.system(size: 70))
//                    // MARK: - App Version
//                    Text(appVersion)
//                        .font(.system(size: 10))
//                        .foregroundStyle(.secondary)
//                        .frame(maxWidth: .infinity)
//                        .padding(.top, 20)
//                        .padding(.bottom, 8)

                    Text(authManager.smileName)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundColor(.navy)

                    Text(authManager.country)
                        .foregroundColor(.gray)

//                    VStack(spacing: 0) {
//                        profileRow(icon: "person.crop.circle", title: "Smile Name", value: authManager.smileName)
//                        Divider()
//                        profileRow(icon: "globe", title: "Country", value: authManager.country)
//                        Divider()
//                        profileRow(icon: "envelope", title: "Private email", value: authManager.user?.email ?? "")
//                    }
//                    .background(.ultraThinMaterial)
//                    .cornerRadius(18)
//                    .shadow(color: .blue.opacity(0.08), radius: 10)
//
//                    Text("Your email is private and is not shown to other users.")
//                        .font(.footnote)
//                        .foregroundColor(.gray)
//                        .multilineTextAlignment(.center)

                    VStack(alignment: .leading, spacing: 12) {
                        Label("Safety & Community", systemImage: "shield.checkered")
                            .font(.headline)
                            .foregroundStyle(.primary)

                        Text("Smile Drop is a kindness-only community. Harassment, hate, sexual content, threats, scams, and attempts to exchange personal contact information are not allowed.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 18))

                    // MARK: - Settings
                    NavigationLink {
                        SettingsView {
                            showDeleteConfirmation = true
                        }
                    } label: {
                        HStack {
                            Image(systemName: "gearshape")
                                .foregroundStyle(.blue)

                            Text("Settings")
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


                    // MARK: - Sign Out (KEEP EXISTING CODE)
                    Button(role: .destructive) {
                        try? authManager.signOut()
                    } label: {
                        Text("Sign Out")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(14)

                    
                    // MARK: - App Version
                    Text(appVersion)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                        .padding(.bottom, 35)
                    
                    // Compact actions at the bottom of the Profile screen.
//                    HStack(spacing: 10) {
//                        Link(destination: privacyURL) {
//                            actionTile(title: "Privacy", icon: "lock.shield", color: .blue)
//                        }
//                        .buttonStyle(.plain)
//
//                        Link(destination: supportURL) {
//                            actionTile(title: "Contact", icon: "envelope", color: .blue)
//                        }
//                        .buttonStyle(.plain)
//
//                        Button(role: .destructive) {
//                            showDeleteConfirmation = true
//                        } label: {
//                            actionTile(
//                                title: isDeletingAccount ? "Deleting..." : "Delete Account",
//                                icon: "trash",
//                                color: .red,
//                                isLoading: isDeletingAccount
//                            )
//                        }
//                        .buttonStyle(.plain)
//                        .disabled(isDeletingAccount)
//                    }
                }
                .padding()
            }
            .background(Color.blue.opacity(0.06))
            .navigationTitle("Profile")
            .confirmationDialog(
                "Delete Account?",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Permanently Delete Account", role: .destructive) {
                    Task { await deleteAccount() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your profile and account data will be permanently deleted. This cannot be undone.")
            }
            .alert("Unable to Delete Account", isPresented: $showDeleteError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(deleteErrorMessage)
            }
        }
    }

    private func actionTile(title: String, icon: String, color: Color, isLoading: Bool = false) -> some View {
        VStack(spacing: 8) {
            if isLoading {
                ProgressView()
                    .frame(height: 24)
            } else {
                Image(systemName: icon)
                    .font(.system(size: 22))
                    .frame(height: 24)
            }
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(color)
        .frame(maxWidth: .infinity)
        .frame(height: 70)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .contentShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - App Version Information
    private var appVersion: String {
        let version = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "1.0"

        let build = Bundle.main.object(
            forInfoDictionaryKey: "CFBundleVersion"
        ) as? String ?? "1"

        return "SmileDrop · Version \(version) (\(build))"
    }
    
    private func profileRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.gray)
                Text(value)
                    .font(.headline)
                    .foregroundColor(.navy)
            }
            Spacer()
        }
        .padding()
    }

    
    
    @MainActor
    private func deleteAccount() async {
        guard authManager.user != nil else {
            deleteErrorMessage = "No signed-in account was found."
            showDeleteError = true
            return
        }
        guard !isDeletingAccount else { return }
        isDeletingAccount = true
        defer { isDeletingAccount = false }

        do {
            let response = try await FirebaseFunctionsService.shared.deleteAccount()
            guard response["success"] as? Bool == true else {
                throw NSError(
                    domain: "SmileDrop",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "Account deletion could not be confirmed."]
                )
            }
            // Backend has deleted the Firebase account. Clear the local session.
            try? Auth.auth().signOut()
        } catch {
            deleteErrorMessage = error.localizedDescription
            showDeleteError = true
        }
    }
}
