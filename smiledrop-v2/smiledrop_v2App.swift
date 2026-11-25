
import SwiftUI
import FirebaseAuth

@main
struct smiledrop_v2App: App {

    @UIApplicationDelegateAdaptor(AppDelegate.self)
    private var delegate

    @AppStorage("appAppearance")
    private var appAppearance: AppAppearance = .system

    var body: some Scene {

        WindowGroup {

            ContentView()
                .preferredColorScheme(appAppearance.colorScheme)
                .onOpenURL { url in
                    _ = Auth.auth().canHandle(url)
                }
        }
    }
}
