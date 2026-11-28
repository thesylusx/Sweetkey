import UIKit

final class KeyboardViewController: UIInputViewController {
    private let engine = BanglaPhoneticEngine()
    
    private var isBanglaMode = true
    private var isNumberMode = false
    private var currentBuffer = ""
    private var theme: KeyboardTheme = .defaultDark
    
    // UI কম্পোনেন্ট
    private let toolbar = KeyboardToolbar()
    private let suggestionBar = UIScrollView()
    private let suggestionStack = UIStackView()
    private let keyStack = UIStackView()
    
    // প্যানেলগুলো
    private let emojiPanel = EmojiPanel()
    private let gifPanel = GIFPanel()
    private let stickerPanel = StickerPanel()

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    private func setupUI() {
        view.backgroundColor = theme.background
        
        // টুলবার
        toolbar.delegate = self
        toolbar.applyTheme(theme)
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(toolbar)
        
        // সাজেশন বার
        suggestionBar.showsHorizontalScrollIndicator = false
        suggestionBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(suggestionBar)
        
        suggestionStack.axis = .horizontal
        suggestionStack.spacing = 8
        suggestionStack.translatesAutoresizingMaskIntoConstraints = false
        suggestionBar.addSubview(suggestionStack)
        
        // মেইন কী-বোর্ড স্ট্যাক
        keyStack.axis = .vertical
        keyStack.spacing = 6
        keyStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(keyStack)
        
        // প্যানেলগুলো সেটআপ
        emojiPanel.delegate = self
        gifPanel.delegate = self
        stickerPanel.delegate = self
        
        emojiPanel.translatesAutoresizingMaskIntoConstraints = false
        gifPanel.translatesAutoresizingMaskIntoConstraints = false
        stickerPanel.translatesAutoresizingMaskIntoConstraints = false
        
        view.addSubview(emojiPanel)
        view.addSubview(gifPanel)
        view.addSubview(stickerPanel)
        
        emojiPanel.isHidden = true
        gifPanel.isHidden = true
        stickerPanel.isHidden = true
        
        // কনস্ট্রেইন্ট
        NSLayoutConstraint.activate([
            toolbar.topAnchor.constraint(equalTo: view.topAnchor),
            toolbar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            toolbar.heightAnchor.constraint(equalToConstant: 40),
            
            suggestionBar.topAnchor.constraint(equalTo: toolbar.bottomAnchor),
            suggestionBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            suggestionBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            suggestionBar.heightAnchor.constraint(equalToConstant: 40),
            
            suggestionStack.leadingAnchor.constraint(equalTo: suggestionBar.leadingAnchor, constant: 8),
            suggestionStack.trailingAnchor.constraint(equalTo: suggestionBar.trailingAnchor, constant: -8),
            suggestionStack.topAnchor.constraint(equalTo: suggestionBar.topAnchor),
            suggestionStack.bottomAnchor.constraint(equalTo: suggestionBar.bottomAnchor),
            suggestionStack.heightAnchor.constraint(equalTo: suggestionBar.heightAnchor),
            
            keyStack.topAnchor.constraint(equalTo: suggestionBar.bottomAnchor, constant: 6),
            keyStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            keyStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
            keyStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -6)
        ])
        
