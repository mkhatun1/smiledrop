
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

            } else if !authManager.isAccountReady {

                SmileNameOnboardingView()

            } else {

                SmileDropMainView()
            }
        }
        .environmentObject(authManager)
    }
}

#Preview {
    ContentView()
}
