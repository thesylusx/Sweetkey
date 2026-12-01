import UIKit

protocol SettingsPanelDelegate: AnyObject {
    func settingsPanelDidSelectTheme(_ id: String)
    func settingsPanelDidToggleHaptics(_ enabled: Bool)
    /// Keyboard Height / Font Size স্লাইডার ছাড়ার পর (মান আগেই KeyboardSettings-এ সেভ হয়ে গেছে)
    func settingsPanelDidChangeLayout()
    /// ছোট বার্তা (টোস্টে দেখানোর জন্য), যেমন GIPHY key সেভ হয়েছে
    func settingsPanelDidReport(_ message: String)
    func settingsPanelDidRequestClose()
}

/// কিবোর্ডের ভেতরের সেটিংস প্যানেল (App Group না থাকায় অ্যাপ নয়, কিবোর্ডেই সেটিংস বদলায়)।
/// সব মান সেভ হয় KeyboardSettings-এর মাধ্যমে (App Group না থাকলে UserDefaults.standard-এ)।
final class SettingsPanel: UIView, UITextFieldDelegate {

    weak var delegate: SettingsPanelDelegate?

    // হেডার (স্ক্রলের বাইরে, সবসময় দেখা যায়)
    private let titleLabel = UILabel()
    private let closeButton = UIButton(type: .system)

    // স্ক্রলযোগ্য অংশ
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let themeLabel = UILabel()
    private let themeControl = UISegmentedControl(items: ["Dark", "Light", "Neon"])
    private let hapticsLabel = UILabel()
    private let hapticsSwitch = UISwitch()
    private let themeIDs = ["dark", "light", "neon"]

    private let heightLabel = UILabel()
    private let heightValueLabel = UILabel()
    private let heightSlider = UISlider()

    private let fontLabel = UILabel()
    private let fontValueLabel = UILabel()
    private let fontSlider = UISlider()

    private let giphyLabel = UILabel()
    private let giphyField = UITextField()
    private let pasteButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Setup

