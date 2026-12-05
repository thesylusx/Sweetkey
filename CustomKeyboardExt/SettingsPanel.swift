import UIKit
import os

protocol SettingsPanelDelegate: AnyObject {
    func settingsPanelDidSelectTheme(_ id: String)
    func settingsPanelDidToggleHaptics(_ enabled: Bool)
    /// Height/Font স্লাইডার বা Number Row / Hide Emoji / Key Preview টগলের পর (মান আগেই সেভ হয়ে গেছে)
    func settingsPanelDidChangeLayout()
    /// ছোট বার্তা (টোস্টে দেখানোর জন্য), যেমন GIPHY key সেভ হয়েছে
    func settingsPanelDidReport(_ message: String)
    func settingsPanelDidRequestClose()
}

/// কিবোর্ডের ভেতরের সেটিংস প্যানেল (App Group না থাকায় অ্যাপ নয়, কিবোর্ডেই সেটিংস বদলায়)।
/// সব মান সেভ হয় KeyboardSettings-এর মাধ্যমে (UserDefaults.standard)।
/// গুরুত্বপূর্ণ: Host App-এর টগল কিবোর্ডে পৌঁছায় না (আলাদা স্টোরেজ) — Number Row ইত্যাদি এই প্যানেল থেকেই চালু করতে হয়।
final class SettingsPanel: UIView, UITextFieldDelegate {

    weak var delegate: SettingsPanelDelegate?

    // হেডার (স্ক্রলের বাইরে, সবসময় দেখা যায়)
    private let titleLabel = UILabel()
    private let closeButton = UIButton(type: .system)

    // স্ক্রলযোগ্য অংশ
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let themeLabel = UILabel()
    private let themeControl = UISegmentedControl(items: ["Dark", "Light", "Neon", "Cyan", "Midnight"])
    private let themeIDs = ["dark", "light", "neon", "neoncyan", "midnight"]

    /// কোণা, বর্ডার, গ্লো, গ্লাস স্লাইডার (লাইভ প্রভাব, rebuild লাগে না)
    private let styleControls = KeyStyleControls(frame: .zero)

    private let heightLabel = UILabel()
    private let heightValueLabel = UILabel()
    private let heightSlider = UISlider()

    private let fontLabel = UILabel()
    private let fontValueLabel = UILabel()
    private let fontSlider = UISlider()

    private let resetLearnedButton = UIButton(type: .system)
    private let diagnosticLabel = UILabel()

    private struct ToggleRow {
        let label: UILabel
        let toggle: UISwitch
        let read: () -> Bool
        let write: (Bool) -> Void
        let relayout: Bool
    }
    private var toggleRows: [ToggleRow] = []

    /// ০ = GIPHY, ১ = Gemini
    private struct KeyRow {
        let label: UILabel
        let field: UITextField
        let paste: UIButton
        let title: String
    }
    private var keyRows: [KeyRow] = []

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

