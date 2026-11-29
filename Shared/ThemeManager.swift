import Foundation
import UIKit

/// পুরোনো API (currentThemeID / currentTheme / hapticsEnabled / soundEnabled) অপরিবর্তিত রাখা হয়েছে,
/// কিন্তু সব মান এখন KeyboardSettings (App Group) থেকে আসে।
final class ThemeManager {
    static let shared = ThemeManager()
    private init() {}

    var currentThemeID: String {
        get { return KeyboardSettings.selectedThemeID }
        set { KeyboardSettings.selectedThemeID = newValue }
    }

    var currentTheme: KeyboardTheme {
        return KeyboardTheme.theme(forID: currentThemeID)
    }

    var hapticsEnabled: Bool {
        get { return KeyboardSettings.hapticsEnabled }
        set { KeyboardSettings.hapticsEnabled = newValue }
    }

    var soundEnabled: Bool {
        get { return KeyboardSettings.soundEnabled }
        set { KeyboardSettings.soundEnabled = newValue }
    }
}