    private func setup() {
        titleLabel.text = "⚙️ সেটিংস"
        titleLabel.font = .systemFont(ofSize: 17, weight: .bold)
        titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        closeButton.setTitle("ABC", for: .normal)
        closeButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeButton.setContentHuggingPriority(.required, for: .horizontal)

        let header = UIStackView(arrangedSubviews: [titleLabel, closeButton])
        header.axis = .horizontal
        header.alignment = .center
        header.distribution = .fill
        header.translatesAutoresizingMaskIntoConstraints = false
        addSubview(header)

        // থিম
        themeLabel.text = "থিম"
        themeLabel.font = .systemFont(ofSize: 14, weight: .medium)
        themeControl.addTarget(self, action: #selector(themeChanged), for: .valueChanged)

        // হ্যাপটিক
        hapticsLabel.text = "হ্যাপটিক (কী চাপলে কম্পন)"
        hapticsLabel.font = .systemFont(ofSize: 15, weight: .medium)
        hapticsLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        hapticsSwitch.addTarget(self, action: #selector(hapticsChanged), for: .valueChanged)

        let hapticsRow = UIStackView(arrangedSubviews: [hapticsLabel, hapticsSwitch])
        hapticsRow.axis = .horizontal
        hapticsRow.alignment = .center
        hapticsRow.distribution = .fill
        hapticsRow.spacing = 8

        // Keyboard Height
        heightLabel.text = "Keyboard Height"
        heightLabel.font = .systemFont(ofSize: 14, weight: .medium)
        heightValueLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
        heightSlider.minimumValue = 0.8
        heightSlider.maximumValue = 1.2
        heightSlider.addTarget(self, action: #selector(sliderMoved), for: .valueChanged)
        heightSlider.addTarget(self, action: #selector(sliderCommitted), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        // Font Size
        fontLabel.text = "Font Size"
        fontLabel.font = .systemFont(ofSize: 14, weight: .medium)
        fontValueLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
        fontSlider.minimumValue = 0.8
        fontSlider.maximumValue = 1.3
        fontSlider.addTarget(self, action: #selector(sliderMoved), for: .valueChanged)
        fontSlider.addTarget(self, action: #selector(sliderCommitted), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        // GIPHY API Key
        giphyLabel.text = "GIPHY API Key"
        giphyLabel.font = .systemFont(ofSize: 14, weight: .medium)

        giphyField.placeholder = "GIPHY API Key"
        giphyField.font = .systemFont(ofSize: 14)
        giphyField.borderStyle = .none
        giphyField.layer.cornerRadius = 8
        giphyField.layer.masksToBounds = true
        giphyField.autocorrectionType = .no
        giphyField.autocapitalizationType = .none
        giphyField.spellCheckingType = .no
        giphyField.returnKeyType = .done
        giphyField.clearButtonMode = .whileEditing
        giphyField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        giphyField.leftViewMode = .always
        giphyField.delegate = self
        giphyField.addTarget(self, action: #selector(giphyEditingChanged), for: .editingChanged)

        pasteButton.setTitle("Paste", for: .normal)
        pasteButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        pasteButton.setContentHuggingPriority(.required, for: .horizontal)
        pasteButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        pasteButton.addTarget(self, action: #selector(pasteTapped), for: .touchUpInside)

        let giphyRow = UIStackView(arrangedSubviews: [giphyField, pasteButton])
        giphyRow.axis = .horizontal
        giphyRow.alignment = .center
        giphyRow.distribution = .fill
        giphyRow.spacing = 10

        // স্ট্যাক জোড়া
        contentStack.axis = .vertical
        contentStack.spacing = 14
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.addArrangedSubview(themeLabel)
        contentStack.addArrangedSubview(themeControl)
        contentStack.addArrangedSubview(hapticsRow)
        contentStack.addArrangedSubview(makeSliderBlock(title: heightLabel, value: heightValueLabel, slider: heightSlider))
        contentStack.addArrangedSubview(makeSliderBlock(title: fontLabel, value: fontValueLabel, slider: fontSlider))
        contentStack.addArrangedSubview(giphyLabel)
        contentStack.addArrangedSubview(giphyRow)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.keyboardDismissMode = .onDrag
        scrollView.showsVerticalScrollIndicator = true
        addSubview(scrollView)
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            header.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            header.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),

            scrollView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 4),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -8),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 12),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -12),
            contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -24),

            themeControl.heightAnchor.constraint(equalToConstant: 36),
            giphyField.heightAnchor.constraint(equalToConstant: 40)
        ])
    }

    private func makeSliderBlock(title: UILabel, value: UILabel, slider: UISlider) -> UIStackView {
        title.setContentHuggingPriority(.defaultLow, for: .horizontal)
        value.setContentHuggingPriority(.required, for: .horizontal)
        let top = UIStackView(arrangedSubviews: [title, value])
        top.axis = .horizontal
        top.alignment = .center
        top.distribution = .fill
        let block = UIStackView(arrangedSubviews: [top, slider])
        block.axis = .vertical
        block.spacing = 4
        return block
    }

    // MARK: - Theme

    func applyTheme(_ theme: KeyboardTheme) {
        backgroundColor = theme.background
        titleLabel.textColor = theme.keyText
        themeLabel.textColor = theme.toolbarText
        hapticsLabel.textColor = theme.keyText
        closeButton.setTitleColor(theme.accentColor, for: .normal)
        hapticsSwitch.onTintColor = theme.accentColor

        themeControl.backgroundColor = theme.keyBackground
        themeControl.selectedSegmentTintColor = theme.accentColor
        themeControl.setTitleTextAttributes([.foregroundColor: theme.keyText], for: .normal)
        themeControl.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)

        for label in [heightLabel, fontLabel, giphyLabel] {
            label.textColor = theme.toolbarText
        }
        for label in [heightValueLabel, fontValueLabel] {
            label.textColor = theme.keyText
        }
        for slider in [heightSlider, fontSlider] {
            slider.minimumTrackTintColor = theme.accentColor
            slider.thumbTintColor = theme.accentColor
        }

