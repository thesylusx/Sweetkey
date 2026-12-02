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

    // Glass effect (glassmorphism)
    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
    private let separator = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupGlass()
        setup()
    }
    required init?(coder: NSCoder) { fatalError() }

    /// সবার নিচে ব্লার লেয়ার (বাটনগুলো এর ওপরে বসে) + নিচে হালকা hairline
    private func setupGlass() {
        isOpaque = false
        backgroundColor = .clear

        blurView.translatesAutoresizingMaskIntoConstraints = false
        blurView.isUserInteractionEnabled = false
        addSubview(blurView)
        NSLayoutConstraint.activate([
            blurView.leadingAnchor.constraint(equalTo: leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: trailingAnchor),
            blurView.topAnchor.constraint(equalTo: topAnchor),
            blurView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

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

        // নিচের hairline (বাটনের ওপরে, কিন্তু টাচ আটকায় না)
        separator.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        separator.isUserInteractionEnabled = false
        separator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(separator)
        NSLayoutConstraint.activate([
            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: bottomAnchor),
            separator.heightAnchor.constraint(equalToConstant: 0.5)
        ])
    }

    /// "ইমোজি বাটন লুকান" সেটিং অনুযায়ী
    func setEmojiButtonHidden(_ hidden: Bool) {
        emojiButton?.isHidden = hidden
    }

    func applyTheme(_ theme: KeyboardTheme) {
        // সলিড ব্যাকগ্রাউন্ড নয় — থিমের রং হালকা tint হয়ে ব্লারের ওপর বসে, তাই কাচের মতো স্বচ্ছ দেখায়
        backgroundColor = .clear
        blurView.contentView.backgroundColor = theme.toolbarBackground.withAlphaComponent(0.35)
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
