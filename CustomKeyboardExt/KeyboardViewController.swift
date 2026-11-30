import UIKit

final class KeyboardViewController: UIInputViewController {

    // MARK: - Services

    private let converter = AvroConverter()
    private let learnedWords = LearnedWordsManager()
    private let aiService = AIService()
    private let clipboard = ClipboardManager()

    // MARK: - Types

    private enum Page { case letters, numbers, symbols, dialPad }
    private enum ShiftState { case off, once, caps }
    private enum Panel { case keys, emoji, gif, sticker, settings }

    private struct KeySpec {
        var id: String
        var title: String? = nil
        var symbol: String? = nil
        var weight: CGFloat = 1
        var kind: KeyButton.Kind = .letter
        var isSpacer = false
    }

    /// Last Word Buffer: শেষ কমিট হওয়া শব্দের আসল (raw) ইংরেজি/Banglish রূপ ও বাংলা রূপ
    private struct LastCommit {
        let raw: String
        let converted: String
        let trailing: String
        let language: BanglaPhoneticEngine.Language
    }

    // MARK: - Config

    private let pinPrefix = "📌 "
    private let toolbarHeight: CGFloat = 36
    private let suggestionHeight: CGFloat = 38
    private let clipboardHeight: CGFloat = 40
    private let bottomInset: CGFloat = 4

    /// কী চেপে ধরলে যে অক্ষর বসবে (সব অক্ষরের জন্য একই তালিকা)
    private static let commonAlternates: [String: String] = [
        "a": "@", "s": "#", "d": "৳", "f": "&", "g": "*", "h": "-", "j": "+", "k": "(", "l": ")",
        "z": "%", "x": "\"", "c": "'", "v": ":", "b": ";", "n": "!", "m": "?"
    ]
    /// নাম্বার রো বন্ধ থাকলে উপরের সারির কীগুলো সংখ্যা দেয়
    private static let topRowDigitAlternates: [String: String] = [
        "q": "1", "w": "2", "e": "3", "r": "4", "t": "5", "y": "6", "u": "7", "i": "8", "o": "9", "p": "0"
    ]
    /// নাম্বার রো চালু থাকলে উপরের সারির কীগুলো চিহ্ন দেয়
    private static let topRowSymbolAlternates: [String: String] = [
        "q": "[", "w": "]", "e": "{", "r": "}", "t": "<", "y": ">", "u": "^", "i": "~", "o": "|", "p": "\\"
    ]

    // MARK: - State

    private var settings = KeyboardSettings.snapshot()
    private var theme: KeyboardTheme = ThemeManager.shared.currentTheme
    private var page: Page = .letters
    private var shiftState: ShiftState = .off
    private var panel: Panel = .keys
    private var isBanglaMode = true
    private var currentBuffer = ""
    private var lastCommit: LastCommit?
    private var isRestoringWord = false
    private var context: KeyboardContextType = .standard
    private var isDecimalPad = false
    private var contextSignature = ""
    private var hasSetupContext = false
    private var renderedRowCount = 4
    private var lastShiftTap = Date.distantPast
    private var lastSpaceTap = Date.distantPast
    private var nonInsertable = Set<String>()
    private var aiOutputs = Set<String>()
    private var deleteHoldTimer: Timer?
    private var deleteRepeatTimer: Timer?
    private var spaceAccumulator: CGFloat = 0
    private var allKeys: [KeyButton] = []
    private weak var shiftKey: KeyButton?
    private weak var spaceKey: KeyButton?
    private var heightConstraint: NSLayoutConstraint?
    private weak var toastLabel: UILabel?

    // MARK: - Views

