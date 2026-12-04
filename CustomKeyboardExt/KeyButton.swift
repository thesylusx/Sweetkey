import UIKit

/// একটি কী। পুরো slot-টাই টচ এরিয়া (কী-এর মাঝে কোনো ফাঁকা জায়গা নেই), শুধু দৃশ্যমান rounded "face" টা inset করা।
/// প্রিমিয়াম লুক (৪ ডিসেম্বর ২০২৬): গোল squircle কোণ (ডিফল্ট ১২pt), হালকা উপর-নিচ গ্র্যাডিয়েন্ট, ০.৫pt হালকা বর্ডার,
/// নরম ছায়া, চাপলে সামান্য ছোট হওয়ার অ্যানিমেশন।
final class KeyButton: UIControl {

    enum Kind {
        case letter    // a-z (Avro-তে বাংলা বাফারে যায়)
        case symbol    // সংখ্যা/পাংক্চুয়েশন/চিহ্ন (সরাসরি বসে)
        case function  // shift, delete, 123, lang, emoji
        case space
        case action    // return
    }

    /// সেভ করা মান না থাকলে এটাই কী-র কোণার গোলাকার (pt)
    static let defaultCornerRadius: CGFloat = 12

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
        didSet {
            updateAppearance()
            animatePress()
        }
    }

    private let titleLabel = UILabel()
    private let hintLabel = UILabel()
    private let iconView = UIImageView()
    private let gradientLayer = CAGradientLayer()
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

        // কোণ: সেভ করা মান থাকলে সেটা (০–২০), নইলে ডিফল্ট ১২; squircle (continuous) কার্ভ
        let stored = KeyboardSettings.defaults.object(forKey: KeyboardSettings.Key.keyCornerRadius.rawValue) as? Double
        let radius = stored.map { CGFloat(min(20, max(0, $0))) } ?? KeyButton.defaultCornerRadius
        face.layer.cornerRadius = radius
        face.layer.cornerCurve = .continuous

        // নরম ছায়া ও হালকা বর্ডার
        face.layer.shadowColor = UIColor.black.cgColor
        face.layer.shadowOpacity = 0.30
        face.layer.shadowRadius = 1.5
        face.layer.shadowOffset = CGSize(width: 0, height: 1.5)
        face.layer.borderWidth = 0.5
        face.layer.borderColor = UIColor.white.withAlphaComponent(0.10).cgColor

        // উপর-নিচ হালকা গ্র্যাডিয়েন্ট (কী-র রংয়ের একটু হালকা → একটু গাঢ়)
        gradientLayer.cornerRadius = radius
        gradientLayer.cornerCurve = .continuous
        gradientLayer.startPoint = CGPoint(x: 0.5, y: 0)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 1)
        face.layer.insertSublayer(gradientLayer, at: 0)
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
        // transform (চাপার অ্যানিমেশন) থাকলেও ঠিক থাকে বলে frame নয়, bounds+center
        let inner = bounds.insetBy(dx: 3, dy: 5)
        face.bounds = CGRect(origin: .zero, size: inner.size)
        face.center = CGPoint(x: bounds.midX, y: bounds.midY)
        gradientLayer.frame = face.bounds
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

    /// রংয়ের উজ্জ্বলতা সামান্য বাড়ায়/কমায় (গ্র্যাডিয়েন্টের জন্য)
    private func shade(_ color: UIColor, by delta: CGFloat) -> UIColor {
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        if color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha) {
            return UIColor(hue: hue, saturation: saturation, brightness: min(1, max(0, brightness + delta)), alpha: alpha)
        }
        var white: CGFloat = 0
        if color.getWhite(&white, alpha: &alpha) {
            return UIColor(white: min(1, max(0, white + delta)), alpha: alpha)
        }
        return color
    }

    private func animatePress() {
        UIView.animate(withDuration: 0.06, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
            self.face.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.95, y: 0.95) : .identity
        }
    }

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
        gradientLayer.colors = [shade(background, by: 0.05).cgColor, shade(background, by: -0.04).cgColor]
        titleLabel.textColor = foreground
        iconView.tintColor = foreground
        hintLabel.textColor = foreground.withAlphaComponent(0.55)
    }
}
