//
//  ProfileView.swift
//  smiledrop-v2
//

import SwiftUI
import FirebaseAuth

// MARK: - Profile
struct ProfileView: View {
    @EnvironmentObject private var authManager: AuthManager

    @State private var isDeletingAccount = false
    @State private var deleteErrorMessage = ""
    @State private var showDeleteError = false
    @State private var showProfileMenu = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 22) {
                        Text("💙")
                            .font(.system(size: 70))

                        Text(authManager.smileName)
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)

                        Text(authManager.country)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 32)
                    .padding(.horizontal)
                }

                Text(appVersion)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 20)
            }
            .background(Color.blue.opacity(0.06))
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showProfileMenu = true
                    } label: {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 22, weight: .medium))
                            .foregroundStyle(.primary)
                    }
                    .accessibilityLabel("Open Profile Menu")
                }
            }
            .sheet(isPresented: $showProfileMenu) {
                NavigationStack {
                    VStack(spacing: 0) {
                        List {
                            NavigationLink {
                                SettingsView(
                                    onDeleteRequested: {
                                        Task {
                                            await deleteAccount()
                                        }
                                    }  ,
                                    onCancelDeletion: {
                                        showProfileMenu = false
                                    }
                                )
    
                            } label: {
                                Label("Settings", systemImage: "gearshape")
                            }
                        }
                        .listStyle(.insetGrouped)

                        Button(role: .destructive) {
                            showProfileMenu = false
                            try? authManager.signOut()
                        } label: {
                            Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding()
                        }
                        .background(Color.red.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .padding()
                    }
                    .navigationTitle("Menu")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") {
                                showProfileMenu = false
                            }
                        }
                    }
                    .alert("Unable to Delete Account", isPresented: $showDeleteError) {
                        Button("OK", role: .cancel) {}
                    } message: {
                        Text(deleteErrorMessage)
                    }
                }
                .presentationDetents([.large])
            }
            .alert("Unable to Delete Account", isPresented: $showDeleteError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(deleteErrorMessage)
            }
        }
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

    // MARK: - Firebase Account Deletion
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
                    userInfo: [
                        NSLocalizedDescriptionKey: "Account deletion could not be confirmed."
                    ]
                )
            }
            // The backend has deleted the Firebase account. Clear the local session.
            try? Auth.auth().signOut()
        } catch {
            deleteErrorMessage = error.localizedDescription
            showDeleteError = true
        }
    }
}