    private let toolbar = KeyboardToolbar()
    private let suggestionBar = SuggestionBar()
    private let clipboardBar = ClipboardHistoryBar()
    private let topStack = UIStackView()
    private let keyStack = UIStackView()
    private let emojiPanel = EmojiPanel()
    private let gifPanel = GIFPanel()
    private let stickerPanel = StickerPanel()
    private let settingsPanel = SettingsPanel()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        learnedWords.load()
        setupUI()
        applyTheme()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        KeyboardSettings.touchHeartbeat()
        learnedWords.load()
        reloadSettings()
        syncContext()
        updateHeight()
        checkPendingVoiceText()
        refreshSuggestions()
        updateAutoShift()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        commitBuffer()
        stopDeleteRepeat()
        hideAllCallouts()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        syncContext()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateHeight()
    }

    // MARK: - UI Setup

    private func setupUI() {
        toolbar.delegate = self
        suggestionBar.delegate = self
        clipboardBar.delegate = self
        emojiPanel.delegate = self
        gifPanel.delegate = self
        stickerPanel.delegate = self
        settingsPanel.delegate = self
        toolbar.setEmojiButtonHidden(settings.hideEmojiButton)

        clipboardBar.isHidden = true
        let panels: [UIView] = [emojiPanel, gifPanel, stickerPanel, settingsPanel]

        topStack.axis = .vertical
        topStack.spacing = 0
        topStack.translatesAutoresizingMaskIntoConstraints = false
        topStack.addArrangedSubview(toolbar)
        topStack.addArrangedSubview(clipboardBar)
        topStack.addArrangedSubview(suggestionBar)
        view.addSubview(topStack)

        keyStack.axis = .vertical
        keyStack.spacing = 0
        keyStack.distribution = .fillEqually
        keyStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(keyStack)

        for item in panels {
            item.isHidden = true
            item.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(item)
        }

        let height = view.heightAnchor.constraint(equalToConstant: 300)
        height.priority = UILayoutPriority(999)
        height.isActive = true
        heightConstraint = height

        NSLayoutConstraint.activate([
            topStack.topAnchor.constraint(equalTo: view.topAnchor),
            topStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            toolbar.heightAnchor.constraint(equalToConstant: toolbarHeight),
            clipboardBar.heightAnchor.constraint(equalToConstant: clipboardHeight),
            suggestionBar.heightAnchor.constraint(equalToConstant: suggestionHeight),

            keyStack.topAnchor.constraint(equalTo: topStack.bottomAnchor),
            keyStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 3),
            keyStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -3),
            keyStack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -bottomInset)
        ])

        for item in panels {
            NSLayoutConstraint.activate([
                item.topAnchor.constraint(equalTo: topStack.bottomAnchor, constant: 2),
                item.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4),
                item.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4),
                item.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -bottomInset)
            ])
        }
    }

    private func applyTheme() {
        view.backgroundColor = theme.background
        toolbar.applyTheme(theme)
        suggestionBar.applyTheme(theme)
        clipboardBar.applyTheme(theme)
        emojiPanel.applyTheme(theme)
        gifPanel.applyTheme(theme)
        stickerPanel.applyTheme(theme)
        settingsPanel.applyTheme(theme)
        rebuildKeys()
    }

    /// সেভ করা সেটিংস (কিবোর্ডের লোকাল স্টোরেজ) পড়ে প্রয়োগ করে
    private func reloadSettings() {
        let newSettings = KeyboardSettings.snapshot()
        let newTheme = ThemeManager.shared.currentTheme
        let layoutChanged = newSettings.showNumberRow != settings.showNumberRow
            || newSettings.hideEmojiButton != settings.hideEmojiButton
            || newSettings.hidePopupKeys != settings.hidePopupKeys
        let themeChanged = newTheme.id != theme.id

        settings = newSettings
        theme = newTheme
        toolbar.setEmojiButtonHidden(settings.hideEmojiButton)

        if themeChanged {
            applyTheme()
        } else if layoutChanged {
            rebuildKeys()
        }
        updateHeight()
    }

    /// টেক্সট ফিল্ডের ধরণ (ইমেইল/URL/নাম্বার) অনুযায়ী লেআউট ও ভাষা সেট করে
    private func syncContext() {
        let proxy = textDocumentProxy
        let newContext = KeyboardContextDetector.detect(from: proxy)
        let returnRaw = proxy.returnKeyType?.rawValue ?? -1
        let typeRaw = proxy.keyboardType?.rawValue ?? -1
        let signature = "\(newContext)-\(returnRaw)-\(typeRaw)"
        guard signature != contextSignature else { return }
        contextSignature = signature
        isDecimalPad = (proxy.keyboardType == .decimalPad)

        if !hasSetupContext || newContext != context {
            hasSetupContext = true
            context = newContext
            currentBuffer = ""
            lastCommit = nil
            switch newContext {
            case .numberOnly, .phoneNumber:
                page = .dialPad
            case .email, .url:
                isBanglaMode = false
                page = .letters
            default:
                if page == .dialPad { page = .letters }
            }
            refreshSuggestions()
        }
        rebuildKeys()
    }

    // MARK: - Height

    private var baseRowHeight: CGFloat {
        return traitCollection.verticalSizeClass == .compact ? 38 : 50
    }

    private var rowHeight: CGFloat {
        return baseRowHeight * CGFloat(settings.heightScale)
    }

    private func updateHeight() {
        let top = toolbarHeight + suggestionHeight + (clipboardBar.isHidden ? 0 : clipboardHeight)
        var total = top + rowHeight * CGFloat(renderedRowCount) + bottomInset
        if panel != .keys { total = max(total, 310) }
        heightConstraint?.constant = total
    }

    // MARK: - Key rows

    private func rows(for page: Page) -> [[KeySpec]] {
        switch page {
        case .letters: return letterRows()
        case .numbers: return numberRows(symbols: false)
        case .symbols: return numberRows(symbols: true)
        case .dialPad: return dialPadRows()
        }
    }

    private func returnKeyTitle() -> String? {
        switch textDocumentProxy.returnKeyType ?? UIReturnKeyType.default {
        case .go: return "go"
        case .search, .google, .yahoo: return "search"
        case .send: return "send"
        case .done: return "done"
        case .next: return "next"
        case .join: return "join"
        case .route: return "route"
        default: return nil
        }
    }

    private func returnSpec(weight: CGFloat) -> KeySpec {
        let title = returnKeyTitle()
        return KeySpec(id: "return", title: title, symbol: title == nil ? "return" : nil, weight: weight, kind: .action)
    }

    private func letterRows() -> [[KeySpec]] {
        var result: [[KeySpec]] = []

        if settings.showNumberRow {
            result.append("1234567890".map { KeySpec(id: String($0), kind: .symbol) })
        }

        let row1 = "qwertyuiop".map { KeySpec(id: String($0)) }

        var row2: [KeySpec] = [KeySpec(id: "", weight: 0.5, isSpacer: true)]
        row2 += "asdfghjkl".map { KeySpec(id: String($0)) }
        row2.append(KeySpec(id: "", weight: 0.5, isSpacer: true))

        var row3: [KeySpec] = [KeySpec(id: "shift", symbol: "shift", weight: 1.5, kind: .function)]
        row3 += "zxcvbnm".map { KeySpec(id: String($0)) }
        row3.append(KeySpec(id: "delete", symbol: "delete.left", weight: 1.5, kind: .function))

        result.append(row1)
        result.append(row2)
        result.append(row3)
        result.append(letterBottomRow())
        return result
    }

    private func letterBottomRow() -> [KeySpec] {
        let langTitle = isBanglaMode ? "বাং" : "EN"
        let punctuation = isBanglaMode ? "।" : "."

        if context == .email || context == .url {
            let special = (context == .email) ? "@" : "/"
            return [
                KeySpec(id: "123", title: "123", weight: 1.3, kind: .function),
                KeySpec(id: "lang", title: langTitle, weight: 1.0, kind: .function),
                KeySpec(id: special, weight: 1.0, kind: .symbol),
                KeySpec(id: "space", weight: 3.0, kind: .space),
                KeySpec(id: ".", weight: 1.0, kind: .symbol),
                KeySpec(id: ".com", weight: 1.3, kind: .symbol),
                returnSpec(weight: 1.4)
            ]
        }

        var row: [KeySpec] = [
            KeySpec(id: "123", title: "123", weight: 1.3, kind: .function),
            KeySpec(id: "lang", title: langTitle, weight: 1.0, kind: .function)
        ]
        if !settings.hideEmojiButton {
            row.append(KeySpec(id: "emoji", symbol: "face.smiling", weight: 1.0, kind: .function))
        }
        row.append(KeySpec(id: "space", weight: settings.hideEmojiButton ? 4.6 : 3.6, kind: .space))
        row.append(KeySpec(id: punctuation, weight: 1.0, kind: .symbol))
        row.append(returnSpec(weight: 2.1))
        return row
    }

    private func numberRows(symbols: Bool) -> [[KeySpec]] {
        let first: [String]
        let second: [String]
        if symbols {
            first = ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="]
            second = ["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"]
        } else {
            first = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
            second = ["-", "/", ":", ";", "(", ")", "৳", "&", "@", "\""]
        }

        let marks: [String] = [".", ",", "?", "!", isBanglaMode ? "।" : "'"]
        let toggleID = symbols ? "123" : "#+="

        var third: [KeySpec] = [KeySpec(id: toggleID, title: toggleID, weight: 1.4, kind: .function)]
        for mark in marks {
            third.append(KeySpec(id: mark, weight: 1.4, kind: .symbol))
        }
        third.append(KeySpec(id: "delete", symbol: "delete.left", weight: 1.6, kind: .function))

        var bottom: [KeySpec] = [KeySpec(id: "ABC", title: "ABC", weight: 1.5, kind: .function)]
        if !settings.hideEmojiButton {
            bottom.append(KeySpec(id: "emoji", symbol: "face.smiling", weight: 1.0, kind: .function))
        }
        bottom.append(KeySpec(id: "space", weight: settings.hideEmojiButton ? 5.8 : 4.8, kind: .space))
        bottom.append(returnSpec(weight: 2.7))

        let firstRow = first.map { KeySpec(id: $0, kind: .symbol) }
        let secondRow = second.map { KeySpec(id: $0, kind: .symbol) }
        return [firstRow, secondRow, third, bottom]
    }

    private func dialPadRows() -> [[KeySpec]] {
        let digits: [[String]] = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"]]
        var result: [[KeySpec]] = digits.map { row in row.map { KeySpec(id: $0, kind: .symbol) } }
        let leading: KeySpec
        if isDecimalPad {
            leading = KeySpec(id: ".", kind: .symbol)
        } else {
            leading = KeySpec(id: "ABC", title: "ABC", kind: .function)
        }
        result.append([
            leading,
            KeySpec(id: "0", kind: .symbol),
            KeySpec(id: "delete", symbol: "delete.left", kind: .function)
        ])
        return result
    }

    private func alternate(for id: String) -> String? {
        if let common = KeyboardViewController.commonAlternates[id] { return common }
        if settings.showNumberRow {
            return KeyboardViewController.topRowSymbolAlternates[id]
        }
        return KeyboardViewController.topRowDigitAlternates[id]
    }

    // MARK: - Build keys

    private func rebuildKeys() {
        hideAllCallouts()
        stopDeleteRepeat()
        keyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        allKeys.removeAll()
        shiftKey = nil
        spaceKey = nil

        let specs = rows(for: page)
        renderedRowCount = specs.count

        for rowSpecs in specs {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 0
            row.distribution = .fill
            row.alignment = .fill

            let total = rowSpecs.reduce(CGFloat(0)) { $0 + $1.weight }
            for spec in rowSpecs {
                let item: UIView = spec.isSpacer ? UIView() : makeKey(spec)
                row.addArrangedSubview(item)
                let widthConstraint = item.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: spec.weight / total)
                widthConstraint.priority = UILayoutPriority(999)
                widthConstraint.isActive = true
            }
            keyStack.addArrangedSubview(row)
        }

        updateShiftUI()
        updateSpaceLabel()
        updateHeight()
    }

    private func makeKey(_ spec: KeySpec) -> KeyButton {
        let key = KeyButton(id: spec.id, kind: spec.kind)
        key.applyTheme(theme)

        if let symbol = spec.symbol {
            key.setSymbol(symbol)
        } else {
            switch spec.kind {
            case .letter:
                key.setKeyTitle(displayLetter(spec.id))
            default:
                key.setKeyTitle(spec.title ?? spec.id)
            }
        }

        key.emphasized = (spec.id == "return" && spec.title != nil)

        if spec.kind == .letter && page == .letters {
            if let alt = alternate(for: spec.id) {
                key.alternate = alt
                if !settings.hidePopupKeys { key.setHint(alt) }
            }
        }

        key.addTarget(self, action: #selector(keyTouchDown(_:)), for: .touchDown)
        key.addTarget(self, action: #selector(keyTouchEnd(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        key.addTarget(self, action: #selector(keyTapped(_:)), for: .touchUpInside)

        allKeys.append(key)

        if spec.id == "shift" {
            shiftKey = key
        } else if spec.id == "space" {
            spaceKey = key
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handleSpacePan(_:)))
            key.addGestureRecognizer(pan)
        }
        return key
    }

    private func displayLetter(_ id: String) -> String {
        return shiftState == .off ? id : id.uppercased()
    }

    // MARK: - Callout (key preview)

    private func showCallout(for key: KeyButton, text: String?) {
        guard settings.showKeyPreview, !settings.hidePopupKeys else { return }
        guard let text = text, !text.isEmpty else { return }
        let callout = key.callout ?? KeyCalloutView()
        key.callout = callout
        callout.configure(text: text, theme: theme)
        let faceRect = key.convert(key.face.frame, to: view)
        callout.present(above: faceRect, in: view)
    }

    private func hideAllCallouts() {
        for key in allKeys {
            key.longPressTimer?.invalidate()
            key.longPressTimer = nil
            key.callout?.removeFromSuperview()
        }
    }

    // MARK: - Key touch handling

    @objc private func keyTouchDown(_ sender: KeyButton) {
        sender.longPressFired = false
        // শব্দ ফেরত আনার (Last Word Buffer) সময় কী ইনপুট আটকে রাখা হয়
        if isRestoringWord { return }

        switch sender.kind {
        case .letter, .symbol, .space:
            HapticManager.shared.keyTap()
        case .function, .action:
            HapticManager.shared.specialTap()
        }

        if sender.kind == .letter || sender.kind == .symbol {
            showCallout(for: sender, text: sender.displayText)
        }

        if sender.keyID == "delete" {
            deleteDown()
        } else if sender.alternate != nil {
            startLongPress(for: sender)
        }
    }

    @objc private func keyTouchEnd(_ sender: KeyButton) {
        sender.longPressTimer?.invalidate()
        sender.longPressTimer = nil
        sender.callout?.removeFromSuperview()
        if sender.keyID == "delete" { stopDeleteRepeat() }
    }

    @objc private func keyTapped(_ sender: KeyButton) {
        if isRestoringWord { return }
        if sender.longPressFired {
            sender.longPressFired = false
            return
        }

        switch sender.keyID {
        case "shift": handleShiftTap()
        case "delete": break
        case "123": switchPage(.numbers)
        case "#+=": switchPage(.symbols)
        case "ABC": switchPage(.letters)
        case "emoji": showPanel(.emoji)
        case "lang": toggleLanguage()
        case "return": handleReturn()
        case "space": handleSpace()
        default:
            switch sender.kind {
            case .letter: handleLetter(sender.keyID)
            case .symbol: handleSymbol(sender.keyID)
            default: break
            }
        }
    }

    // MARK: - Long press (কী লং-প্রেস ডিলে সেটিং অনুযায়ী)

    private func startLongPress(for key: KeyButton) {
        key.longPressTimer?.invalidate()
        key.longPressTimer = Timer.scheduledTimer(withTimeInterval: settings.longPressDelay, repeats: false) { [weak self, weak key] _ in
            guard let self = self, let key = key, let alt = key.alternate else { return }
            key.longPressFired = true
            self.showCallout(for: key, text: alt)
            HapticManager.shared.specialTap()
            self.insertAlternate(alt)
        }
    }

    private func insertAlternate(_ text: String) {
        lastCommit = nil
        if isBanglaMode { commitBuffer() } else { finishEnglishWord() }
        textDocumentProxy.insertText(text)
        afterTextChange()
    }

    // MARK: - Typing

    private func handleLetter(_ id: String) {
        let typed = (shiftState == .off) ? id : id.uppercased()
        if shiftState == .once {
            shiftState = .off
            updateShiftUI()
        }
        lastCommit = nil

        if isBanglaMode {
            // Avro: বাংলা মোডে অক্ষর বাফারে জমা হয়, স্পেস/সাজেশনে কনভার্ট হয়ে বসে
            currentBuffer += typed
            refreshSuggestions()
        } else {
            textDocumentProxy.insertText(typed)
            afterTextChange()
        }
    }

    private func handleSymbol(_ id: String) {
        lastCommit = nil
        if isBanglaMode { commitBuffer() } else { finishEnglishWord() }
        textDocumentProxy.insertText(id)
        afterTextChange()
    }

    private func handleSpace() {
        let now = Date()
        if isBanglaMode && !currentBuffer.isEmpty {
            let raw = currentBuffer
            let converted = commitBuffer()
            textDocumentProxy.insertText(" ")
            // Last Word Buffer: ব্যাকস্পেসে ফেরত আনার জন্য আসল raw স্ট্রিং মনে রাখা
            if let converted = converted {
                lastCommit = LastCommit(raw: raw, converted: converted, trailing: " ", language: .bangla)
            }
        } else {
            lastCommit = nil
            if !isBanglaMode { finishEnglishWord() }
            if now.timeIntervalSince(lastSpaceTap) < 0.4 && shouldConvertDoubleSpace() {
                textDocumentProxy.deleteBackward()
                textDocumentProxy.insertText(isBanglaMode ? "।" : ".")
                textDocumentProxy.insertText(" ")
            } else {
                textDocumentProxy.insertText(" ")
            }
        }
        lastSpaceTap = now
        afterTextChange()
    }

    private func shouldConvertDoubleSpace() -> Bool {
        guard context == .standard else { return false }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let chars = Array(before)
        guard chars.count >= 2, chars[chars.count - 1] == " " else { return false }
        let previous = chars[chars.count - 2]
        return !previous.isWhitespace && !previous.isPunctuation
    }

    private func handleReturn() {
        lastCommit = nil
        if isBanglaMode { commitBuffer() } else { finishEnglishWord() }
        textDocumentProxy.insertText("\n")
        afterTextChange()
    }

    private func handleShiftTap() {
        let now = Date()
        let isDoubleTap = now.timeIntervalSince(lastShiftTap) < 0.35
        lastShiftTap = now
        switch shiftState {
        case .off: shiftState = .once
        case .once: shiftState = isDoubleTap ? .caps : .off
        case .caps: shiftState = .off
        }
        updateShiftUI()
    }

    // MARK: - Delete (কুইক ব্যাকস্পেস সেটিং অনুযায়ী)

    private func deleteDown() {
        stopDeleteRepeat()
        // কমিটের ঠিক পরে ব্যাকস্পেস: বাংলা শব্দ মুছে raw ফেরত আনে; এ ক্ষেত্রে হোল্ড-টু-রিপিট শুরু হয় না
        if tryRestoreLastWord() { return }

        performDelete(wholeWord: false)
        deleteHoldTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            let wordMode = self.settings.quickBackspace
            let interval: TimeInterval = wordMode ? 0.22 : 0.07
            self.deleteRepeatTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                self?.performDelete(wholeWord: wordMode)
            }
        }
    }

    private func stopDeleteRepeat() {
        deleteHoldTimer?.invalidate()
        deleteHoldTimer = nil
        deleteRepeatTimer?.invalidate()
        deleteRepeatTimer = nil
    }

    private func performDelete(wholeWord: Bool) {
        if isBanglaMode && !currentBuffer.isEmpty {
            if wholeWord {
                currentBuffer = ""
            } else {
                currentBuffer.removeLast()
            }
            refreshSuggestions()
            return
        }
        lastCommit = nil
        if wholeWord {
            deleteWordBackward()
        } else {
            textDocumentProxy.deleteBackward()
        }
        afterTextChange()
    }

    /// শেষের ফাঁকাগুলো + শেষ শব্দটি মোছে
    private func deleteWordBackward() {
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        guard !before.isEmpty else {
            textDocumentProxy.deleteBackward()
            return
        }
        var count = 0
        var seenWord = false
        for character in before.reversed() {
            if character.isWhitespace {
                if seenWord { break }
                count += 1
            } else {
                seenWord = true
                count += 1
            }
        }
        for _ in 0..<max(count, 1) {
            textDocumentProxy.deleteBackward()
        }
    }

    // MARK: - Last Word Buffer (কমিটের পর ব্যাকস্পেসে raw ফেরত আনা)

    /// শর্ত মিললে শেষ কমিট হওয়া বাংলা শব্দ (+ শেষের স্পেস) মুছে raw স্ট্রিং বাফারে ফেরত আনা শুরু করে।
    /// শুরু হলে true ফেরত দেয় (তখন সাধারণ ব্যাকস্পেস চালানো হয় না)।
    private func tryRestoreLastWord() -> Bool {
        guard isBanglaMode, currentBuffer.isEmpty, !isRestoringWord, panel == .keys, let last = lastCommit else {
            return false
        }
        let suffix = last.converted + last.trailing
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        // কার্সারের আগের টেক্সট সত্যিই কমিট হওয়া শব্দ + স্পেস দিয়ে শেষ হচ্ছে কি না যাচাই
        guard before.hasSuffix(suffix) else {
            lastCommit = nil
            return false
        }
        let target = String(before.dropLast(suffix.count))
        isRestoringWord = true
        let budget = suffix.unicodeScalars.count + 6
        continueRestore(last, target: target, previous: nil, attemptsLeft: budget)
        return true
    }

    /// বাংলা অক্ষরগুচ্ছ একসাথে মুছতে পারে, তাই প্রতি ধাপে context দেখে মোছা হয় (প্রতি ধাপে ~15ms অপেক্ষা)
    private func continueRestore(_ last: LastCommit, target: String, previous: String?, attemptsLeft: Int) {
        let current = textDocumentProxy.documentContextBeforeInput ?? ""

        if current == target {
            finishRestore(last)
            return
        }

        if attemptsLeft <= 0 {
            // নিরাপত্তা: আটকে গেলে থামি, বাফার ফেরত আনি না
            isRestoringWord = false
            lastCommit = nil
            return
        }

        if current.hasPrefix(target) {
            // context এখনো আপডেট হয়নি (আগের ধাপের মতোই) — আবার না মুছে অপেক্ষা
            if let previous = previous, previous == current {
                scheduleRestore(last, target: target, previous: current, attemptsLeft: attemptsLeft - 1)
                return
            }
            textDocumentProxy.deleteBackward()
            scheduleRestore(last, target: target, previous: current, attemptsLeft: attemptsLeft - 1)
            return
        }

        if target.hasPrefix(current) {
            // একটু বেশি মুছে গেছে — ঘাটতি অংশ ফেরত বসাই
            textDocumentProxy.insertText(String(target.dropFirst(current.count)))
            finishRestore(last)
            return
        }

        // অপ্রত্যাশিত অবস্থা (টেক্সট বদলে গেছে): থামি
        isRestoringWord = false
        lastCommit = nil
    }

    private func scheduleRestore(_ last: LastCommit, target: String, previous: String, attemptsLeft: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.015) { [weak self] in
            self?.continueRestore(last, target: target, previous: previous, attemptsLeft: attemptsLeft)
        }
    }

    private func finishRestore(_ last: LastCommit) {
        isRestoringWord = false
        lastCommit = nil
        currentBuffer = last.raw
        learnedWords.forget(word: last.converted, language: last.language)
        refreshSuggestions()
    }

    // MARK: - Space trackpad

    @objc private func handleSpacePan(_ gesture: UIPanGestureRecognizer) {
        switch gesture.state {
        case .began:
            commitBuffer()
            spaceAccumulator = 0
            setTrackpadMode(true)
            HapticManager.shared.selectionTap()
        case .changed:
            let dx = gesture.translation(in: view).x
            gesture.setTranslation(.zero, in: view)
            spaceAccumulator += dx
            let step: CGFloat = 9
            while abs(spaceAccumulator) >= step {
                let direction = spaceAccumulator > 0 ? 1 : -1
                textDocumentProxy.adjustTextPosition(byCharacterOffset: direction)
                spaceAccumulator -= CGFloat(direction) * step
                HapticManager.shared.selectionTap()
            }
        case .ended, .cancelled, .failed:
            setTrackpadMode(false)
            afterTextChange()
        default:
            break
        }
    }

    private func setTrackpadMode(_ on: Bool) {
        for key in allKeys where key.kind != .space {
            key.setLabelsDimmed(on)
        }
    }

    // MARK: - Buffer / words

    @discardableResult
    private func commitBuffer() -> String? {
        guard !currentBuffer.isEmpty else { return nil }
        let raw = currentBuffer
        currentBuffer = ""
        // AvroConverter: Banglish অভিধান -> Avro ইঞ্জিন -> অবৈধ যুক্তাক্ষর ঠিক
        let converted = converter.convertWord(raw)
        textDocumentProxy.insertText(converted)
        learnedWords.record(word: converted, language: .bangla)
        suggestionBar.clear()
        return converted
    }

    /// English মোডে কার্সারের ঠিক আগের অসম্পূর্ণ শব্দ (শুধু ASCII অক্ষর/')
    private func currentEnglishPrefix() -> String {
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        var chars: [Character] = []
        for character in before.reversed() {
            if character.isASCII && (character.isLetter || character == "'") {
                chars.append(character)
            } else {
                break
            }
        }
        return String(chars.reversed())
    }

    private func finishEnglishWord() {
        let prefix = currentEnglishPrefix()
        if prefix.count > 1 {
            learnedWords.record(word: prefix, language: .english)
        }
    }

    private func insertSuggestedWord(_ word: String, replacing prefix: String, language: BanglaPhoneticEngine.Language) {
        for _ in 0..<prefix.count {
            textDocumentProxy.deleteBackward()
        }
        textDocumentProxy.insertText(word + " ")
        learnedWords.record(word: word, language: language)
    }

    private func afterTextChange() {
        DispatchQueue.main.async { [weak self] in
            self?.updateAutoShift()
            self?.refreshSuggestions()
        }
    }

    // MARK: - Suggestions

    private func refreshSuggestions() {
        nonInsertable.removeAll()
        aiOutputs.removeAll()

        if isBanglaMode {
            guard !currentBuffer.isEmpty else {
                suggestionBar.clear()
                return
            }
            let raw = currentBuffer
            let converted = converter.convertWord(raw)
            var list: [String] = [converted]
            list += converter.dictionarySuggestions(for: raw, limit: 3)
            list += learnedWords.suggestions(for: converted, language: .bangla)
            var shown = unique(list, limit: 4)
            if !shown.contains(raw) { shown.append(raw) }
            suggestionBar.update(suggestions: shown)
        } else {
            let prefix = currentEnglishPrefix()
            guard !prefix.isEmpty else {
                suggestionBar.clear()
                return
            }
            var list: [String] = [prefix]
            list += learnedWords.suggestions(for: prefix, language: .english)
            suggestionBar.update(suggestions: unique(list, limit: 4))
        }
    }

    private func unique(_ items: [String], limit: Int) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for item in items where !item.isEmpty && !seen.contains(item) {
            seen.insert(item)
            result.append(item)
            if result.count == limit { break }
        }
        return result
    }

    // MARK: - Shift / auto-capitalization

    private func updateShiftUI() {
        for key in allKeys where key.kind == .letter {
            key.setKeyTitle(displayLetter(key.keyID))
        }
        guard let key = shiftKey else { return }
        switch shiftState {
        case .off:
            key.setSymbol("shift")
            key.isOn = false
        case .once:
            key.setSymbol("shift.fill")
            key.isOn = true
        case .caps:
            key.setSymbol("capslock.fill")
            key.isOn = true
        }
    }

    private func updateSpaceLabel() {
        spaceKey?.setKeyTitle(isBanglaMode ? "বাংলা (Avro)" : "English")
    }

    /// "অটো ক্যাপিটালাইজেশন" সেটিং বন্ধ থাকলে, অথবা বাংলা (Avro কেস-সম্বদ্ধ) মোডে এটা কাজ করে না
    private func updateAutoShift() {
        guard settings.autoCapitalization, page == .letters, !isBanglaMode, shiftState == .off else { return }

        let proxy = textDocumentProxy
        let before = proxy.documentContextBeforeInput ?? ""
        var shouldShift = false

        switch proxy.autocapitalizationType ?? UITextAutocapitalizationType.none {
        case .allCharacters:
            shouldShift = true
        case .words:
            shouldShift = before.isEmpty || (before.last?.isWhitespace ?? false)
        case .sentences:
            shouldShift = isSentenceStart(before)
        case .none:
            shouldShift = false
        @unknown default:
            shouldShift = false
        }

        if shouldShift {
            shiftState = .once
            updateShiftUI()
        }
    }

    private func isSentenceStart(_ text: String) -> Bool {
        if text.isEmpty { return true }
        guard let last = text.last, last.isWhitespace else { return false }
        if last == "\n" { return true }
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard let end = trimmed.last else { return true }
        return end == "\n" || ".!?".contains(end)
    }

    // MARK: - Page / language / panels

    private func switchPage(_ newPage: Page) {
        commitBuffer()
        page = newPage
        rebuildKeys()
        afterTextChange()
    }

    private func toggleLanguage() {
        commitBuffer()
        lastCommit = nil
        isBanglaMode.toggle()
        if isBanglaMode { shiftState = .off }
        rebuildKeys()
        afterTextChange()
    }

    private func showPanel(_ newPanel: Panel) {
        commitBuffer()
        panel = newPanel
        clipboardBar.isHidden = true

        keyStack.isHidden = (newPanel != .keys)
        emojiPanel.isHidden = (newPanel != .emoji)
        gifPanel.isHidden = (newPanel != .gif)
        stickerPanel.isHidden = (newPanel != .sticker)
        settingsPanel.isHidden = (newPanel != .settings)

        switch newPanel {
        case .gif:
            gifPanel.panelWillShow()
        case .sticker:
            stickerPanel.reloadStickers()
        case .settings:
            settingsPanel.reloadValues()
        default:
            break
        }
        updateHeight()
    }

    private func togglePanel(_ target: Panel) {
        showPanel(panel == target ? .keys : target)
    }

    // MARK: - Toast

    private func showToast(_ message: String) {
        toastLabel?.removeFromSuperview()

        let label = UILabel()
        label.text = "  \(message)  "
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .white
        label.backgroundColor = UIColor.black.withAlphaComponent(0.78)
        label.layer.cornerRadius = 10
        label.layer.masksToBounds = true
        label.numberOfLines = 2
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.topAnchor.constraint(equalTo: topStack.bottomAnchor, constant: 8),
            label.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -24)
        ])
        toastLabel = label

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak label] in
            label?.removeFromSuperview()
        }
    }

    // MARK: - Host app

    /// কিবোর্ড এক্সটেনশন থেকে সরাসরি অ্যাপ খোলার সর্বোত্তম চেষ্টা (responder chain)।
    /// iOS-এর বিভিন্ন ভার্সনে এটা কাজ নাও করতে পারে, তাই কলারে টোস্টে বলা হয়।
    private func openHostApp(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }

        typealias OpenFunction = @convention(c) (AnyObject, Selector, URL, [UIApplication.OpenExternalURLOptionsKey: Any], ((Bool) -> Void)?) -> Void
        let selector = NSSelectorFromString("openURL:options:completionHandler:")

        var responder: UIResponder? = self
        while let current = responder {
            if current is UIApplication, current.responds(to: selector) {
                if let implementation = current.method(for: selector) {
                    let function = unsafeBitCast(implementation, to: OpenFunction.self)
                    function(current, selector, url, [:], nil)
                    return
                }
            }
            responder = current.next
        }
        extensionContext?.open(url, completionHandler: nil)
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

    func toolbarDidTapEmoji() { togglePanel(.emoji) }
    func toolbarDidTapGIF() { togglePanel(.gif) }
    func toolbarDidTapSticker() { togglePanel(.sticker) }

    func toolbarDidTapClipboard() {
        if panel != .keys { showPanel(.keys) }

        if clipboardBar.isHidden {
            clipboard.refreshFromPasteboard()
            let pinned = KeyboardSettings.pinnedTexts.map { pinPrefix + $0 }
            clipboardBar.reload(with: pinned + clipboard.items)
            clipboardBar.isHidden = false
        } else {
            clipboardBar.isHidden = true
        }
        updateHeight()
    }

    func toolbarDidTapAI() {
        let source: String
        if !currentBuffer.isEmpty {
            source = currentBuffer
        } else {
            source = textDocumentProxy.documentContextBeforeInput ?? ""
        }
        guard !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        if panel != .keys { showPanel(.keys) }
        suggestionBar.showLoading()

        aiService.rewrite(text: source) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.suggestionBar.hideLoading()
                switch result {
                case .success(let output):
                    self.aiOutputs = [output]
                    self.suggestionBar.update(suggestions: [output])
                    HapticManager.shared.success()
                case .failure(let error):
                    let message = "⚠️ AI: \(error.localizedDescription)"
                    self.nonInsertable = [message]
                    self.suggestionBar.update(suggestions: [message])
                    HapticManager.shared.error()
                }
            }
        }
    }

    /// ⚙️ — অ্যাপ নয়, কিবোর্ডের ভেতরেই সেটিংস প্যানেল খোলে/বন্ধ করে
    func toolbarDidTapSettings() {
        if !clipboardBar.isHidden {
            clipboardBar.isHidden = true
        }
        togglePanel(.settings)
    }

    func toolbarDidTapVoice() {
        openHostApp("sweetkey://voice")
        showToast("Sweetkey অ্যাপ না খুললে নিজে খুলে Voice Input চালু করুন")
    }
}

