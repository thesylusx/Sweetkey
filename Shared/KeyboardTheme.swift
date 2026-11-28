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
    
    static let light = KeyboardTheme(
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
        background: UIColor(red: 0.06, green: 0.06, blue: 0.14, alpha: 1),
        keyBackground: UIColor(red: 0.12, green: 0.10, blue: 0.30, alpha: 1),
        keyText: UIColor(red: 0.00, green: 0.90, blue: 1.00, alpha: 1),
        specialKeyBackground: UIColor(red: 0.35, green: 0.00, blue: 0.55, alpha: 1),
        specialKeyText: UIColor(red: 1.00, green: 0.30, blue: 1.00, alpha: 1),
        toolbarBackground: UIColor(red: 0.10, green: 0.10, blue: 0.20, alpha: 1),
        toolbarText: UIColor(red: 0.00, green: 0.90, blue: 1.00, alpha: 1),
        accentColor: UIColor(red: 1.00, green: 0.30, blue: 1.00, alpha: 1)
    )
}