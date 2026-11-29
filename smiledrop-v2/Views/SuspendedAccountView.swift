//
//  SuspendedAccountView.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/27/26.
//

import SwiftUI

struct SuspendedAccountView: View {

    @EnvironmentObject private var authManager: AuthManager
    @Environment(\.openURL) private var openURL

    @State private var signOutError: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {

                    Image(systemName: "shield.lefthalf.filled")
                        .font(.system(size: 65))
                        .foregroundStyle(.orange)

                    Text("Account Under Review")
                        .font(.title2.bold())

                    Text("""
                    Your account has been temporarily suspended \
                    following community safety concerns.
                    """)
                    .foregroundStyle(.secondary)

                    Text("""
                    While your account is under review, you \
                    cannot send or receive SmileDrops.
                    """)
                    .foregroundStyle(.secondary)

                    Text("""
                    If you believe this restriction was applied \
                    in error, please contact our support team.
                    """)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                    // Contact Support

                    Button {
                        if let url = URL(
                            string: "mailto:intellectllc.lv@gmail.com?subject=SmileDrop%20Account%20Review"
                        ) {
                            openURL(url)
                        }
                    } label: {
                        Label(
                            "Contact Support",
                            systemImage: "envelope"
                        )
                        .frame(maxWidth: .infinity)
                        .padding(8)
                    }
                    .buttonStyle(.borderedProminent)

                    // Delete Account

                    NavigationLink {
                        DeleteAccountReasonView(
                            onDeleteRequested: { feedback in
                                Task {
                                    await authManager.deleteAccount(
                                        feedback: feedback
                                    )
                                }
                            },
                            onCancelDeletion: {}
                        )
                    } label: {
                        Label(
                            "Delete Account",
                            systemImage: "trash"
                        )
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity)
                        .padding(8)
                    }
                    .buttonStyle(.bordered)

                    // Sign Out

                    Button {
                        do {
                            try authManager.signOut()
                        } catch {
                            signOutError = error.localizedDescription
                        }
                    } label: {
                        Label(
                            "Sign Out",
                            systemImage: "rectangle.portrait.and.arrow.right"
                        )
                        .frame(maxWidth: .infinity)
                        .padding(8)
                    }
                    .buttonStyle(.bordered)

                    Text("SmileDrop Community Safety")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
                .padding(28)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Account Status")
            .navigationBarTitleDisplayMode(.inline)
            .alert(
                "Sign Out Error",
                isPresented: Binding(
                    get: { signOutError != nil },
                    set: { if !$0 { signOutError = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    signOutError = nil
                }
            } message: {
                Text(signOutError ?? "")
            }
        }
    }
}