// MARK: - Settings Panel Delegate

extension KeyboardViewController: SettingsPanelDelegate {

    func settingsPanelDidSelectTheme(_ id: String) {
        ThemeManager.shared.currentThemeID = id
        theme = ThemeManager.shared.currentTheme
        applyTheme()
        HapticManager.shared.selectionTap()
    }

    func settingsPanelDidToggleHaptics(_ enabled: Bool) {
        ThemeManager.shared.hapticsEnabled = enabled
        settings = KeyboardSettings.snapshot()
        if enabled { HapticManager.shared.selectionTap() }
    }

    func settingsPanelDidRequestClose() {
        showPanel(.keys)
    }
}

// MARK: - Suggestion Bar Delegate

extension KeyboardViewController: SuggestionBarDelegate {

    func suggestionBarDidSelect(_ suggestion: String) {
        if isRestoringWord { return }
        if nonInsertable.contains(suggestion) {
            nonInsertable.removeAll()
            refreshSuggestions()
            return
        }
        HapticManager.shared.keyTap()

        // AI-এর উত্তর: কিছু মোছা ছাড়া কার্সারে বসাবে
        if aiOutputs.contains(suggestion) {
            aiOutputs.removeAll()
            currentBuffer = ""
            lastCommit = nil
            textDocumentProxy.insertText(suggestion)
            afterTextChange()
            return
        }

        if isBanglaMode {
            let raw = currentBuffer
            currentBuffer = ""
            let language: BanglaPhoneticEngine.Language = (!raw.isEmpty && suggestion == raw) ? .english : .bangla
            insertSuggestedWord(suggestion, replacing: "", language: language)
            // Last Word Buffer: সাজেশন বাছাইয়ের পরও raw মনে রাখা
            if !raw.isEmpty {
                lastCommit = LastCommit(raw: raw, converted: suggestion, trailing: " ", language: language)
            } else {
                lastCommit = nil
            }
        } else {
            lastCommit = nil
            insertSuggestedWord(suggestion, replacing: currentEnglishPrefix(), language: .english)
        }
        afterTextChange()
    }
}

