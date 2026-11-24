import SwiftUI
import FirebaseAuth
import FirebaseFirestore

struct EmailVerificationView: View {
    @EnvironmentObject private var authManager: AuthManager
    @State private var working = false
    @State private var notice = ""
    @State private var showNotice = false

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "envelope.badge.shield.half.filled")
                .font(.system(size: 58))
                .foregroundStyle(.blue)
            Text("Verify your email")
                .font(.title.bold())
            Text("We sent a verification link to \(authManager.user?.email ?? "your email"). Open the link, then return here.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("I've Verified My Email") {
                Task {
                    working = true
                    defer { working = false }
                    do {
                        try await authManager.refreshEmailVerification()
                        if !authManager.isEmailVerified {
                            notice = "Your email is not verified yet. Open the verification link, then try again."
                            showNotice = true
                        }
                    } catch {
                        notice = error.localizedDescription
                        showNotice = true
                    }
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(working)
            Button("Resend Verification Email") {
                Task {
                    working = true
                    defer { working = false }
                    do {
                        try await authManager.resendVerificationEmail()
                        notice = "Verification email sent. Check your inbox and spam folder."
                    } catch {
                        notice = error.localizedDescription
                    }
                    showNotice = true
                }
            }
            .disabled(working)
            Button("Sign Out") {
                do { try authManager.signOut() }
                catch {
                    notice = error.localizedDescription
                    showNotice = true
                }
            }
            .disabled(working)
        }
        .padding(28)
        .frame(maxWidth: 440)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .alert("SmileDrop", isPresented: $showNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(notice)
        }
    }
}
