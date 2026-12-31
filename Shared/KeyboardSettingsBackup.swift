import Foundation

// MARK: - সেটিংস ব্যাকআপ / রিস্টোর (ক্লিপবোর্ডের টেক্সট দিয়ে)

/// নতুন unsigned IPA ইনস্টল করলে অ্যাপ-কিবোর্ডের স্টোরেজ আলাদা হয়ে সেটিংস হারায় (App Group নেই)।
/// ⚙️ প্যানেলের Backup বাটন সব সেটিংস + শেখা শব্দ একটি টেক্সট হিসেবে ক্লিপবোর্ডে রাখে,
/// Restore সেটি ফিরিয়ে আনে। নেটওয়ার্ক লাগে না, Full Access লাগে না।
/// **API key ইচ্ছাকৃতভাবে বাদ** — ক্লিপবোর্ডে গোপন কী রাখা হয় না (`applySyncFromPasteboard`-এর মতোই নীতি)।
extension KeyboardSettings {

    /// ব্যাকআপে যাওয়া সাধারণ সেটিংস (Key enum-এর ভেতরের)
    private static let backupSettingKeys: [Key] = [
        .selectedTheme, .haptics, .sound, .heightScale, .fontScale, .longPressDelay,
        .hidePopupKeys, .autoCapitalization, .showNumberRow, .hideEmojiButton,
        .quickBackspace, .showKeyPreview, .keyCornerRadius, .autoCorrect,
        .customBackground, .customKeyColor, .customAccent, .customText, .pinnedTexts
    ]

    /// Key enum-এর বাইরের দুটি JSON data (শেখা শব্দ ও শেখা Banglish ম্যাপিং) — base64 করে রাখা হয়।
    /// নাম literal-ই (LearnedWordsManager এক্সটেনশন টার্গেটে, LearnedWordsStore-এর key-ও এটাই)
    private static let backupExtraKeys: [String] = [
        "sweetkey.learnedWords",
        "sweetkey.learnedBanglish"
    ]

    private static let backupPrefix = "SWEETKEY-BACKUP:v1:"

    /// সব সেটিংস + শেখা শব্দ এক লাইনের টেক্সট হিসেবে; ব্যর্থ হলে nil
    static func exportBackup() -> String? {
        var values: [String: Any] = [:]
        for key in backupSettingKeys {
            guard let value = defaults.object(forKey: key.rawValue) else { continue }
            if let number = value as? NSNumber {
                values[key.rawValue] = number
            } else if let text = value as? String {
                values[key.rawValue] = text
            } else if let list = value as? [String] {
                values[key.rawValue] = list
            }
        }

        var extras: [String: String] = [:]
        for key in backupExtraKeys {
            if let data = defaults.data(forKey: key) {
                extras[key] = data.base64EncodedString()
            }
        }

        let payload: [String: Any] = ["values": values, "extras": extras]
        guard let data = try? JSONSerialization.data(withJSONObject: payload) else { return nil }
        return backupPrefix + data.base64EncodedString()
    }

    /// ব্যাকআপ টেক্সট থেকে সেটিংস ফেরায়; বৈধ ব্যাকআপ না মিললে কিছু না বদলে false
    @discardableResult
    static func importBackup(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let range = trimmed.range(of: backupPrefix) else { return false }
        guard let data = Data(base64Encoded: String(trimmed[range.upperBound...])) else { return false }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let values = object["values"] as? [String: Any] else { return false }

        let allowed = Set(backupSettingKeys.map { $0.rawValue })
        for (key, value) in values where allowed.contains(key) {
            if let number = value as? NSNumber {
                defaults.set(number, forKey: key)
            } else if let text = value as? String {
                defaults.set(text, forKey: key)
            } else if let list = value as? [String] {
                defaults.set(list, forKey: key)
            }
        }

        if let extras = object["extras"] as? [String: String] {
            for (key, encoded) in extras where backupExtraKeys.contains(key) {
                if let data = Data(base64Encoded: encoded) {
                    defaults.set(data, forKey: key)
                }
            }
        }
        return true
    }
}