// MARK: - Panel Delegates

extension KeyboardViewController: EmojiPanelDelegate {
    func emojiPanelDidSelect(_ emoji: String) { textDocumentProxy.insertText(emoji) }
    func emojiPanelDidRequestBackspace() { textDocumentProxy.deleteBackward() }
    func emojiPanelDidRequestSwitchToABC() { showPanel(.keys) }
    func emojiPanelDidRequestSpace() { textDocumentProxy.insertText(" ") }
}

extension KeyboardViewController: GIFPanelDelegate {

    func gifPanelDidSelect(data: Data, url: String) {
        UIPasteboard.general.setData(data, forPasteboardType: "com.compuserve.gif")
        showPanel(.keys)
        showToast("GIF কপি হয়েছে — টেক্সট বক্সে Paste করুন")
    }

    func gifPanelDidRequestSwitchToABC() { showPanel(.keys) }

    func gifPanelRequestQueryText() -> String {
        if isBanglaMode && !currentBuffer.isEmpty { return currentBuffer }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        return String(before.suffix(40)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func gifPanelDidReport(_ message: String) { showToast(message) }
}

extension KeyboardViewController: StickerPanelDelegate {

    func stickerPanelDidSelect(image: UIImage) {
        if let png = image.pngData() {
            UIPasteboard.general.setData(png, forPasteboardType: "public.png")
        } else {
            UIPasteboard.general.image = image
        }
        showPanel(.keys)
        showToast("স্টিকার কপি হয়েছে — টেক্সট বক্সে Paste করুন")
    }

    func stickerPanelDidRequestSwitchToABC() { showPanel(.keys) }
}

extension KeyboardViewController: ClipboardHistoryBarDelegate {

    func clipboardBarDidSelect(_ text: String) {
        let output = text.hasPrefix(pinPrefix) ? String(text.dropFirst(pinPrefix.count)) : text
        lastCommit = nil
        if isBanglaMode { commitBuffer() }
        textDocumentProxy.insertText(output)
        clipboardBar.isHidden = true
        updateHeight()
        HapticManager.shared.success()
        afterTextChange()
    }

    func clipboardBarDidRequestClear() {
        clipboard.clear()
        let pinned = KeyboardSettings.pinnedTexts.map { pinPrefix + $0 }
        clipboardBar.reload(with: pinned)
    }
}
