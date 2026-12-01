import Foundation
import CoreGraphics

/// App Group-ভিত্তিক সব সেটিংসের একমাত্র উৎস।
/// Host App (SwiftUI) এবং Keyboard Extension দুটোই এই ফাইল থেকে একই key ও একই ডিফল্ট মান পড়ে।
///
/// App Group আইডি এখানে হার্ডকোড করা নেই: রানটাইমে অ্যাপের ভেতরের embedded.mobileprovision পড়ে
/// যে গ্রুপগুলো আসলে অনুমতি পেয়েছে সেগুলো থেকে যেটা থেকে সত্যিই container পাওয়া যায় সেটাই বেছে নেয়।
/// কোনোটাই কাজ না করলে লোকাল (UserDefaults.standard) মোডে চলে — কিবোর্ড ডিফল্ট সেটিংস দিয়ে চালু হয়, ক্র্যাশ করে না।
enum KeyboardSettings {

    // MARK: - App Group রিজলিউশন

    /// project.yml-এর entitlements-এ যে আইডি দেওয়া আছে (প্রথম অগ্রাধিকার)
    static let defaultGroupID = "group.com.sweet.customkeyboard"

    struct StorageResolution {
        /// যে গ্রুপটি সত্যিই কাজ করছে (nil মানে কোনোটাই নয়)
        let groupID: String?
        /// যে গ্রুপগুলো যাচাই করা হয়েছে (ক্রমানুসারে)
        let candidates: [String]
        /// embedded.mobileprovision পাওয়া গেছে কি না
        let profileFound: Bool
        /// provisioning profile-এ অনুমোদিত App Group তালিকা
        let profileGroups: [String]
    }

    static let storage: StorageResolution = resolveStorage()

    /// সম্পূর্ণ কাজ করা গ্রুপ আইডি; না থাকলে ডিফল্ট নাম (কাজে লাগবে না, শুধু তথ্যের জন্য)
    static var suiteName: String {
        return storage.groupID ?? defaultGroupID
    }

    /// App Group সত্যিই কাজ করছে কি না
    static var appGroupAvailable: Bool {
        return storage.groupID != nil
    }

    /// শেয়ার্ড ফাইল ফোল্ডার (স্টিকার ইত্যাদি); App Group না থাকলে nil
    static var sharedContainerURL: URL? {
        guard let id = storage.groupID else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    }

    /// সব সেটিংস এখান থেকে পড়া/লেখা হয়। শেয়ার্ড গ্রুপ না পেলে UserDefaults.standard (ক্র্যাশ হয় না)
    static let defaults: UserDefaults = {
        if let id = storage.groupID, let shared = UserDefaults(suiteName: id) {
            return shared
        }
        return UserDefaults.standard
    }()

    /// অ্যাপ ও কিবোর্ডের ডায়াগনস্টিক আউটপুট
    static var diagnosticSummary: String {
        var lines: [String] = []
        lines.append("ব্যবহৃত গ্রুপ: \(storage.groupID ?? "কোনোটাই কাজ করছে না (লোকাল মোড)")")
        lines.append("Provisioning profile: \(storage.profileFound ? "পাওয়া গেছে" : "পাওয়া যায়নি")")
        if storage.profileGroups.isEmpty {
            lines.append("Profile-এর App Group: (কোনোটাই নেই)")
        } else {
            lines.append("Profile-এর App Group: " + storage.profileGroups.joined(separator: ", "))
        }
        lines.append("যাচাই করা গ্রুপ: " + storage.candidates.joined(separator: ", "))
        return lines.joined(separator: "\n")
    }

    private static func resolveStorage() -> StorageResolution {
        let profile = embeddedProfileInfo()

        var candidates: [String] = []
        func addCandidate(_ id: String) {
            if !id.isEmpty && !candidates.contains(id) {
                candidates.append(id)
            }
        }
        addCandidate(defaultGroupID)
        for id in profile.groups {
            addCandidate(id)
        }

        var chosen: String? = nil
        for id in candidates {
            if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) != nil {
                chosen = id
                break
            }
        }

