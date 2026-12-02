import Foundation
import CoreGraphics

/// সব সেটিংসের একমাত্র উৎস।
/// Host App (SwiftUI) এবং Keyboard Extension দুটোই এই ফাইল থেকে একই key ও একই ডিফল্ট মান পড়ে।
///
/// ইউজারের নিজস্ব Apple Developer অ্যাকাউন্ট নেই (শেয়ার্ড সার্টিফিকেট) — তাই App Group ব্যবহার করা হয় না।
/// সব সেটিংস **কঠোরভাবে `UserDefaults.standard`-এ** সেভ হয়। কোনো App Group / suite / provisioning profile
/// খোঁজা হয় না, যাতে ভুল করেও রিসেলারের (বা অন্য কারো) গ্রুপে সেটিংস না লেখা হয়।
/// Host App ও Keyboard Extension আলাদা স্টোরেজ দেখে; কিবোর্ডের সেটিংস কিবোর্ডের ভেতরের ⚙️ প্যানেল থেকেই বদলাতে হয়।
enum KeyboardSettings {

    // MARK: - Storage (শুধু UserDefaults.standard)

    /// পুরোনো কোডের সাথে compile-সামঞ্জস্যের জন্য রাখা; এটি আর কোথাও ব্যবহৃত গ্রুপ নয়, শুধু একটি নাম।
    static let defaultGroupID = "group.com.sweet.customkeyboard"

    struct StorageResolution {
        /// সবসময় nil — কোনো App Group ব্যবহার হয় না
        let groupID: String?
        /// সবসময় খালি
        let candidates: [String]
        /// provisioning profile আর পড়া হয় না
        let profileFound: Bool
        /// সবসময় খালি
        let profileGroups: [String]
    }

    static let storage = StorageResolution(groupID: nil, candidates: [], profileFound: false, profileGroups: [])

    /// শুধু তথ্যের জন্য (compile-সামঞ্জস্য); এই নামে কোনো suite খোলা হয় না
    static var suiteName: String {
        return defaultGroupID
    }

    /// App Group কখনোই ব্যবহার হয় না
    static var appGroupAvailable: Bool {
        return false
    }

    /// শেয়ার্ড ফাইল ফোল্ডার নেই (App Group নেই)
    static var sharedContainerURL: URL? {
        return nil
    }

    /// সব সেটিংস এখান থেকে পড়া/লেখা হয় — কঠোরভাবে UserDefaults.standard
    static let defaults: UserDefaults = UserDefaults.standard

    /// অ্যাপ ও কিবোর্ডের ডায়াগনস্টিক আউটপুট
    static var diagnosticSummary: String {
        return "স্টোরেজ: UserDefaults.standard (App Group ব্যবহৃত হয় না)"
    }

    // MARK: - Keys

    enum Key: String {
        case selectedTheme = "selectedTheme"
        case haptics = "haptics"
        case sound = "sound"
        case heightScale = "kb.heightScale"
        case fontScale = "kb.fontScale"
        case longPressDelay = "kb.longPressDelay"
        case hidePopupKeys = "kb.hidePopupKeys"
        case autoCapitalization = "kb.autoCapitalization"
        case showNumberRow = "kb.showNumberRow"
        case hideEmojiButton = "kb.hideEmojiButton"
        case quickBackspace = "kb.quickBackspace"
        case showKeyPreview = "kb.showKeyPreview"
        case keyCornerRadius = "kb.keyCornerRadius"
        case autoCorrect = "kb.autoCorrect"
        case geminiAPIKey = "ai.geminiAPIKey"
        case geminiModel = "ai.geminiModel"
        case giphyAPIKey = "gif.giphyAPIKey"
        case pinnedTexts = "pinnedTexts"
        case heartbeat = "diag.keyboardHeartbeat"
        case customBackground = "theme.custom.background"
        case customKeyColor = "theme.custom.key"
        case customAccent = "theme.custom.accent"
        case customText = "theme.custom.text"
    }

