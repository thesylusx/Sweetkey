import UIKit

final class KeyboardViewController: UIInputViewController {
    private let engine = BanglaPhoneticEngine()
    private let aiService = AIService()
    private let clipboard = ClipboardManager()
    
    private var isBanglaMode = true
    private var isNumberMode = false
    private var currentBuffer = ""
    private var theme: KeyboardTheme = .defaultDark
    
    private let toolbar = KeyboardToolbar()
    private let suggestionBar = UIScrollView()
    private let suggestionStack = UIStackView()
    private let keyStack = UIStackView()
    
    private let emojiPanel = EmojiPanel()
    private let gifPanel = GIFPanel()
    private let stickerPanel = StickerPanel()
    private let clipboardBar = ClipboardHistoryBar()

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // অ্যাপ থেকে থিম লোড করা
        theme = ThemeManager.shared.currentTheme
        applyTheme()
        checkPendingVoiceText()
    }

    private func setupUI() {
        view.backgroundColor = theme.background
        
        // টুলবার
        toolbar.delegate = self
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
        
        // ক্লিপবোর্ড বার (লুকানো থাকবে)
        clipboardBar.delegate = self
        clipboardBar.isHidden = true
        clipboardBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(clipboardBar)
        
        // মেইন কী-বোর্ড
        keyStack.axis = .vertical
        keyStack.spacing = 6
        keyStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(keyStack)
        
        // প্যানেলগুলো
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
        
        // কনস্ট্রেইন্ট সেটআপ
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
            
            clipboardBar.topAnchor.constraint(equalTo: suggestionBar.bottomAnchor),
            clipboardBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            clipboardBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            clipboardBar.heightAnchor.constraint(equalToConstant: 40),
            
            keyStack.topAnchor.constraint(equalTo: clipboardBar.bottomAnchor, constant: 6),
            keyStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
            keyStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
            keyStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -6)
        ])
        
        for panel in [emojiPanel, gifPanel, stickerPanel] {
            NSLayoutConstraint.activate([
                panel.topAnchor.constraint(equalTo: clipboardBar.bottomAnchor, constant: 6),
                panel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
                panel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
                panel.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -6)
            ])
        }
        
        buildKeys()
        applyTheme()
    }
    
    private func applyTheme() {
        view.backgroundColor = theme.background
        toolbar.applyTheme(theme)
        suggestionBar.backgroundColor = theme.toolbarBackground
        clipboardBar.applyTheme(theme)
        emojiPanel.applyTheme(theme)
        gifPanel.applyTheme(theme)
        stickerPanel.applyTheme(theme)
        buildKeys() // বাটন রিফ্রেশ করা নতুন থিমের জন্য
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
    
    private func showPanel(_ panel: UIView) {
        keyStack.isHidden = true
        emojiPanel.isHidden = true
        gifPanel.isHidden = true
        stickerPanel.isHidden = true
        clipboardBar.isHidden = true
        panel.isHidden = false
    }
    
    private func showKeyboard() {
        keyStack.isHidden = false
        emojiPanel.isHidden = true
        gifPanel.isHidden = true
        stickerPanel.isHidden = true
        clipboardBar.isHidden = true
    }
    
    private func checkPendingVoiceText() {
        guard let pending = SharedVoiceStore.peekPendingVoiceText(), !pending.isEmpty else { return }
        
        let preview = pending.count > 140 ? String(pending.prefix(140)) + "…" : pending
        let alert = UIAlertController(
            title: "🎙️ Voice Input",
            message: "ইনপুট বক্সে যোগ করবেন?\n\n\"\(preview)\"",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "যোগ করুন", style: .default) { [weak self] _ in
            self?.textDocumentProxy.insertText(pending)
            SharedVoiceStore.clearPending()
            HapticManager.shared.success()
        })
        alert.addAction(UIAlertAction(title: "বাতিল", style: .cancel) { _ in
            SharedVoiceStore.clearPending()
        })
        present(alert, animated: true)
    }
}

