import UIKit

// MARK: - কী-স্টাইল সেটিং (কোণ, বর্ডার, গ্লো, গ্লাস/স্বচ্ছতা)
//
// ইউজার ⚙️ প্যানেল থেকে যে মান বদলায় সেটা "ওভাররাইড" হিসেবে UserDefaults.standard-এ সেভ হয়।
// ওভাররাইড না থাকলে থিমের নিজস্ব ডিফল্ট (`KeyboardTheme.style`) চলে, তাই Neon Cyan/Midnight Blue প্রথম থেকেই সুন্দর দেখায়।
// মান বদলালে `keyStyleDidChangeNotification` যায়; প্রতিটি `KeyButton` শুনে নিজেকে সাথে সাথে রিফ্রেশ করে (rebuild লাগে না)।

extension KeyboardSettings {

    static let keyStyleDidChangeNotification = Notification.Name("sweetkey.keyStyleDidChange")

    enum KeyStyleValue: String, CaseIterable {
        /// আগে থেকেই থাকা সেটিং-এর key (`Key.keyCornerRadius`), তাই পুরোনো সেভ করা মান বজায় থাকে
        case cornerRadius = "kb.keyCornerRadius"
        case borderWidth = "kb.keyBorderWidth"
        case glow = "kb.keyGlow"
        case opacity = "kb.keyOpacity"

        var range: ClosedRange<Double> {
            switch self {
            case .cornerRadius: return 0...20
            case .borderWidth: return 0...3
            case .glow: return 0...1
            case .opacity: return 0.3...1
            }
        }
    }

    /// ইউজারের সেট করা মান; সেট না থাকলে nil (তখন থিমের ডিফল্ট)
    static func keyStyleOverride(_ value: KeyStyleValue) -> Double? {
        guard let stored = defaults.object(forKey: value.rawValue) as? Double else { return nil }
        return min(value.range.upperBound, max(value.range.lowerBound, stored))
    }

    static func setKeyStyle(_ value: KeyStyleValue, to newValue: Double) {
        let clamped = min(value.range.upperBound, max(value.range.lowerBound, newValue))
        defaults.set(clamped, forKey: value.rawValue)
        NotificationCenter.default.post(name: keyStyleDidChangeNotification, object: nil)
    }

    /// সব ওভাররাইড মুছে থিমের ডিফল্টে ফেরায়
    static func resetKeyStyle() {
        for value in KeyStyleValue.allCases {
            defaults.removeObject(forKey: value.rawValue)
        }
        NotificationCenter.default.post(name: keyStyleDidChangeNotification, object: nil)
    }
}

// MARK: - চূড়ান্ত (resolved) কী-স্টাইল

/// থিমের ডিফল্ট + ইউজারের ওভাররাইড মিলিয়ে `KeyButton`-এর জন্য তৈরি মান
struct ResolvedKeyStyle {
    let cornerRadius: CGFloat
    let borderWidth: CGFloat
    let borderColor: UIColor
    let glow: CGFloat
    let opacity: CGFloat
}

extension KeyboardTheme {

    /// সেভ করা কোণ-মান না থাকলে আগের ডিফল্ট ১২pt (চেহারা অপরিবর্তিত থাকে)
    private static let fallbackCornerRadius: Double = 12

    func resolvedKeyStyle() -> ResolvedKeyStyle {
        let base = style
        let borderOverride = KeyboardSettings.keyStyleOverride(.borderWidth)

        // থিমের নিজস্ব বর্ডার-রং থাকলে সেটা; নইলে ইউজার বর্ডার চালু করলে accent রং, না করলে আগের হালকা সাদা রেখা
        let borderColor: UIColor
        if let themed = base.borderColor {
            borderColor = themed
        } else if borderOverride != nil {
            borderColor = accentColor.withAlphaComponent(0.85)
        } else {
            borderColor = UIColor.white.withAlphaComponent(0.10)
        }

        return ResolvedKeyStyle(
            cornerRadius: CGFloat(KeyboardSettings.keyStyleOverride(.cornerRadius) ?? KeyboardTheme.fallbackCornerRadius),
            borderWidth: CGFloat(borderOverride ?? Double(base.borderWidth)),
            borderColor: borderColor,
            glow: CGFloat(KeyboardSettings.keyStyleOverride(.glow) ?? Double(base.glow)),
            opacity: CGFloat(KeyboardSettings.keyStyleOverride(.opacity) ?? Double(base.opacity))
        )
    }
}