    // MARK: - Defaults

    enum Default {
        static let theme = "dark"
        static let haptics = true
        static let sound = true
        static let heightScale = 1.0
        static let fontScale = 1.0
        static let longPressDelay = 0.4
        static let hidePopupKeys = false
        static let autoCapitalization = true
        static let showNumberRow = false
        static let hideEmojiButton = false
        static let quickBackspace = false
        static let showKeyPreview = true
        static let keyCornerRadius = 5.5
        static let autoCorrect = true
        static let geminiModel = "gemini-flash-latest"
        static let customBackground = "#1C1C1E"
        static let customKeyColor = "#3A3A3C"
        static let customAccent = "#0A84FF"
        /// খালি = অটো (কী-এর রংয়ের উজ্জ্বলতা অনুযায়ী সাদা/কালো)
        static let customText = ""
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
        var fontScale: Double = Default.fontScale
        var keyCornerRadius: Double = Default.keyCornerRadius
        var autoCorrect: Bool = Default.autoCorrect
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
            showKeyPreview: showKeyPreview,
            fontScale: fontScale,
            keyCornerRadius: keyCornerRadius,
            autoCorrect: autoCorrect
        )
    }

    /// সব সেটিংসের একটি স্বাক্ষর-স্ট্রিং; বদলালে কিবোর্ড লাইভ রিলোড করে (Live Test-এর জন্য)
    static var settingsSignature: String {
        let parts: [String] = [
            selectedThemeID,
            customBackgroundHex, customKeyHex, customAccentHex, customTextHex,
            String(heightScale), String(fontScale), String(longPressDelay),
            String(hidePopupKeys), String(autoCapitalization), String(showNumberRow),
            String(hideEmojiButton), String(quickBackspace), String(showKeyPreview),
            String(keyCornerRadius), String(autoCorrect),
            String(hapticsEnabled), String(soundEnabled)
        ]
        return parts.joined(separator: "|")
    }

    /// থিম-সংক্রান্ত সেটিংসের স্বাক্ষর (কাস্টম রং বদলালেও থিম রিফ্রেশ হয়)
    static var themeSignature: String {
        return [selectedThemeID, customBackgroundHex, customKeyHex, customAccentHex, customTextHex].joined(separator: "|")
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

    private static func readString(_ key: Key, fallback: String) -> String {
        let raw = (defaults.string(forKey: key.rawValue) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? fallback : raw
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

    /// কিবোর্ডের উচ্চতা (৮০%–১২০%); কিবোর্ডের ভেতরের Settings স্লাইডার এটা লেখে
    static var heightScale: Double {
        get { return min(1.2, max(0.8, readDouble(.heightScale, fallback: Default.heightScale))) }
        set { defaults.set(min(1.2, max(0.8, newValue)), forKey: Key.heightScale.rawValue) }
    }

    /// কী-এর লেখার সাইজ (৮০%–১৩০%); কিবোর্ডের ভেতরের Settings স্লাইডার এটা লেখে
    static var fontScale: Double {
        get { return min(1.3, max(0.8, readDouble(.fontScale, fallback: Default.fontScale))) }
        set { defaults.set(min(1.3, max(0.8, newValue)), forKey: Key.fontScale.rawValue) }
    }

    /// কী-এর কোণার রেডিয়াস (০ = চৌকোণা, ২০ = প্রায় গোল); কিবোর্ডের ভেতরের Settings স্লাইডার এটা লেখে
    static var keyCornerRadius: Double {
        get { return min(20, max(0, readDouble(.keyCornerRadius, fallback: Default.keyCornerRadius))) }
        set { defaults.set(min(20, max(0, newValue)), forKey: Key.keyCornerRadius.rawValue) }
    }

    static var longPressDelay: Double {
        return min(1.0, max(0.15, readDouble(.longPressDelay, fallback: Default.longPressDelay)))
    }

    static var hidePopupKeys: Bool { return readBool(.hidePopupKeys, fallback: Default.hidePopupKeys) }
    static var showNumberRow: Bool { return readBool(.showNumberRow, fallback: Default.showNumberRow) }
    static var hideEmojiButton: Bool { return readBool(.hideEmojiButton, fallback: Default.hideEmojiButton) }
    static var quickBackspace: Bool { return readBool(.quickBackspace, fallback: Default.quickBackspace) }
    static var showKeyPreview: Bool { return readBool(.showKeyPreview, fallback: Default.showKeyPreview) }

    /// অটো-ক্যাপিটালাইজেশন (কিবোর্ডের ভেতরের Settings টগল এটা লেখে)
    static var autoCapitalization: Bool {
        get { return readBool(.autoCapitalization, fallback: Default.autoCapitalization) }
        set { defaults.set(newValue, forKey: Key.autoCapitalization.rawValue) }
    }

    /// স্পেস চাপলে স্বয়ংক্রিয় বানান সংশোধন (BanglaAutoCorrect)
    static var autoCorrect: Bool {
        get { return readBool(.autoCorrect, fallback: Default.autoCorrect) }
        set { defaults.set(newValue, forKey: Key.autoCorrect.rawValue) }
    }

    // MARK: - Custom theme (hex রং, যেমন #1C1C1E)

    static var customBackgroundHex: String {
        get { return readString(.customBackground, fallback: Default.customBackground) }
        set { defaults.set(newValue, forKey: Key.customBackground.rawValue) }
    }

    static var customKeyHex: String {
        get { return readString(.customKeyColor, fallback: Default.customKeyColor) }
        set { defaults.set(newValue, forKey: Key.customKeyColor.rawValue) }
    }

    static var customAccentHex: String {
        get { return readString(.customAccent, fallback: Default.customAccent) }
        set { defaults.set(newValue, forKey: Key.customAccent.rawValue) }
    }

    /// কী-এর লেখার রং; খালি হলে অটো (কী-এর রং অনুযায়ী সাদা বা কালো)
    static var customTextHex: String {
        get { return readString(.customText, fallback: Default.customText) }
        set { defaults.set(newValue, forKey: Key.customText.rawValue) }
    }

    // MARK: - API keys

    static var geminiAPIKey: String {
        get { return (defaults.string(forKey: Key.geminiAPIKey.rawValue) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        set { defaults.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Key.geminiAPIKey.rawValue) }
    }

    static var geminiModel: String {
        return readString(.geminiModel, fallback: Default.geminiModel)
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

    /// কিবোর্ড এক্সটেনশন যতবার চালু হয়, এই সময় লিখে রাখে (নিজের লোকাল স্টোরেজে)। App Group না থাকায় Host App এটা দেখতে পায় না।
    static func touchHeartbeat() {
        defaults.set(Date().timeIntervalSince1970, forKey: Key.heartbeat.rawValue)
    }

    static var lastHeartbeat: Date? {
        let value = defaults.double(forKey: Key.heartbeat.rawValue)
        return value > 0 ? Date(timeIntervalSince1970: value) : nil
    }

    // MARK: - Reset

    /// শুধু UI/টাইপিং সেটিংস ডিফল্টে ফেরায়। API key, পিন করা টেক্সট ও শেখা শব্দ অক্ষত থাকে।
    static func resetToDefaults() {
        let keys: [Key] = [
            .selectedTheme, .haptics, .sound, .heightScale, .fontScale, .longPressDelay,
            .hidePopupKeys, .autoCapitalization, .showNumberRow, .hideEmojiButton,
            .quickBackspace, .showKeyPreview, .keyCornerRadius, .autoCorrect,
            .customBackground, .customKeyColor, .customAccent, .customText
        ]
        for key in keys {
            defaults.removeObject(forKey: key.rawValue)
        }
    }
}
