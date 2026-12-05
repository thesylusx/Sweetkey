import UIKit

/// ⚙️ প্যানেলের "Key Style" অংশ: লাইভ প্রিভিউ + কোণা, বর্ডার, গ্লো ও গ্লাস (স্বচ্ছতা) স্লাইডার + রিসেট।
/// স্লাইডার টানার সাথে সাথে মান সেভ হয় ও সব কী (সাথে নিচের নমুনা কী) লাইভ বদলায় (`KeyboardSettings.keyStyleDidChangeNotification`)।
/// নমুনা কী দরকার, কারণ সেটিংস প্যানেল খোলা থাকলে আসল কীগুলো লুকানো থাকে।
/// থিম বদলালে স্লাইডার সেই থিমের ডিফল্টে সরে যায় (ইউজার আগে নিজে বদলালে সেই মান থাকে); রিসেট বাটন সব ওভাররাইড মোছে।
/// (UIStackView subclass নয়, কারণ সেখানে `init(coder:)` failable/non-failable সমস্যা হয়—তাই UIView + ভেতরে stack।)
final class KeyStyleControls: UIView {

    private final class Row {
        let kind: KeyboardSettings.KeyStyleValue
        let title = UILabel()
        let value = UILabel()
        let slider = UISlider()

        init(kind: KeyboardSettings.KeyStyleValue, name: String) {
            self.kind = kind
            title.text = name
            slider.minimumValue = Float(kind.range.lowerBound)
            slider.maximumValue = Float(kind.range.upperBound)
        }
    }

    private let stack = UIStackView()
    private let header = UILabel()
    private let previewStack = UIStackView()
    /// স্লাইডার টানলে লাইভ দেখানোর নমুনা কী (সেটিংস খোলা থাকলে আসল কী লুকানো থাকে)
    private let previewKeys: [KeyButton] = [
        KeyButton(id: "a", kind: .letter),
        KeyButton(id: "b", kind: .letter),
        KeyButton(id: "shift", kind: .function)
    ]
    private let resetButton = UIButton(type: .system)
    private let rows: [Row] = [
        Row(kind: .cornerRadius, name: "Key Corner (কোণা)"),
        Row(kind: .borderWidth, name: "Key Border (বর্ডার)"),
        Row(kind: .glow, name: "Glow (আলোর আভা)"),
        Row(kind: .opacity, name: "Glass (কী স্বচ্ছতা)")
    ]
    private var theme = ThemeManager.shared.currentTheme

    override init(frame: CGRect) {
        super.init(frame: frame)

        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        header.text = "Key Style"
        header.font = .systemFont(ofSize: 14, weight: .medium)
        stack.addArrangedSubview(header)

        previewKeys[0].setKeyTitle("A")
        previewKeys[1].setKeyTitle("ক")
        previewKeys[2].setSymbol("shift")
        previewStack.axis = .horizontal
        previewStack.distribution = .fillEqually
        for key in previewKeys {
            key.isUserInteractionEnabled = false
            previewStack.addArrangedSubview(key)
        }
        previewStack.heightAnchor.constraint(equalToConstant: 52).isActive = true
        stack.addArrangedSubview(previewStack)

        for (index, row) in rows.enumerated() {
            row.title.font = .systemFont(ofSize: 13, weight: .regular)
            row.value.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
            row.title.setContentHuggingPriority(.defaultLow, for: .horizontal)
            row.value.setContentHuggingPriority(.required, for: .horizontal)
            row.slider.tag = index
            row.slider.addTarget(self, action: #selector(sliderMoved(_:)), for: .valueChanged)

            let top = UIStackView(arrangedSubviews: [row.title, row.value])
            top.axis = .horizontal
            top.alignment = .center
            let block = UIStackView(arrangedSubviews: [top, row.slider])
            block.axis = .vertical
            block.spacing = 2
            stack.addArrangedSubview(block)
        }

        resetButton.setTitle("↺ Key Style রিসেট (থিমের ডিফল্ট)", for: .normal)
        resetButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        resetButton.contentHorizontalAlignment = .leading
        resetButton.addTarget(self, action: #selector(resetTapped), for: .touchUpInside)
        stack.addArrangedSubview(resetButton)

        syncValues()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Theme / values

    func applyTheme(_ newTheme: KeyboardTheme) {
        theme = newTheme
        header.textColor = newTheme.toolbarText
        for key in previewKeys { key.applyTheme(newTheme) }
        for row in rows {
            row.title.textColor = newTheme.toolbarText
            row.value.textColor = newTheme.keyText
            row.slider.minimumTrackTintColor = newTheme.accentColor
            row.slider.thumbTintColor = newTheme.accentColor
        }
        resetButton.setTitleColor(newTheme.accentColor, for: .normal)
        syncValues()
    }

    /// প্যানেল দেখানোর আগে বর্তমান থিম ও সেভ করা মান থেকে স্লাইডার সাজায়
    func reload() {
        theme = ThemeManager.shared.currentTheme
        for key in previewKeys { key.applyTheme(theme) }
        syncValues()
    }

    private func syncValues() {
        let style = theme.resolvedKeyStyle()
        for row in rows {
            let current: Double
            switch row.kind {
            case .cornerRadius: current = Double(style.cornerRadius)
            case .borderWidth: current = Double(style.borderWidth)
            case .glow: current = Double(style.glow)
            case .opacity: current = Double(style.opacity)
            }
            row.slider.value = Float(current)
            row.value.text = text(for: current, kind: row.kind)
        }
    }

    private func step(for kind: KeyboardSettings.KeyStyleValue) -> Double {
        switch kind {
        case .cornerRadius: return 1
        case .borderWidth: return 0.5
        case .glow, .opacity: return 0.05
        }
    }

    private func text(for value: Double, kind: KeyboardSettings.KeyStyleValue) -> String {
        switch kind {
        case .cornerRadius: return "\(Int(value.rounded())) pt"
        case .borderWidth: return String(format: "%.1f pt", value)
        case .glow, .opacity: return "\(Int((value * 100).rounded()))%"
        }
    }

    // MARK: - Actions

    @objc private func sliderMoved(_ sender: UISlider) {
        guard sender.tag < rows.count else { return }
        let row = rows[sender.tag]
        let stepSize = step(for: row.kind)
        let snapped = (Double(sender.value) / stepSize).rounded() * stepSize
        KeyboardSettings.setKeyStyle(row.kind, to: snapped)
        row.value.text = text(for: snapped, kind: row.kind)
    }

    @objc private func resetTapped() {
        KeyboardSettings.resetKeyStyle()
        syncValues()
    }
}