        contentStack.axis = .vertical
        contentStack.spacing = 14
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        // থিম
        themeLabel.text = "থিম"
        themeLabel.font = .systemFont(ofSize: 14, weight: .medium)
        themeControl.addTarget(self, action: #selector(themeChanged), for: .valueChanged)
        contentStack.addArrangedSubview(themeLabel)
        contentStack.addArrangedSubview(themeControl)
        contentStack.addArrangedSubview(styleControls)

        // টগল
        addToggle("হ্যাপটিক (কী চাপলে কম্পন)", relayout: false,
                  read: { ThemeManager.shared.hapticsEnabled },
                  write: { [weak self] value in self?.delegate?.settingsPanelDidToggleHaptics(value) })
        addToggle("Sound (কী-ক্লিক শব্দ)", relayout: false,
                  read: { KeyboardSettings.soundEnabled },
                  write: { KeyboardSettings.soundEnabled = $0 })
        addToggle("Number Row (সংখ্যার সারি)", relayout: true,
                  read: { KeyboardSettings.showNumberRow },
                  write: { KeyboardSettings.defaults.set($0, forKey: KeyboardSettings.Key.showNumberRow.rawValue) })
        addToggle("Hide Emoji Button", relayout: true,
                  read: { KeyboardSettings.hideEmojiButton },
                  write: { KeyboardSettings.defaults.set($0, forKey: KeyboardSettings.Key.hideEmojiButton.rawValue) })
        addToggle("Key Preview (কী পপআপ)", relayout: true,
                  read: { KeyboardSettings.showKeyPreview },
                  write: { KeyboardSettings.defaults.set($0, forKey: KeyboardSettings.Key.showKeyPreview.rawValue) })
        // ডিফল্ট বন্ধ: কী না থাকলে false (KeyboardSettings.autoCorrect-এর ডিফল্ট true, তাই সরাসরি defaults পড়া হয়)
        addToggle("Auto-correct (স্পেসে কড়া সংশোধন)", relayout: false,
                  read: { KeyboardSettings.defaults.bool(forKey: KeyboardSettings.Key.autoCorrect.rawValue) },
                  write: { value in
                      KeyboardSettings.defaults.set(value, forKey: KeyboardSettings.Key.autoCorrect.rawValue)
                      AvroConverter.autoCorrectEnabled = value
                  })

        // Keyboard Height
        heightLabel.text = "Keyboard Height"
        heightLabel.font = .systemFont(ofSize: 14, weight: .medium)
        heightValueLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
        heightSlider.minimumValue = 0.8
        heightSlider.maximumValue = 1.2
        heightSlider.addTarget(self, action: #selector(sliderMoved), for: .valueChanged)
        heightSlider.addTarget(self, action: #selector(sliderCommitted), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        contentStack.addArrangedSubview(makeSliderBlock(title: heightLabel, value: heightValueLabel, slider: heightSlider))

        // Font Size
        fontLabel.text = "Font Size"
        fontLabel.font = .systemFont(ofSize: 14, weight: .medium)
        fontValueLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
        fontSlider.minimumValue = 0.8
        fontSlider.maximumValue = 1.3
        fontSlider.addTarget(self, action: #selector(sliderMoved), for: .valueChanged)
        fontSlider.addTarget(self, action: #selector(sliderCommitted), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        contentStack.addArrangedSubview(makeSliderBlock(title: fontLabel, value: fontValueLabel, slider: fontSlider))

        // API key ফিল্ড
        addKeyRow(title: "GIPHY API Key")
        addKeyRow(title: "Gemini API Key")

        // শেখা শব্দ মুছুন
        resetLearnedButton.setTitle("🗑 শেখা শব্দ মুছুন", for: .normal)
        resetLearnedButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        resetLearnedButton.contentHorizontalAlignment = .leading
        resetLearnedButton.addTarget(self, action: #selector(resetLearnedTapped), for: .touchUpInside)
        contentStack.addArrangedSubview(resetLearnedButton)

        // ডায়াগনস্টিক
        diagnosticLabel.font = .systemFont(ofSize: 12)
        diagnosticLabel.numberOfLines = 0
        contentStack.addArrangedSubview(diagnosticLabel)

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

            themeControl.heightAnchor.constraint(equalToConstant: 36)
        ])
    }

    private func addToggle(_ title: String, relayout: Bool, read: @escaping () -> Bool, write: @escaping (Bool) -> Void) {
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 15, weight: .medium)
        label.numberOfLines = 0
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let toggle = UISwitch()
        let index = toggleRows.count
        toggle.addAction(UIAction { [weak self] _ in self?.toggleChanged(index) }, for: .valueChanged)
        toggleRows.append(ToggleRow(label: label, toggle: toggle, read: read, write: write, relayout: relayout))

        let row = UIStackView(arrangedSubviews: [label, toggle])
        row.axis = .horizontal
        row.alignment = .center
        row.distribution = .fill
        row.spacing = 8
        contentStack.addArrangedSubview(row)
    }

    private func addKeyRow(title: String) {
        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 14, weight: .medium)

        let index = keyRows.count
        let field = UITextField()
        field.tag = index
        field.placeholder = title
        field.font = .systemFont(ofSize: 14)
        field.borderStyle = .none
        field.layer.cornerRadius = 8
        field.layer.masksToBounds = true
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.spellCheckingType = .no
        field.returnKeyType = .done
        field.clearButtonMode = .whileEditing
        field.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        field.leftViewMode = .always
        field.delegate = self
        field.addTarget(self, action: #selector(keyEditingChanged(_:)), for: .editingChanged)
        field.heightAnchor.constraint(equalToConstant: 40).isActive = true

        let paste = UIButton(type: .system)
        paste.tag = index
        paste.setTitle("Paste", for: .normal)
        paste.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        paste.setContentHuggingPriority(.required, for: .horizontal)
        paste.setContentCompressionResistancePriority(.required, for: .horizontal)
        paste.addTarget(self, action: #selector(pasteTapped(_:)), for: .touchUpInside)

        let row = UIStackView(arrangedSubviews: [field, paste])
        row.axis = .horizontal
        row.alignment = .center
        row.distribution = .fill
        row.spacing = 10

        keyRows.append(KeyRow(label: label, field: field, paste: paste, title: title))
        contentStack.addArrangedSubview(label)
        contentStack.addArrangedSubview(row)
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
        closeButton.setTitleColor(theme.accentColor, for: .normal)
        resetLearnedButton.setTitleColor(theme.accentColor, for: .normal)
        diagnosticLabel.textColor = theme.toolbarText

        for row in toggleRows {
            row.label.textColor = theme.keyText
            row.toggle.onTintColor = theme.accentColor
        }

        // নির্বাচিত সেগমেন্টের লেখা: accent উজ্জ্বল (যেমন cyan) হলে কালো, নইলে সাদা — যেন সবসময় পড়া যায়
        let segmentFont = UIFont.systemFont(ofSize: 13, weight: .medium)
        let selectedText: UIColor = theme.accentColor.luminance > 0.6 ? .black : .white
        themeControl.backgroundColor = theme.keyBackground
        themeControl.selectedSegmentTintColor = theme.accentColor
        themeControl.setTitleTextAttributes([.foregroundColor: theme.keyText, .font: segmentFont], for: .normal)
        themeControl.setTitleTextAttributes([.foregroundColor: selectedText, .font: segmentFont], for: .selected)

        styleControls.applyTheme(theme)

        for label in [heightLabel, fontLabel] {
            label.textColor = theme.toolbarText
        }
        for label in [heightValueLabel, fontValueLabel] {
            label.textColor = theme.keyText
        }
        for slider in [heightSlider, fontSlider] {
            slider.minimumTrackTintColor = theme.accentColor
            slider.thumbTintColor = theme.accentColor
        }

        for row in keyRows {
            row.label.textColor = theme.toolbarText
            row.field.backgroundColor = theme.keyBackground
            row.field.textColor = theme.keyText
            row.field.tintColor = theme.accentColor
            row.field.attributedPlaceholder = NSAttributedString(
                string: row.title,
                attributes: [.foregroundColor: theme.toolbarText.withAlphaComponent(0.6)]
            )
            row.paste.setTitleColor(theme.accentColor, for: .normal)
        }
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

        styleControls.reload()

        for row in toggleRows {
            row.toggle.isOn = row.read()
        }

        heightSlider.value = Float(KeyboardSettings.heightScale)
        fontSlider.value = Float(KeyboardSettings.fontScale)
        updateValueLabels()

        for (index, row) in keyRows.enumerated() where !row.field.isFirstResponder {
            row.field.text = storedKey(index)
        }

        updateDiagnostics()
    }

    /// শব্দতালিকা লোড হয়েছে কি না ও কিবোর্ড এক্সটেনশনের বাকি মেমোরি (OS-এর সীমার ভেতরে)
    private func updateDiagnostics() {
        let loader = DictionaryLoader.shared
        loader.preloadInBackground()
        let dictionaryText: String
        if !loader.isLoaded {
            dictionaryText = "⏳ শব্দতালিকা লোড হচ্ছে…"
        } else if loader.wordCount == 0 {
            dictionaryText = "⚠️ শব্দতালিকা খালি বা ফাইল পাওয়া যায়নি"
        } else {
            dictionaryText = "✅ শব্দতালিকা: \(loader.wordCount) শব্দ"
        }
        let megabytes = os_proc_available_memory() / (1024 * 1024)
        diagnosticLabel.text = dictionaryText + "\nবাকি মেমোরি ≈ \(megabytes) MB"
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

    // MARK: - API key storage (০ = GIPHY, ১ = Gemini)

    private func storedKey(_ index: Int) -> String {
        return index == 0 ? KeyboardSettings.giphyAPIKey : KeyboardSettings.geminiAPIKey
    }

    private func store(_ value: String, at index: Int) {
        if index == 0 {
            KeyboardSettings.giphyAPIKey = value
        } else {
            KeyboardSettings.geminiAPIKey = value
        }
    }

    private func keyName(_ index: Int) -> String {
        return index == 0 ? "GIPHY" : "Gemini"
    }

    // MARK: - Actions

    @objc private func themeChanged() {
        let index = themeControl.selectedSegmentIndex
        guard index >= 0, index < themeIDs.count else { return }
        delegate?.settingsPanelDidSelectTheme(themeIDs[index])
    }

    private func toggleChanged(_ index: Int) {
        guard index < toggleRows.count else { return }
        let row = toggleRows[index]
        row.write(row.toggle.isOn)
        if row.relayout {
            delegate?.settingsPanelDidChangeLayout()
        }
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

    /// শেখা শব্দ (বাংলা ও ইংরেজি) স্টোরেজ থেকে মুছে মেমোরির তালিকাও খালি করে
    @objc private func resetLearnedTapped() {
        KeyboardSettings.defaults.removeObject(forKey: LearnedWordsManager.defaultsKey)
        NotificationCenter.default.post(name: LearnedWordsManager.didResetNotification, object: nil)
        delegate?.settingsPanelDidReport("শেখা শব্দ মুছে গেছে")
    }

    /// প্রতিটি অক্ষরে নীরবে সেভ হয়; টোস্ট দেখায় শেষ হলে/পেস্টে
    @objc private func keyEditingChanged(_ sender: UITextField) {
        store(sender.text ?? "", at: sender.tag)
    }

    @objc private func pasteTapped(_ sender: UIButton) {
        let index = sender.tag
        guard index < keyRows.count else { return }
        let pasted = (UIPasteboard.general.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pasted.isEmpty else {
            delegate?.settingsPanelDidReport("ক্লিপবোর্ড খালি (অথবা Full Access বন্ধ)")
            return
        }
        keyRows[index].field.text = pasted
        store(pasted, at: index)
        delegate?.settingsPanelDidReport("\(keyName(index)) key সেভ হয়েছে")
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
        let index = textField.tag
        store(textField.text ?? "", at: index)
        let hasKey = !storedKey(index).isEmpty
        delegate?.settingsPanelDidReport(hasKey ? "\(keyName(index)) key সেভ হয়েছে" : "\(keyName(index)) key মুছে গেছে")
    }
}
