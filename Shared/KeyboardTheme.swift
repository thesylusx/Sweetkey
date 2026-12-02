import UIKit

struct KeyboardTheme {
    let id: String
    let displayName: String
    let background: UIColor
    let keyBackground: UIColor
    let keyText: UIColor
    let specialKeyBackground: UIColor
    let specialKeyText: UIColor
    let toolbarBackground: UIColor
    let toolbarText: UIColor
    let accentColor: UIColor

    // MARK: - সব প্রিসেট থিমের তালিকা (Custom থিম আলাদা, নিচে দেখুন)

    static let all: [KeyboardTheme] = [
        defaultDark, light, neon, amoled, pinkBlossom, materialBlue, forestGreen, sunset
    ]

    /// id "custom" হলে ইউজারের বাছাই করা রং (UserDefaults থেকে) দিয়ে থিম বানায়
    static func theme(forID id: String) -> KeyboardTheme {
        if id == "custom" { return custom() }
        return all.first(where: { $0.id == id }) ?? defaultDark
    }

    // MARK: - Custom থিম

    /// তিনটি রং ইউজার বাছে: Background, Key, Text (কিবোর্ডের ভেতরের ⚙️ প্যানেল থেকে)।
    /// Text খালি (অটো) হলে কী-এর রংয়ের উজ্জ্বলতা দেখে সাদা/কালো বাছা হয়।
    static func custom() -> KeyboardTheme {
        let background = UIColor(hex: KeyboardSettings.customBackgroundHex) ?? UIColor.black
        let key = UIColor(hex: KeyboardSettings.customKeyHex) ?? UIColor.darkGray
        let accent = UIColor(hex: KeyboardSettings.customAccentHex) ?? UIColor.systemBlue

        let keyIsDark = key.luminance < 0.5
        let autoText: UIColor = keyIsDark ? UIColor.white : UIColor.black
        let text: UIColor = UIColor(hex: KeyboardSettings.customTextHex) ?? autoText
        let special = key.shifted(by: keyIsDark ? 0.12 : -0.12)
        let toolbar = background.shifted(by: background.luminance < 0.5 ? 0.05 : -0.05)

        return KeyboardTheme(
            id: "custom",
            displayName: "Custom",
            background: background,
            keyBackground: key,
            keyText: text,
            specialKeyBackground: special,
            specialKeyText: text,
            toolbarBackground: toolbar,
            toolbarText: text.withAlphaComponent(0.7),
            accentColor: accent
        )
    }

    // MARK: - প্রিসেট থিম

