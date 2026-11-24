//
//  smiledrop_v2App.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 6/25/26.
//


//import SwiftUI
//import FirebaseCore
//import FirebaseAuth
//import FirebaseFirestore
//
//class AppDelegate: NSObject, UIApplicationDelegate {
//    func application(
//        _ application: UIApplication,
//        didFinishLaunchingWithOptions launchOptions:
//            [UIApplication.LaunchOptionsKey: Any]? = nil
//    ) -> Bool {
//        FirebaseApp.configure()
//        return true
//    }
//}

//@main
//struct smiledrop_v2App: App {
//    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
//
//    var body: some Scene {
//        WindowGroup {
//            ContentView()
//        }
//    }
//}


import SwiftUI
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

@main
struct smiledrop_v2App: App {
    init() {
        FirebaseApp.configure()

        #if DEBUG && !PRODUCTION_TEST
        #if targetEnvironment(simulator)
        let emulatorHost = "127.0.0.1"
        #else
        let emulatorHost = "192.168.0.62"
        #endif

        Auth.auth().useEmulator(
            withHost: emulatorHost,
            port: 9099
        )

        let settings = Firestore.firestore().settings
        settings.host = "\(emulatorHost):8080"
        settings.isSSLEnabled = false
        settings.cacheSettings = MemoryCacheSettings()
        Firestore.firestore().settings = settings
        #endif
    }

    @AppStorage("appAppearance")
    private var appAppearance: AppAppearance = .system
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(appAppearance.colorScheme)
        }
    }
}