        giphyField.backgroundColor = theme.keyBackground
        giphyField.textColor = theme.keyText
        giphyField.tintColor = theme.accentColor
        giphyField.attributedPlaceholder = NSAttributedString(
            string: "GIPHY API Key",
            attributes: [.foregroundColor: theme.toolbarText.withAlphaComponent(0.6)]
        )
        pasteButton.setTitleColor(theme.accentColor, for: .normal)
    }

    /// প্যানেল দেখানোর আগে সেভ করা মান থেকে কন্ট্রোল সাজায়
    func reloadValues() {
        let currentID = ThemeManager.shared.currentThemeID
        if let index = themeIDs.firstIndex(of: currentID) {
            themeControl.selectedSegmentIndex = index
        } else {
            // অন্য থিম (AMOLED, Pink ইত্যাদি) থাকলে কোনো সেগমেন্ট নির্বাচিত দেখাবে না
            themeControl.selectedSegmentIndex = UISegmentedControl.noSegment
        }
        hapticsSwitch.isOn = ThemeManager.shared.hapticsEnabled

        heightSlider.value = Float(KeyboardSettings.heightScale)
        fontSlider.value = Float(KeyboardSettings.fontScale)
        updateValueLabels()

        if !giphyField.isFirstResponder {
            giphyField.text = KeyboardSettings.giphyAPIKey
        }
    }

    private func updateValueLabels() {
        heightValueLabel.text = percentText(heightSlider.value)
        fontValueLabel.text = percentText(fontSlider.value)
    }

    private func percentText(_ value: Float) -> String {
        return "\(Int((Double(value) * 100).rounded()))%"
    }

    /// ৫% ধাপে মেলায়, যাতে ১০০% ঠিকঠাক ধরা যায়
    private func snapped(_ value: Float) -> Double {
        return (Double(value) * 20).rounded() / 20
    }

    // MARK: - Actions

    @objc private func themeChanged() {
        let index = themeControl.selectedSegmentIndex
        guard index >= 0, index < themeIDs.count else { return }
        delegate?.settingsPanelDidSelectTheme(themeIDs[index])
    }

    @objc private func hapticsChanged() {
        delegate?.settingsPanelDidToggleHaptics(hapticsSwitch.isOn)
    }

    /// স্লাইডার টানার সময় শুধু শতকরা লেখা বদলায় (ভারী rebuild নয়)
    @objc private func sliderMoved() {
        updateValueLabels()
    }

    /// আঙুল তুললে সেভ + কিবোর্ডে প্রয়োগ
    @objc private func sliderCommitted() {
        let height = snapped(heightSlider.value)
        let font = snapped(fontSlider.value)
        heightSlider.value = Float(height)
        fontSlider.value = Float(font)
        updateValueLabels()

        KeyboardSettings.heightScale = height
        KeyboardSettings.fontScale = font
        delegate?.settingsPanelDidChangeLayout()
    }

    /// প্রতিটি অক্ষরে নীরবে সেভ হয়; টোস্ট দেখায় শেষ হলে/পেস্টে
    @objc private func giphyEditingChanged() {
        KeyboardSettings.giphyAPIKey = giphyField.text ?? ""
    }

    @objc private func pasteTapped() {
        let pasted = (UIPasteboard.general.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pasted.isEmpty else {
            delegate?.settingsPanelDidReport("ক্লিপবোর্ড খালি (অথবা Full Access বন্ধ)")
            return
        }
        giphyField.text = pasted
        KeyboardSettings.giphyAPIKey = pasted
        delegate?.settingsPanelDidReport("GIPHY key সেভ হয়েছে")
    }

    private func reportGiphyState() {
        let hasKey = !KeyboardSettings.giphyAPIKey.isEmpty
        delegate?.settingsPanelDidReport(hasKey ? "GIPHY key সেভ হয়েছে" : "GIPHY key মুছে গেছে")
    }

    @objc private func closeTapped() {
        endEditing(true)
        delegate?.settingsPanelDidRequestClose()
    }

    // MARK: - UITextFieldDelegate

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        KeyboardSettings.giphyAPIKey = textField.text ?? ""
        reportGiphyState()
    }
}
