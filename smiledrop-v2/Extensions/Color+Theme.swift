import SwiftUI
import UIKit

extension Color {
    /// Dark navy in Light Mode and high-contrast white in Dark Mode.
    /// Every view already using `.foregroundColor(.navy)` will adapt automatically.
    static let navy = Color(
        uiColor: UIColor { traits in
            if traits.userInterfaceStyle == .dark {
                return UIColor.white
            } else {
                return UIColor(
                    red: 0.03,
                    green: 0.11,
                    blue: 0.32,
                    alpha: 1.0
                )
            }
        }
    )
}
