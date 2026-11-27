
//
// ProfileView.swift
// smiledrop-v2
//

import SwiftUI

// MARK: - Profile

struct ProfileView: View {

    @EnvironmentObject private var authManager: AuthManager

    @State private var showProfileMenu = false

    var body: some View {

        NavigationStack {

            VStack(spacing: 0) {

                ScrollView {

                    VStack(spacing: 22) {

                        Text("💙")
                            .font(.system(size: 70))

                        Text(authManager.smileName)
                            .font(.system(
                                size: 30,
                                weight: .bold,
                                design: .rounded
                            ))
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
                    .disabled(authManager.isDeletingAccount)
                }
            }
            .sheet(isPresented: $showProfileMenu) {

                NavigationStack {

                    VStack(spacing: 0) {

                        List {

                            NavigationLink {

                                SettingsView(

                                    onDeleteRequested: { feedback in
                                        showProfileMenu = false

                                        Task {
                                            await deleteAccount(feedback: feedback)
                                        }
                                    },

                                    onCancelDeletion: {

                                        showProfileMenu = false
                                    }
                                )

                            } label: {

                                Label(
                                    "Settings",
                                    systemImage: "gearshape"
                                )
                            }
                        }
                        .listStyle(.insetGrouped)

                        Button(role: .destructive) {

                            showProfileMenu = false

                            try? authManager.signOut()

                        } label: {

                            Label(
                                "Sign Out",
                                systemImage: "rectangle.portrait.and.arrow.right"
                            )
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                        }
                        .background(Color.red.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .padding()
                        .disabled(authManager.isDeletingAccount)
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
                }
                .presentationDetents([.large])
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
    private func deleteAccount(
        feedback: AccountDeletionFeedback
    ) async {

        await authManager.deleteAccount(feedback: feedback)
    }
}
