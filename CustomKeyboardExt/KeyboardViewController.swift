import UIKit

final class KeyboardViewController: UIInputViewController {
    private var isBanglaMode = true
    private var isNumberMode = false
    private var currentBuffer = ""
    private var theme: KeyboardTheme = .defaultDark
    
    private let toolbar = KeyboardToolbar()
    private let suggestionBar = UIScrollView()
    private let suggestionStack = UIStackView()
    private let keyStack = UIStackView()
    private let emojiPanel = UIView() // ফেজ ৩-এ আসবে
    private let gifPanel = UIView() // ফেজ ৩-এ আসবে
    private let stickerPanel = UIView() // ফেজ ৩-এ আসবে

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    private func setupUI() {
        view.backgroundColor = theme.background
        
        // টুলবার সেটআপ
        toolbar.delegate = self
        toolbar.applyTheme(theme)
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(toolbar)
        
        // সাজেশন বার সেটআপ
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
        
        // স্পেশাল বাটন ডিজাইন
        let specialKeys = ["⌫", "⇧", "return", "123", "ABC", "space", "🌐"]
        if specialKeys.contains(title) {
            button.backgroundColor = theme.specialKeyBackground
            button.setTitleColor(theme.specialKeyText, for: .normal)
        }
        
        if title == "space" {
            // স্পেস বারে ড্র্যাগ করে কার্সর মুভ করার জন্য
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handleSpacePan(_:)))
            button.addGestureRecognizer(pan)
        }
        
        // পপ-আপ অ্যানিমেশন ইভেন্ট
        button.addTarget(self, action: #selector(keyTouchDown(_:)), for: .touchDown)
        button.addTarget(self, action: #selector(keyTouchUp(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        button.addTarget(self, action: #selector(keyTapped(_:)), for: .touchUpInside)
        
        return button
    }

    // MARK: - Pop-up Animation
    @objc private func keyTouchDown(_ sender: UIButton) {
        HapticManager.shared.keyTap()
        
        // পপ-আপ (Callout) ইফেক্ট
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
            // ফেজ ২-এ নাম্বার প্যাডের লজিক আসবে
        case "ABC":
            isNumberMode = false
        default:
            currentBuffer += key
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
        // ফেজ ২-এ এখানে Avro ইঞ্জিন যুক্ত হবে
        let converted = currentBuffer // আপাতত সোজা টেক্সট বসাচ্ছে
        textDocumentProxy.insertText(converted)
        currentBuffer = ""
        suggestionStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
    }

    private func updateSuggestions() {
        suggestionStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard !currentBuffer.isEmpty else { return }
        
        // ফেজ ২-এ এখানে Avro সাজেশন আসবে
        let btn = UIButton(type: .system)
        btn.setTitle(currentBuffer, for: .normal)
        btn.setTitleColor(theme.accentColor, for: .normal)
        btn.backgroundColor = theme.keyBackground
        btn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12)
        btn.layer.cornerRadius = 6
        btn.addTarget(self, action: #selector(suggestionTapped(_:)), for: .touchUpInside)
        suggestionStack.addArrangedSubview(btn)
    }
    
    @objc private func suggestionTapped(_ sender: UIButton) {
        if let text = sender.titleLabel?.text {
            textDocumentProxy.insertText(text)
            currentBuffer = ""
            suggestionStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        }
    }
}

extension KeyboardViewController: KeyboardToolbarDelegate {
    func toolbarDidTapEmoji() { /* ফেজ ৩ */ }
    func toolbarDidTapGIF() { /* ফেজ ৩ */ }
    func toolbarDidTapSticker() { /* ফেজ ৩ */ }
    func toolbarDidTapClipboard() { /* ফেজ ৫ */ }
    func toolbarDidTapAI() { /* ফেজ ৪ */ }
    func toolbarDidTapSettings() { /* ফেজ ৫ */ }
    
    func toolbarDidTapVoice() {
        // ভয়েস টাইপিংয়ের জন্য হোস্ট অ্যাপ ওপেন করা
        if let url = URL(string: "sweetkey://voice") {
            extensionContext?.open(url, completionHandler: nil)
        }
    }
}