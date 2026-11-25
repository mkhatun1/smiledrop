//
//  AppDelegate.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/25/26.
//


import UIKit
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

class AppDelegate: NSObject, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions:
            [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {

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

        print("Firebase Environment: LOCAL EMULATOR")

        #else

        print("Firebase Environment: ONLINE FIREBASE")

        application.registerForRemoteNotifications()

        #endif

        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken
        deviceToken: Data
    ) {
        Auth.auth().setAPNSToken(
            deviceToken,
            type: .unknown
        )
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification
        userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler:
            @escaping (UIBackgroundFetchResult) -> Void
    ) {
        if Auth.auth().canHandleNotification(userInfo) {
            completionHandler(.noData)
            return
        }

        completionHandler(.noData)
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError
        error: Error
    ) {
        print("APNs registration failed: \(error.localizedDescription)")
    }
}