        // প্যানেলগুলোর কনস্ট্রেইন্ট (keyStack এর জায়গায় এরা বসবে)
        for panel in [emojiPanel, gifPanel, stickerPanel] {
            NSLayoutConstraint.activate([
                panel.topAnchor.constraint(equalTo: suggestionBar.bottomAnchor, constant: 6),
                panel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
                panel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
                panel.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -6)
            ])
        }
        
        buildKeys()
    }

    private func buildKeys() {
        keyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        
        let rows = [
            ["q","w","e","r","t","y","u","i","o","p"],
            ["a","s","d","f","g","h","j","k","l"],
            ["⇧","z","x","c","v","b","n","m","⌫"],
            ["123","🌐","space","return"]
        ]
        
        for row in rows {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.spacing = 5
            rowStack.distribution = .fillProportionally
            for key in row {
                rowStack.addArrangedSubview(makeKeyButton(title: key))
            }
            keyStack.addArrangedSubview(rowStack)
        }
    }

    private func makeKeyButton(title: String) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 20, weight: .regular)
        button.setTitleColor(theme.keyText, for: .normal)
        button.backgroundColor = theme.keyBackground
        button.layer.cornerRadius = 6
        button.layer.masksToBounds = true
        
        let specialKeys = ["⌫", "⇧", "return", "123", "ABC", "space", "🌐"]
        if specialKeys.contains(title) {
            button.backgroundColor = theme.specialKeyBackground
            button.setTitleColor(theme.specialKeyText, for: .normal)
        }
        
        if title == "space" {
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handleSpacePan(_:)))
            button.addGestureRecognizer(pan)
        }
        
        button.addTarget(self, action: #selector(keyTouchDown(_:)), for: .touchDown)
        button.addTarget(self, action: #selector(keyTouchUp(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        button.addTarget(self, action: #selector(keyTapped(_:)), for: .touchUpInside)
        
        return button
    }

    @objc private func keyTouchDown(_ sender: UIButton) {
        HapticManager.shared.keyTap()
        UIView.animate(withDuration: 0.08, delay: 0, options: .curveEaseOut) {
            sender.transform = CGAffineTransform(scaleX: 1.3, y: 1.3)
            sender.layer.zPosition = 1
            sender.alpha = 0.8
        }
    }

    @objc private func keyTouchUp(_ sender: UIButton) {
        UIView.animate(withDuration: 0.1, delay: 0, options: .curveEaseOut) {
            sender.transform = .identity
            sender.layer.zPosition = 0
            sender.alpha = 1.0
        }
    }

    @objc private func keyTapped(_ sender: UIButton) {
        guard let key = sender.titleLabel?.text else { return }
        
        switch key {
        case "⌫":
            if !currentBuffer.isEmpty {
                currentBuffer.removeLast()
                updateSuggestions()
            } else {
                textDocumentProxy.deleteBackward()
            }
        case "space":
            commitBuffer()
            textDocumentProxy.insertText(" ")
        case "return":
            commitBuffer()
            textDocumentProxy.insertText("\n")
        case "🌐":
            isBanglaMode.toggle()
            updateSuggestions()
        case "123":
            isNumberMode = true
        case "ABC":
            isNumberMode = false
        default:
            currentBuffer += key.lowercased()
            updateSuggestions()
        }
    }

    @objc private func handleSpacePan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: view)
        let offset = Int(translation.x / 8)
        guard offset != 0 else { return }
        
        for _ in 0..<abs(offset) {
            textDocumentProxy.adjustTextPosition(byCharacterOffset: offset > 0 ? 1 : -1)
        }
        gesture.setTranslation(.zero, in: view)
    }

    private func commitBuffer() {
        guard !currentBuffer.isEmpty else { return }
        let converted = engine.convert(currentBuffer, language: isBanglaMode ? .bangla : .english)
        textDocumentProxy.insertText(converted)
        currentBuffer = ""
        clearSuggestions()
    }

    private func updateSuggestions() {
        clearSuggestions()
        guard !currentBuffer.isEmpty else { return }
        
        let raw = currentBuffer
        let converted = engine.convert(raw, language: isBanglaMode ? .bangla : .english)
        
        var suggestions = [raw, converted]
        if raw == converted { suggestions.removeLast() }
        
        for text in suggestions {
            let btn = UIButton(type: .system)
            btn.setTitle(text, for: .normal)
            btn.setTitleColor(theme.accentColor, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
            btn.backgroundColor = theme.keyBackground
            btn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12)
            btn.layer.cornerRadius = 6
            btn.addTarget(self, action: #selector(suggestionTapped(_:)), for: .touchUpInside)
            suggestionStack.addArrangedSubview(btn)
        }
    }
    
    private func clearSuggestions() {
        suggestionStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
    }

    @objc private func suggestionTapped(_ sender: UIButton) {
        if let text = sender.titleLabel?.text {
            textDocumentProxy.insertText(text)
            currentBuffer = ""
            clearSuggestions()
        }
    }
    
    // MARK: - Panel Switching Helpers
    private func showPanel(_ panel: UIView) {
        keyStack.isHidden = true
        emojiPanel.isHidden = true
        gifPanel.isHidden = true
        stickerPanel.isHidden = true
        panel.isHidden = false
    }
    
    private func showKeyboard() {
        keyStack.isHidden = false
        emojiPanel.isHidden = true
        gifPanel.isHidden = true
        stickerPanel.isHidden = true
    }
}

// MARK: - Toolbar Delegate
extension KeyboardViewController: KeyboardToolbarDelegate {
    func toolbarDidTapEmoji() {
        showPanel(emojiPanel)
    }
    func toolbarDidTapGIF() {
        showPanel(gifPanel)
    }
    func toolbarDidTapSticker() {
        stickerPanel.reloadStickers() // নতুন স্টিকার লোড করবে
        showPanel(stickerPanel)
    }
    func toolbarDidTapClipboard() { /* ফেজ ৫ */ }
    func toolbarDidTapAI() { /* ফেজ ৪ */ }
    func toolbarDidTapSettings() { /* ফেজ ৫ */ }
    func toolbarDidTapVoice() {
        if let url = URL(string: "sweetkey://voice") {
            extensionContext?.open(url, completionHandler: nil)
        }
    }
}

// MARK: - Panel Delegates
extension KeyboardViewController: EmojiPanelDelegate {
    func emojiPanelDidSelect(_ emoji: String) {
        textDocumentProxy.insertText(emoji)
    }
    func emojiPanelDidRequestBackspace() {
        textDocumentProxy.deleteBackward()
    }
    func emojiPanelDidRequestSwitchToABC() {
        showKeyboard()
    }
    func emojiPanelDidRequestSpace() {
        textDocumentProxy.insertText(" ")
    }
}

extension KeyboardViewController: GIFPanelDelegate {
    func gifPanelDidSelect(url: String) {
        // কিবোর্ড থেকে সরাসরি ইমেজ পাঠানো যায় না, তাই কপি করে দেওয়া হয়
        UIPasteboard.general.string = url
        HapticManager.shared.success()
        // ব্যবহারকারীকে জানানোর জন্য একটি টোস্ট বা অ্যালার্ট দেখানো যেতে পারে (আপাতত কিবোর্ড বন্ধ হবে না)
    }
    func gifPanelDidRequestSwitchToABC() {
        showKeyboard()
    }
}

extension KeyboardViewController: StickerPanelDelegate {
    func stickerPanelDidSelect(image: UIImage) {
        // স্টিকার ক্লিপবোর্ডে কপি করা হচ্ছে
        UIPasteboard.general.image = image
        HapticManager.shared.success()
    }
    func stickerPanelDidRequestSwitchToABC() {
        showKeyboard()
    }
}