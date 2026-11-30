import UIKit

protocol SettingsPanelDelegate: AnyObject {
    func settingsPanelDidSelectTheme(_ id: String)
    func settingsPanelDidToggleHaptics(_ enabled: Bool)
    func settingsPanelDidRequestClose()
}

/// কিবোর্ডের ভেতরের সেটিংস প্যানেল (App Group না থাকায় অ্যাপ নয়, কিবোর্ডেই সেটিংস বদলায়)।
/// মান সেভ হয় ThemeManager -> KeyboardSettings -> (গ্রুপ না থাকলে) UserDefaults.standard-এ।
final class SettingsPanel: UIView {

    weak var delegate: SettingsPanelDelegate?

    private let titleLabel = UILabel()
    private let closeButton = UIButton(type: .system)
    private let themeLabel = UILabel()
    private let themeControl = UISegmentedControl(items: ["Dark", "Light", "Neon"])
    private let hapticsLabel = UILabel()
    private let hapticsSwitch = UISwitch()
    private let themeIDs = ["dark", "light", "neon"]

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        titleLabel.text = "⚙️ সেটিংস"
        titleLabel.font = .systemFont(ofSize: 17, weight: .bold)
        titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        closeButton.setTitle("ABC", for: .normal)
        closeButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeButton.setContentHuggingPriority(.required, for: .horizontal)

        themeLabel.text = "থিম"
        themeLabel.font = .systemFont(ofSize: 14, weight: .medium)

        themeControl.addTarget(self, action: #selector(themeChanged), for: .valueChanged)

        hapticsLabel.text = "হ্যাপটিক (কী চাপলে কম্পন)"
        hapticsLabel.font = .systemFont(ofSize: 15, weight: .medium)
        hapticsLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        hapticsSwitch.addTarget(self, action: #selector(hapticsChanged), for: .valueChanged)

        let header = UIStackView(arrangedSubviews: [titleLabel, closeButton])
        header.axis = .horizontal
        header.alignment = .center
        header.distribution = .fill

        let hapticsRow = UIStackView(arrangedSubviews: [hapticsLabel, hapticsSwitch])
        hapticsRow.axis = .horizontal
        hapticsRow.alignment = .center
        hapticsRow.distribution = .fill
        hapticsRow.spacing = 8

        let stack = UIStackView(arrangedSubviews: [header, themeLabel, themeControl, hapticsRow])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -8),
            themeControl.heightAnchor.constraint(equalToConstant: 36)
        ])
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

    @objc private func closeTapped() {
        delegate?.settingsPanelDidRequestClose()
    }
}
