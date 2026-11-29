import UIKit

protocol KeyboardToolbarDelegate: AnyObject {
    func toolbarDidTapEmoji()
    func toolbarDidTapGIF()
    func toolbarDidTapSticker()
    func toolbarDidTapClipboard()
    func toolbarDidTapAI()
    func toolbarDidTapVoice()
    func toolbarDidTapSettings()
}

final class KeyboardToolbar: UIView {
    weak var delegate: KeyboardToolbarDelegate?
    private var buttons: [UIButton] = []
    private var emojiButton: UIButton?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func setup() {
        let stack = UIStackView()
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        let items: [(String, Selector)] = [
            ("😀", #selector(emojiTapped)),
            ("GIF", #selector(gifTapped)),
            ("🏷️", #selector(stickerTapped)),
            ("📋", #selector(clipTapped)),
            ("✨", #selector(aiTapped)),
            ("🎙️", #selector(voiceTapped)),
            ("⚙️", #selector(settingsTapped))
        ]

        for (index, item) in items.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(item.0, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
            btn.addTarget(self, action: item.1, for: .touchUpInside)
            stack.addArrangedSubview(btn)
            buttons.append(btn)
            if index == 0 { emojiButton = btn }
        }
    }

    /// "ইমোজি বাটন লুকান" সেটিং অনুযায়ী
    func setEmojiButtonHidden(_ hidden: Bool) {
        emojiButton?.isHidden = hidden
    }

    func applyTheme(_ theme: KeyboardTheme) {
        backgroundColor = theme.toolbarBackground
        buttons.forEach { $0.setTitleColor(theme.toolbarText, for: .normal) }
    }

    @objc private func emojiTapped() { delegate?.toolbarDidTapEmoji() }
    @objc private func gifTapped() { delegate?.toolbarDidTapGIF() }
    @objc private func stickerTapped() { delegate?.toolbarDidTapSticker() }
    @objc private func clipTapped() { delegate?.toolbarDidTapClipboard() }
    @objc private func aiTapped() { delegate?.toolbarDidTapAI() }
    @objc private func voiceTapped() { delegate?.toolbarDidTapVoice() }
    @objc private func settingsTapped() { delegate?.toolbarDidTapSettings() }
}