        return StorageResolution(
            groupID: chosen,
            candidates: candidates,
            profileFound: profile.found,
            profileGroups: profile.groups
        )
    }

    /// সাইন করা IPA-তে থাকা embedded.mobileprovision থেকে App Group তালিকা পড়ে।
    /// (Host App ও Keyboard Extension দুটোর ভেতরেই নিজের bundle-এর প্রোফাইল থাকার কথা)
    private static func embeddedProfileInfo() -> (found: Bool, groups: [String]) {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else {
            return (false, [])
        }
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), options: [], in: start.upperBound..<data.endIndex) else {
            return (true, [])
        }
        let xml = data.subdata(in: start.lowerBound..<end.upperBound)
        guard let plist = (try? PropertyListSerialization.propertyList(from: xml, options: [], format: nil)) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String] else {
            return (true, [])
        }
        return (true, groups.filter { !$0.contains("*") })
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
        case geminiAPIKey = "ai.geminiAPIKey"
        case geminiModel = "ai.geminiModel"
        case giphyAPIKey = "gif.giphyAPIKey"
        case pinnedTexts = "pinnedTexts"
        case heartbeat = "diag.keyboardHeartbeat"
        case customBackground = "theme.custom.background"
        case customKeyColor = "theme.custom.key"
        case customAccent = "theme.custom.accent"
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
        static let geminiModel = "gemini-flash-latest"
        static let customBackground = "#1C1C1E"
        static let customKeyColor = "#3A3A3C"
        static let customAccent = "#0A84FF"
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
            fontScale: fontScale
        )
    }

    /// সব সেটিংসের একটি স্বাক্ষর-স্ট্রিং; বদলালে কিবোর্ড লাইভ রিলোড করে (Live Test-এর জন্য)
    static var settingsSignature: String {
        let parts: [String] = [
            selectedThemeID,
            customBackgroundHex, customKeyHex, customAccentHex,
            String(heightScale), String(fontScale), String(longPressDelay),
            String(hidePopupKeys), String(autoCapitalization), String(showNumberRow),
            String(hideEmojiButton), String(quickBackspace), String(showKeyPreview),
            String(hapticsEnabled), String(soundEnabled)
        ]
        return parts.joined(separator: "|")
    }

    /// থিম-সংক্রান্ত সেটিংসের স্বাক্ষর (কাস্টম রং বদলালেও থিম রিফ্রেশ হয়)
    static var themeSignature: String {
        return [selectedThemeID, customBackgroundHex, customKeyHex, customAccentHex].joined(separator: "|")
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

    static var longPressDelay: Double {
        return min(1.0, max(0.15, readDouble(.longPressDelay, fallback: Default.longPressDelay)))
    }

    static var hidePopupKeys: Bool { return readBool(.hidePopupKeys, fallback: Default.hidePopupKeys) }
    static var autoCapitalization: Bool { return readBool(.autoCapitalization, fallback: Default.autoCapitalization) }
    static var showNumberRow: Bool { return readBool(.showNumberRow, fallback: Default.showNumberRow) }
    static var hideEmojiButton: Bool { return readBool(.hideEmojiButton, fallback: Default.hideEmojiButton) }
    static var quickBackspace: Bool { return readBool(.quickBackspace, fallback: Default.quickBackspace) }
    static var showKeyPreview: Bool { return readBool(.showKeyPreview, fallback: Default.showKeyPreview) }

    // MARK: - Custom theme (hex রঙ, যেমন #1C1C1E)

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

    /// কিবোর্ড এক্সটেনশন যতবার চালু হয়, এই সময় লিখে রাখে; Host App দেখে বুঝতে পারে App Group সত্যিই শেয়ার হচ্ছে কি না।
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
            .quickBackspace, .showKeyPreview,
            .customBackground, .customKeyColor, .customAccent
        ]
        for key in keys {
            defaults.removeObject(forKey: key.rawValue)
        }
    }
}
