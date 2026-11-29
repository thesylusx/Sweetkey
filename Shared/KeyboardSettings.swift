import Foundation
import CoreGraphics

/// App Group-ভিত্তিক সব সেটিংসের একমাত্র উৎস।
/// Host App (SwiftUI) এবং Keyboard Extension দুটোই এই ফাইল থেকে একই key ও একই ডিফল্ট মান পড়ে।
enum KeyboardSettings {

    static let suiteName = "group.com.sweet.customkeyboard"

    static let defaults: UserDefaults = UserDefaults(suiteName: suiteName) ?? UserDefaults.standard

    // MARK: - Keys

    enum Key: String {
        case selectedTheme = "selectedTheme"
        case haptics = "haptics"
        case sound = "sound"
        case heightScale = "kb.heightScale"
        case longPressDelay = "kb.longPressDelay"
        case hidePopupKeys = "kb.hidePopupKeys"
        case autoCapitalization = "kb.autoCapitalization"
        case showNumberRow = "kb.showNumberRow"
        case hideEmojiButton = "kb.hideEmojiButton"
        case quickBackspace = "kb.quickBackspace"
        case showKeyPreview = "kb.showKeyPreview"
        case geminiAPIKey = "ai.geminiAPIKey"
        case geminiModel = "ai.geminiModel"
        case giphyAPIKey = "gif.giphyAPIKey"
        case pinnedTexts = "pinnedTexts"
        case heartbeat = "diag.keyboardHeartbeat"
    }

    // MARK: - Defaults

    enum Default {
        static let theme = "dark"
        static let haptics = true
        static let sound = true
        static let heightScale = 1.0
        static let longPressDelay = 0.4
        static let hidePopupKeys = false
        static let autoCapitalization = true
        static let showNumberRow = false
        static let hideEmojiButton = false
        static let quickBackspace = false
        static let showKeyPreview = true
        static let geminiModel = "gemini-flash-latest"
    }

    // MARK: - Snapshot (কিবোর্ড এক্সটেনশন একবারে সব পড়ে নেয়)

    struct Snapshot {
        var heightScale: Double
        var longPressDelay: Double
        var hidePopupKeys: Bool
        var autoCapitalization: Bool
        var showNumberRow: Bool
        var hideEmojiButton: Bool
        var quickBackspace: Bool
        var showKeyPreview: Bool
    }

    static func snapshot() -> Snapshot {
        return Snapshot(
            heightScale: heightScale,
            longPressDelay: longPressDelay,
            hidePopupKeys: hidePopupKeys,
            autoCapitalization: autoCapitalization,
            showNumberRow: showNumberRow,
            hideEmojiButton: hideEmojiButton,
            quickBackspace: quickBackspace,
            showKeyPreview: showKeyPreview
        )
    }

    // MARK: - Primitive readers

    private static func readBool(_ key: Key, fallback: Bool) -> Bool {
        guard defaults.object(forKey: key.rawValue) != nil else { return fallback }
        return defaults.bool(forKey: key.rawValue)
    }

    private static func readDouble(_ key: Key, fallback: Double) -> Double {
        guard defaults.object(forKey: key.rawValue) != nil else { return fallback }
        return defaults.double(forKey: key.rawValue)
    }

    // MARK: - Typed values

    static var selectedThemeID: String {
        get { return defaults.string(forKey: Key.selectedTheme.rawValue) ?? Default.theme }
        set { defaults.set(newValue, forKey: Key.selectedTheme.rawValue) }
    }

    static var hapticsEnabled: Bool {
        get { return readBool(.haptics, fallback: Default.haptics) }
        set { defaults.set(newValue, forKey: Key.haptics.rawValue) }
    }

    static var soundEnabled: Bool {
        get { return readBool(.sound, fallback: Default.sound) }
        set { defaults.set(newValue, forKey: Key.sound.rawValue) }
    }

    static var heightScale: Double {
        return min(1.2, max(0.8, readDouble(.heightScale, fallback: Default.heightScale)))
    }

    static var longPressDelay: Double {
        return min(1.0, max(0.15, readDouble(.longPressDelay, fallback: Default.longPressDelay)))
    }

    static var hidePopupKeys: Bool { return readBool(.hidePopupKeys, fallback: Default.hidePopupKeys) }
    static var autoCapitalization: Bool { return readBool(.autoCapitalization, fallback: Default.autoCapitalization) }
    static var showNumberRow: Bool { return readBool(.showNumberRow, fallback: Default.showNumberRow) }
    static var hideEmojiButton: Bool { return readBool(.hideEmojiButton, fallback: Default.hideEmojiButton) }
    static var quickBackspace: Bool { return readBool(.quickBackspace, fallback: Default.quickBackspace) }
    static var showKeyPreview: Bool { return readBool(.showKeyPreview, fallback: Default.showKeyPreview) }

    // MARK: - API keys

    static var geminiAPIKey: String {
        get { return (defaults.string(forKey: Key.geminiAPIKey.rawValue) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        set { defaults.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Key.geminiAPIKey.rawValue) }
    }

    static var geminiModel: String {
        let raw = (defaults.string(forKey: Key.geminiModel.rawValue) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? Default.geminiModel : raw
    }

    static var giphyAPIKey: String {
        get { return (defaults.string(forKey: Key.giphyAPIKey.rawValue) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        set { defaults.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Key.giphyAPIKey.rawValue) }
    }

    // MARK: - Pinned text

    static var pinnedTexts: [String] {
        get { return defaults.stringArray(forKey: Key.pinnedTexts.rawValue) ?? [] }
        set { defaults.set(newValue, forKey: Key.pinnedTexts.rawValue) }
    }

    // MARK: - Diagnostics

    /// কিবোর্ড এক্সটেনশন যতবার চালু হয়, এই সময় লিখে রাখে; Host App দেখে বুঝতে পারে App Group সত্যিই শেয়ার হচ্ছে কি না।
    static func touchHeartbeat() {
        defaults.set(Date().timeIntervalSince1970, forKey: Key.heartbeat.rawValue)
    }

    static var lastHeartbeat: Date? {
        let value = defaults.double(forKey: Key.heartbeat.rawValue)
        return value > 0 ? Date(timeIntervalSince1970: value) : nil
    }

    static var appGroupAvailable: Bool {
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: suiteName) != nil
    }

    // MARK: - Reset

    /// শুধু UI/টাইপিং সেটিংস ডিফল্টে ফেরায়। API key, পিন করা টেক্সট ও শেখা শব্দ অক্ষত থাকে।
    static func resetToDefaults() {
        let keys: [Key] = [
            .selectedTheme, .haptics, .sound, .heightScale, .longPressDelay,
            .hidePopupKeys, .autoCapitalization, .showNumberRow, .hideEmojiButton,
            .quickBackspace, .showKeyPreview
        ]
        for key in keys {
            defaults.removeObject(forKey: key.rawValue)
        }
    }
}