// MARK: - Toolbar Delegate
extension KeyboardViewController: KeyboardToolbarDelegate {
    func toolbarDidTapEmoji() { showPanel(emojiPanel) }
    func toolbarDidTapGIF() { showPanel(gifPanel) }
    func toolbarDidTapSticker() { stickerPanel.reloadStickers(); showPanel(stickerPanel) }
    
    func toolbarDidTapClipboard() {
        clipboard.refreshFromPasteboard()
        clipboardBar.reload(with: clipboard.items)
        
        // টগল লজিক
        let isCurrentlyHidden = clipboardBar.isHidden
        showKeyboard() // প্রথমে সব লুকাই
        if isCurrentlyHidden {
            clipboardBar.isHidden = false
        }
    }
    
    func toolbarDidTapAI() {
        let text = currentBuffer.isEmpty ? (textDocumentProxy.documentContextBeforeInput ?? "") : currentBuffer
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        
        showKeyboard()
        clearSuggestions()
        let loadingBtn = UIButton(type: .system)
        loadingBtn.setTitle("✨ AI কাজ করছে...", for: .normal)
        loadingBtn.setTitleColor(theme.accentColor, for: .normal)
        suggestionStack.addArrangedSubview(loadingBtn)
        
        aiService.rewrite(text: text) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.clearSuggestions()
                switch result {
                case .success(let output):
                    let btn = UIButton(type: .system)
                    btn.setTitle(output, for: .normal)
                    btn.setTitleColor(.white, for: .normal)
                    btn.backgroundColor = self.theme.accentColor
                    btn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12)
                    btn.layer.cornerRadius = 6
                    btn.addTarget(self, action: #selector(self.suggestionTapped(_:)), for: .touchUpInside)
                    self.suggestionStack.addArrangedSubview(btn)
                    HapticManager.shared.success()
                case .failure(let error):
                    let errBtn = UIButton(type: .system)
                    errBtn.setTitle("AI: \(error.localizedDescription)", for: .normal)
                    errBtn.setTitleColor(.red, for: .normal)
                    errBtn.titleLabel?.font = .systemFont(ofSize: 12)
                    self.suggestionStack.addArrangedSubview(errBtn)
                }
            }
        }
    }
    
    func toolbarDidTapSettings() { /* সেটিংস লিংক */ }
    
    func toolbarDidTapVoice() {
        if let url = URL(string: "sweetkey://voice") {
            extensionContext?.open(url, completionHandler: nil)
        }
    }
}

// MARK: - Panel Delegates
extension KeyboardViewController: EmojiPanelDelegate {
    func emojiPanelDidSelect(_ emoji: String) { textDocumentProxy.insertText(emoji) }
    func emojiPanelDidRequestBackspace() { textDocumentProxy.deleteBackward() }
    func emojiPanelDidRequestSwitchToABC() { showKeyboard() }
    func emojiPanelDidRequestSpace() { textDocumentProxy.insertText(" ") }
}

extension KeyboardViewController: GIFPanelDelegate {
    func gifPanelDidSelect(url: String) {
        UIPasteboard.general.string = url
        HapticManager.shared.success()
        showKeyboard()
    }
    func gifPanelDidRequestSwitchToABC() { showKeyboard() }
}

extension KeyboardViewController: StickerPanelDelegate {
    func stickerPanelDidSelect(image: UIImage) {
        UIPasteboard.general.image = image
        HapticManager.shared.success()
        showKeyboard()
    }
    func stickerPanelDidRequestSwitchToABC() { showKeyboard() }
}

extension KeyboardViewController: ClipboardHistoryBarDelegate {
    func clipboardBarDidSelect(_ text: String) {
        textDocumentProxy.insertText(text)
        showKeyboard()
        HapticManager.shared.success()
    }
    func clipboardBarDidRequestClear() {
        clipboard.clear()
        clipboardBar.reload(with: [])
    }
}