import UIKit

struct KeyboardTheme {
    let background: UIColor
    let keyBackground: UIColor
    let keyText: UIColor
    let specialKeyBackground: UIColor
    let specialKeyText: UIColor
    let toolbarBackground: UIColor
    let toolbarText: UIColor
    let accentColor: UIColor

    static let defaultDark = KeyboardTheme(
        background: UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1),
        keyBackground: UIColor(red: 0.23, green: 0.23, blue: 0.24, alpha: 1),
        keyText: .white,
        specialKeyBackground: UIColor(red: 0.34, green: 0.34, blue: 0.36, alpha: 1),
        specialKeyText: .white,
        toolbarBackground: UIColor(red: 0.15, green: 0.15, blue: 0.17, alpha: 1),
        toolbarText: .lightGray,
        accentColor: .systemBlue
    )
    
    static let amoled = KeyboardTheme(
        background: .black,
        keyBackground: UIColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1),
        keyText: .white,
        specialKeyBackground: UIColor(red: 0.2, green: 0.2, blue: 0.2, alpha: 1),
        specialKeyText: .white,
        toolbarBackground: .black,
        toolbarText: .lightGray,
        accentColor: .systemTeal
    )
    // আপনি চাইলে এখানে আরও থিম যোগ করতে পারেন
}