    static let defaultDark = KeyboardTheme(
        id: "dark",
        displayName: "Dark",
        background: UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1),
        keyBackground: UIColor(red: 0.23, green: 0.23, blue: 0.24, alpha: 1),
        keyText: .white,
        specialKeyBackground: UIColor(red: 0.34, green: 0.34, blue: 0.36, alpha: 1),
        specialKeyText: .white,
        toolbarBackground: UIColor(red: 0.15, green: 0.15, blue: 0.17, alpha: 1),
        toolbarText: .lightGray,
        accentColor: .systemBlue
    )

    static let light = KeyboardTheme(
        id: "light",
        displayName: "Light",
        background: UIColor(red: 0.95, green: 0.95, blue: 0.97, alpha: 1),
        keyBackground: .white,
        keyText: .black,
        specialKeyBackground: UIColor(red: 0.82, green: 0.82, blue: 0.84, alpha: 1),
        specialKeyText: .black,
        toolbarBackground: UIColor(red: 0.90, green: 0.90, blue: 0.92, alpha: 1),
        toolbarText: .darkGray,
        accentColor: .systemBlue
    )

    static let neon = KeyboardTheme(
        id: "neon",
        displayName: "Neon Glow",
        background: UIColor(red: 0.06, green: 0.06, blue: 0.14, alpha: 1),
        keyBackground: UIColor(red: 0.12, green: 0.10, blue: 0.30, alpha: 1),
        keyText: UIColor(red: 0.00, green: 0.90, blue: 1.00, alpha: 1),
        specialKeyBackground: UIColor(red: 0.35, green: 0.00, blue: 0.55, alpha: 1),
        specialKeyText: UIColor(red: 1.00, green: 0.30, blue: 1.00, alpha: 1),
        toolbarBackground: UIColor(red: 0.10, green: 0.10, blue: 0.20, alpha: 1),
        toolbarText: UIColor(red: 0.00, green: 0.90, blue: 1.00, alpha: 1),
        accentColor: UIColor(red: 1.00, green: 0.30, blue: 1.00, alpha: 1)
    )

    static let amoled = KeyboardTheme(
        id: "amoled",
        displayName: "AMOLED Black",
        background: .black,
        keyBackground: UIColor(red: 0.10, green: 0.10, blue: 0.10, alpha: 1),
        keyText: .white,
        specialKeyBackground: UIColor(red: 0.18, green: 0.18, blue: 0.18, alpha: 1),
        specialKeyText: .white,
        toolbarBackground: UIColor(red: 0.04, green: 0.04, blue: 0.04, alpha: 1),
        toolbarText: UIColor(white: 0.7, alpha: 1),
        accentColor: .systemTeal
    )

    static let pinkBlossom = KeyboardTheme(
        id: "pink",
        displayName: "Pink Blossom",
        background: UIColor(red: 1.00, green: 0.94, blue: 0.96, alpha: 1),
        keyBackground: .white,
        keyText: UIColor(red: 0.55, green: 0.04, blue: 0.31, alpha: 1),
        specialKeyBackground: UIColor(red: 1.00, green: 0.75, blue: 0.80, alpha: 1),
        specialKeyText: UIColor(red: 0.55, green: 0.04, blue: 0.31, alpha: 1),
        toolbarBackground: UIColor(red: 1.00, green: 0.89, blue: 0.92, alpha: 1),
        toolbarText: UIColor(red: 0.55, green: 0.04, blue: 0.31, alpha: 1),
        accentColor: UIColor(red: 0.91, green: 0.30, blue: 0.55, alpha: 1)
    )

    static let materialBlue = KeyboardTheme(
        id: "blue",
        displayName: "Material Blue",
        background: UIColor(red: 0.89, green: 0.95, blue: 0.99, alpha: 1),
        keyBackground: .white,
        keyText: UIColor(red: 0.05, green: 0.28, blue: 0.63, alpha: 1),
        specialKeyBackground: UIColor(red: 0.73, green: 0.87, blue: 0.98, alpha: 1),
        specialKeyText: UIColor(red: 0.05, green: 0.28, blue: 0.63, alpha: 1),
        toolbarBackground: UIColor(red: 0.56, green: 0.79, blue: 0.98, alpha: 1),
        toolbarText: .white,
        accentColor: UIColor(red: 0.13, green: 0.59, blue: 0.95, alpha: 1)
    )

    static let forestGreen = KeyboardTheme(
        id: "forest",
        displayName: "Forest Green",
        background: UIColor(red: 0.10, green: 0.18, blue: 0.10, alpha: 1),
        keyBackground: UIColor(red: 0.18, green: 0.29, blue: 0.18, alpha: 1),
        keyText: UIColor(red: 0.91, green: 0.96, blue: 0.91, alpha: 1),
        specialKeyBackground: UIColor(red: 0.29, green: 0.42, blue: 0.29, alpha: 1),
        specialKeyText: UIColor(red: 0.91, green: 0.96, blue: 0.91, alpha: 1),
        toolbarBackground: UIColor(red: 0.08, green: 0.14, blue: 0.08, alpha: 1),
        toolbarText: UIColor(red: 0.65, green: 0.85, blue: 0.65, alpha: 1),
        accentColor: UIColor(red: 0.42, green: 0.75, blue: 0.42, alpha: 1)
    )

    static let sunset = KeyboardTheme(
        id: "sunset",
        displayName: "Sunset",
        background: UIColor(red: 0.16, green: 0.03, blue: 0.24, alpha: 1),
        keyBackground: UIColor(red: 0.39, green: 0.25, blue: 0.55, alpha: 1),
        keyText: .white,
        specialKeyBackground: UIColor(red: 1.00, green: 0.42, blue: 0.21, alpha: 1),
        specialKeyText: .white,
        toolbarBackground: UIColor(red: 0.10, green: 0.02, blue: 0.15, alpha: 1),
        toolbarText: UIColor(red: 1.00, green: 0.78, blue: 0.50, alpha: 1),
        accentColor: UIColor(red: 1.00, green: 0.42, blue: 0.21, alpha: 1)
    )
}

// MARK: - রঙের সহায়ক (hex, উজ্জ্বলতা)

extension UIColor {

    /// "#RRGGBB" বা "RRGGBB" থেকে রঙ বানায়
    convenience init?(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let number = UInt64(value, radix: 16) else { return nil }
        let red = CGFloat((number >> 16) & 0xFF) / 255.0
        let green = CGFloat((number >> 8) & 0xFF) / 255.0
        let blue = CGFloat(number & 0xFF) / 255.0
        self.init(red: red, green: green, blue: blue, alpha: 1.0)
    }

    /// "#RRGGBB" (বড় হাতের)
    var hexString: String {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let r = Int((min(1, max(0, red)) * 255).rounded())
        let g = Int((min(1, max(0, green)) * 255).rounded())
        let b = Int((min(1, max(0, blue)) * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    /// ০ (কালো) থেকে ১ (সাদা) পর্যন্ত আনুমানিক উজ্জ্বলতা
    var luminance: CGFloat {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return 0.299 * red + 0.587 * green + 0.114 * blue
    }

    /// প্রতিটি চ্যানেলে amount যোগ/বিয়োগ করে (০...১ এর মধ্যে আটকে)
    func shifted(by amount: CGFloat) -> UIColor {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let r = min(1, max(0, red + amount))
        let g = min(1, max(0, green + amount))
        let b = min(1, max(0, blue + amount))
        return UIColor(red: r, green: g, blue: b, alpha: alpha)
    }
}
