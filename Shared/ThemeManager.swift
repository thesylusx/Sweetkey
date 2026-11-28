import Foundation
import UIKit

final class ThemeManager {
    static let shared = ThemeManager()
    private let suiteName = "group.com.sweet.customkeyboard"
    
    var currentTheme: KeyboardTheme {
        return .defaultDark // এখানে লজিক দিয়ে থিম পরিবর্তন করা যাবে
    }
    
    var hapticsEnabled: Bool {
        get { UserDefaults(suiteName: suiteName)?.bool(forKey: "haptics") ?? true }
        set { UserDefaults(suiteName: suiteName)?.set(newValue, forKey: "haptics") }
    }
    
    var soundEnabled: Bool {
        get { UserDefaults(suiteName: suiteName)?.bool(forKey: "sound") ?? false }
        set { UserDefaults(suiteName: suiteName)?.set(newValue, forKey: "sound") }
    }
}