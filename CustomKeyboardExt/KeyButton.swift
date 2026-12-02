import UIKit

/// একটি কী। পুরো slot-টাই টচ এরিয়া (কী-এর মাঝে কোনো ফাঁকা জায়গা নেই), শুধু দৃশ্যমান rounded "face" টা inset করা।
final class KeyButton: UIControl {

    enum Kind {
        case letter    // a-z (Avro-তে বাংলা বাফারে যায়)
        case symbol    // সংখ্যা/পাংক্চুয়েশন/চিহ্ন (সরাসরি বসে)
        case function  // shift, delete, 123, lang, emoji
        case space
        case action    // return
    }

    let keyID: String
    let kind: Kind
    let face = UIView()

    var callout: KeyCalloutView?
    var alternate: String?
    var longPressTimer: Timer?
    var longPressFired = false

    private(set) var displayText: String?

    var isOn = false { didSet { updateAppearance() } }
    var emphasized = false { didSet { updateAppearance() } }

    override var isHighlighted: Bool {
        didSet { updateAppearance() }
    }

    private let titleLabel = UILabel()
    private let hintLabel = UILabel()
    private let iconView = UIImageView()
    private var theme: KeyboardTheme = ThemeManager.shared.currentTheme

    init(id: String, kind: Kind) {
        self.keyID = id
        self.kind = kind
        super.init(frame: .zero)
        configureViews()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Setup

    private func configureViews() {
        isAccessibilityElement = true
        accessibilityTraits = .keyboardKey

        face.isUserInteractionEnabled = false
        // Settings-এর "Key Corner Radius" স্লাইডার (KeyboardSettings.keyCornerRadius); rebuildKeys()-এ নতুন কী-তে বসে
        face.layer.cornerRadius = CGFloat(KeyboardSettings.keyCornerRadius)
        face.layer.shadowColor = UIColor.black.cgColor
        face.layer.shadowOpacity = 0.28
        face.layer.shadowRadius = 0
        face.layer.shadowOffset = CGSize(width: 0, height: 1)
        addSubview(face)

        titleLabel.textAlignment = .center
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.6
        titleLabel.isUserInteractionEnabled = false
        face.addSubview(titleLabel)

        iconView.contentMode = .center
        iconView.isUserInteractionEnabled = false
        iconView.isHidden = true
        face.addSubview(iconView)

        hintLabel.font = .systemFont(ofSize: 10, weight: .regular)
        hintLabel.textAlignment = .right
        hintLabel.isUserInteractionEnabled = false
        hintLabel.isHidden = true
        face.addSubview(hintLabel)

        updateAppearance()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        face.frame = bounds.insetBy(dx: 3, dy: 5)
        face.layer.shadowPath = UIBezierPath(roundedRect: face.bounds, cornerRadius: face.layer.cornerRadius).cgPath
        titleLabel.frame = face.bounds
        iconView.frame = face.bounds
        hintLabel.frame = CGRect(x: face.bounds.width - 18, y: 2, width: 15, height: 12)
    }

    // MARK: - Content

    func setKeyTitle(_ text: String?) {
        displayText = text
        titleLabel.text = text
        titleLabel.font = font(for: text)
        titleLabel.isHidden = (text == nil)
        iconView.image = nil
        iconView.isHidden = true
        accessibilityLabel = text
    }

    func setSymbol(_ name: String) {
        let config = UIImage.SymbolConfiguration(pointSize: scaled(17), weight: .regular)
        iconView.image = UIImage(systemName: name, withConfiguration: config)
        iconView.isHidden = false
        titleLabel.isHidden = true
        displayText = nil
        accessibilityLabel = name
    }

    func setHint(_ text: String?) {
        hintLabel.text = text
        hintLabel.isHidden = (text == nil)
    }

    /// স্পেসবার ট্র্যাকপ্যাড মোডে অক্ষরগুলো ফিকে হয়ে যায়
    func setLabelsDimmed(_ dimmed: Bool) {
        let alpha: CGFloat = dimmed ? 0.12 : 1.0
        titleLabel.alpha = alpha
        iconView.alpha = alpha
        hintLabel.alpha = alpha
    }

    func applyTheme(_ newTheme: KeyboardTheme) {
        theme = newTheme
        updateAppearance()
    }

    /// Settings-এর "Font Size" স্লাইডার (KeyboardSettings.fontScale) অনুযায়ী মাপ বদলায়।
    /// কিবোর্ড rebuildKeys() করলে কীগুলো নতুন করে বানানো হয়, তখনই নতুন মাপ বসে।
    private func scaled(_ size: CGFloat) -> CGFloat {
        return size * CGFloat(KeyboardSettings.fontScale)
    }

    private func font(for text: String?) -> UIFont {
        switch kind {
        case .letter:
            return .systemFont(ofSize: scaled(23), weight: .regular)
        case .symbol:
            let length = text?.count ?? 1
            return .systemFont(ofSize: scaled(length > 1 ? 16 : 22), weight: .regular)
        case .function, .action:
            return .systemFont(ofSize: scaled(15), weight: .regular)
        case .space:
            return .systemFont(ofSize: scaled(14), weight: .regular)
        }
    }

    // MARK: - Appearance

    private func updateAppearance() {
        var background: UIColor
        var foreground: UIColor

        switch kind {
        case .letter, .symbol, .space:
            background = theme.keyBackground
            foreground = theme.keyText
        case .function:
            background = theme.specialKeyBackground
            foreground = theme.specialKeyText
        case .action:
            background = emphasized ? theme.accentColor : theme.specialKeyBackground
            foreground = emphasized ? UIColor.white : theme.specialKeyText
        }

        if isOn {
            background = theme.keyText
            foreground = theme.keyBackground
        }

        if isHighlighted && !isOn {
            switch kind {
            case .letter, .symbol, .space:
                background = theme.specialKeyBackground
            case .function:
                background = theme.keyBackground
            case .action:
                background = emphasized ? theme.accentColor.withAlphaComponent(0.8) : theme.keyBackground
            }
        }

        face.backgroundColor = background
        titleLabel.textColor = foreground
        iconView.tintColor = foreground
        hintLabel.textColor = foreground.withAlphaComponent(0.55)
    }
}
