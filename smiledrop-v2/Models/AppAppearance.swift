//
//  AppAppearance.swift
//  smiledrop-v2
//
//  Created by Mahfuza Khatun on 11/24/26.
//

import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case system = "System Default"
    case light = "Light Mode"
    case dark = "Dark Mode"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }

    var icon: String {
        switch self {
        case .system:
            return "iphone"
        case .light:
            return "sun.max"
        case .dark:
            return "moon.fill"
        }
    }
}
