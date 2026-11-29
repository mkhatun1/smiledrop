import SwiftUI

struct ContentView: View {

    @StateObject private var authManager = AuthManager()

    var body: some View {

        Group {

            if authManager.isLoading {

                ProgressView("Loading Smile Drop...")

            } else if authManager.user == nil {

                AuthenticationView()

            } else if !authManager.isEmailVerified {

                EmailVerificationView()

            } else if authManager.isAccountSuspended {

                SuspendedAccountView()

            } else if !authManager.isAccountStatusVerified {

                VStack(spacing: 20) {

                    ProgressView()

                    Text("Verifying your account...")
                        .font(.headline)

                    Button("Retry") {
                        authManager.retryAccountStatus()
                    }

                    Button("Sign Out", role: .destructive) {
                        try? authManager.signOut()
                    }
                }
                .padding()

            } else if !authManager.isAccountReady {

                SmileNameOnboardingView()

            } else {

                SmileDropMainView()

            }
        }
        .environmentObject(authManager)
        .disabled(authManager.isDeletingAccount)
        .overlay {

            if authManager.isDeletingAccount {

                ZStack {

                    Color.black.opacity(0.35)
                        .ignoresSafeArea()

                    VStack(spacing: 16) {

                        ProgressView()
                            .scaleEffect(1.3)

                        Text("Deleting your account...")
                            .font(.headline)

                        Text("Sorry to see you leave. Please wait while we securely remove your account and associated data.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(28)
                    .frame(maxWidth: 300)
                    .background(.regularMaterial)
                    .cornerRadius(20)
                }
            }
        }
        .alert(
            "Account Deletion",
            isPresented: Binding(
                get: {
                    authManager.accountDeletionError != nil
                },
                set: { presented in
                    if !presented {
                        authManager.accountDeletionError = nil
                    }
                }
            )
        ) {

            Button("OK", role: .cancel) {
                authManager.accountDeletionError = nil
            }

        } message: {

            Text(authManager.accountDeletionError ?? "")

        }
    }
}

#Preview {
    ContentView()
}
