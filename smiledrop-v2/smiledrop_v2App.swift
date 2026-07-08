//
//  smiledrop_v2App.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 6/25/26.
//

import SwiftUI
import FirebaseCore

@main
struct smiledrop_v2App: App {
    
    init() {
        FirebaseApp.configure()
        print("Firebase connected successfully")
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
