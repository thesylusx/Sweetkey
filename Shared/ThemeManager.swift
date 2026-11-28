import Foundation
import UIKit

final class ThemeManager {
    static let shared = ThemeManager()
    private let suiteName = "group.com.sweet.customkeyboard"
    
    var currentThemeID: String {
        get { UserDefaults(suiteName: suiteName)?.string(forKey: "selectedTheme") ?? "dark" }
        set { UserDefaults(suiteName: suiteName)?.set(newValue, forKey: "selectedTheme") }
    }
    
    var currentTheme: KeyboardTheme {
        switch currentThemeID {
        case "light": return .light
        case "neon": return .neon
        case "amoled": return .amoled
        default: return .defaultDark
        }
    }
    
    var hapticsEnabled: Bool {
        get { UserDefaults(suiteName: suiteName)?.bool(forKey: "haptics") ?? true }
        set { UserDefaults(suiteName: suiteName)?.set(newValue, forKey: "haptics") }
    }
    
    var soundEnabled: Bool {
        get { UserDefaults(suiteName: suiteName)?.bool(forKey: "sound") ?? true }
        set { UserDefaults(suiteName: suiteName)?.set(newValue, forKey: "sound") }
    }
}