import SwiftUI

struct ContentView: View {
    @StateObject private var authManager = AuthManager()
    var body: some View {
        Group {
            if authManager.isLoading {
                ProgressView("Loading Smile Drop...")
            } else if authManager.user != nil && !authManager.isEmailVerified {
                EmailVerificationView()
                    .environmentObject(authManager)
            } else if authManager.user != nil && !authManager.hasCompletedProfile {
                SmileNameOnboardingView()
                    .environmentObject(authManager)
            } else if authManager.user != nil {
                SmileDropMainView()
                    .environmentObject(authManager)
            } else {
                AuthenticationView()
                    .environmentObject(authManager)
            }
        }
    }
}

#Preview {
    ContentView()
}
