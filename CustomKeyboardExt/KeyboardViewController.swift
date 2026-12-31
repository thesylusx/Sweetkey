import UIKit

/// মূল ক্লাস: সার্ভিস, স্টেট, ভিউ, lifecycle ও UI সেটআপ।
/// বাকি অংশ extension ফাইলে (৪ ডিসেম্বর ২০২৬-এ ভাগ করা — টুলের ফাইল-আকারের সীমা এড়াতে):
/// - KeyboardLayoutExt.swift — কী-র সারি, কী বানানো, callout, কী-টাচ, শিফট UI
/// - KeyboardTypingExt.swift — টাইপিং, ডিলিট, স্পেস ট্র্যাকপ্যাড, বাফার, অটো-শিফট
/// - KeyboardPanelExt.swift — সাজেশন, প্যানেল, টোস্ট, ভয়েস, সব delegate
/// সদস্যগুলো `private` নয় (internal), কারণ extension অন্য ফাইলে থাকে।
final class KeyboardViewController: UIInputViewController {

    // MARK: - Services

    let converter = AvroConverter()
    let learnedWords = LearnedWordsManager()
    let aiService = AIService()
    let clipboard = ClipboardManager()

    // MARK: - Types

    enum Page { case letters, numbers, symbols, dialPad }
    enum ShiftState { case off, once, caps }
    enum Panel { case keys, emoji, gif, sticker, settings }

    struct KeySpec {
        var id: String
        var title: String? = nil
        var symbol: String? = nil
        var weight: CGFloat = 1
        var kind: KeyButton.Kind = .letter
        var isSpacer = false
    }

    // MARK: - Config

    let pinPrefix = "📌 "
    let toolbarHeight: CGFloat = 36
    let suggestionHeight: CGFloat = 38
    let clipboardHeight: CGFloat = 40
    let bottomInset: CGFloat = 4

    /// শেষ বেছে নেওয়া ভাষা (true = বাংলা) কিবোর্ডের লোকাল স্টোরেজে এই কী-তে থাকে
    static let languageKey = "sweetkey.lastLanguageIsBangla"

    // MARK: - State

    var settings = KeyboardSettings.snapshot()
    var theme: KeyboardTheme = ThemeManager.shared.currentTheme
    var page: Page = .letters
    var shiftState: ShiftState = .off
    var panel: Panel = .keys
    /// false হলে ইমেইল/URL ফিল্ডের জোর করা ইংরেজি মোড সেভ হয় না (ইউজারের পছন্দ অক্ষত থাকে)
    var persistLanguage = true
    var isBanglaMode = true {
        didSet {
            guard persistLanguage else { return }
            KeyboardSettings.defaults.set(isBanglaMode, forKey: Self.languageKey)
        }
    }
    var currentBuffer = ""
    var context: KeyboardContextType = .standard
    var isDecimalPad = false
    var contextSignature = ""
    var hasSetupContext = false
    var renderedRowCount = 4
    var lastShiftTap = Date.distantPast
    var lastSpaceTap = Date.distantPast
    var nonInsertable = Set<String>()
    var aiOutputs = Set<String>()
    /// learnedWords.load() অপ্রয়োজনীয় JSON reload এড়াতে শেষ লোডের সময়
    var lastLearnedWordsLoad: Date = .distantPast
    /// stale skeleton suggestion ফলাফল ফেলে দিতে প্রজন্ম-কাউন্টার
    var skeletonSuggestionGeneration: Int = 0
    /// বাংলা অটো-কারেক্ট সত্যিই শব্দ বদলালে (original = Avro-র ফল, corrected = সংশোধিত) — পরের ব্যাকস্পেসে ফেরাতে
    var lastBanglaCorrection: (original: String, corrected: String)?
    var deleteHoldTimer: Timer?
    var deleteRepeatTimer: Timer?
    var spaceAccumulator: CGFloat = 0
    var allKeys: [KeyButton] = []
    weak var shiftKey: KeyButton?
    weak var spaceKey: KeyButton?
    var heightConstraint: NSLayoutConstraint?
    weak var toastLabel: UILabel?

    // MARK: - Views

    /// গ্লাস ইফেক্ট: সবার পেছনে ব্লার (view-এর নিজের রং `.clear`)
    let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
    let toolbar = KeyboardToolbar()
    let suggestionBar = SuggestionBar()
    let clipboardBar = ClipboardHistoryBar()
    let topStack = UIStackView()
    let keyStack = UIStackView()
    let emojiPanel = EmojiPanel()
    let gifPanel = GIFPanel()
    let stickerPanel = StickerPanel()
    let settingsPanel = SettingsPanel()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        inputView?.backgroundColor = .clear
        learnedWords.load()
        lastLearnedWordsLoad = Date()
        AvroConverter.isLearnedWord = { [weak self] word in
            self?.learnedWords.contains(word) ?? false
        }
        // শেষ বেছে নেওয়া ভাষা ফিরিয়ে আনা (কী না থাকলে ডিফল্ট বাংলা)
        if KeyboardSettings.defaults.object(forKey: Self.languageKey) != nil {
            isBanglaMode = KeyboardSettings.defaults.bool(forKey: Self.languageKey)
        }
        setupUI()
        applyTheme()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        KeyboardSettings.touchHeartbeat()
        // স্বাভাবিক appear-এ বারবার JSON reload এড়ানো; ডেটা সত্যিই বদলালে (reset notification) load হয়
        if Date().timeIntervalSince(lastLearnedWordsLoad) > 2.0 {
            learnedWords.load()
            lastLearnedWordsLoad = Date()
        }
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
        // English মোড: হোস্টের টেক্সট বদলের পর (documentContextBeforeInput তখন হালনাগাদ) সাজেশন রিফ্রেশ।
        // শুধু টাইপের পরের async রিফ্রেশে প্রক্সি পুরোনো থাকলে সাজেশন আসত না। AI উত্তর/ত্রুটি বারে থাকলে মোছা হয় না।
        if !isBanglaMode, panel == .keys, aiOutputs.isEmpty, nonInsertable.isEmpty {
            refreshSuggestions()
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateHeight()
    }

    // MARK: - UI Setup

    func setupUI() {
        toolbar.delegate = self
        suggestionBar.delegate = self
        clipboardBar.delegate = self
        emojiPanel.delegate = self
        gifPanel.delegate = self
        stickerPanel.delegate = self
        settingsPanel.delegate = self
        toolbar.setEmojiButtonHidden(settings.hideEmojiButton)

        // গ্লাস ব্লার: সবার নিচে, টাচ বন্ধ
        blurView.translatesAutoresizingMaskIntoConstraints = false
        blurView.isUserInteractionEnabled = false
        view.insertSubview(blurView, at: 0)
        NSLayoutConstraint.activate([
            blurView.topAnchor.constraint(equalTo: view.topAnchor),
            blurView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            blurView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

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

    func applyTheme() {
        // গ্লাস: view নিজে স্বচ্ছ থাকে; থিমের রং ব্লারের ওপর হালকা tint হয়ে বসে (সলিড রঙে ঢাকে না)
        view.backgroundColor = .clear
        inputView?.backgroundColor = .clear
        blurView.contentView.backgroundColor = theme.background.withAlphaComponent(0.45)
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
    func reloadSettings() {
        // স্পেসে অটো-কারেক্ট: ডিফল্ট বন্ধ (কী না থাকলে false); ⚙️ প্যানেলের টগল এটা লেখে
        AvroConverter.autoCorrectEnabled = KeyboardSettings.defaults.bool(forKey: KeyboardSettings.Key.autoCorrect.rawValue)

        let newSettings = KeyboardSettings.snapshot()
        let newTheme = ThemeManager.shared.currentTheme
        let layoutChanged = newSettings.showNumberRow != settings.showNumberRow
            || newSettings.hideEmojiButton != settings.hideEmojiButton
            || newSettings.hidePopupKeys != settings.hidePopupKeys
            || newSettings.fontScale != settings.fontScale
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
    func syncContext() {
        let proxy = textDocumentProxy
        let newContext = KeyboardContextDetector.detect(from: proxy)
        let returnRaw = proxy.returnKeyType?.rawValue ?? -1
        let typeRaw = proxy.keyboardType?.rawValue ?? -1
        let signature = "\(newContext)-\(returnRaw)-\(typeRaw)"
        guard signature != contextSignature else { return }
        contextSignature = signature
        isDecimalPad = (proxy.keyboardType == .decimalPad)

        if !hasSetupContext || newContext != context {
            let oldContext = context
            hasSetupContext = true
            context = newContext
            currentBuffer = ""
            switch newContext {
            case .numberOnly, .phoneNumber:
                page = .dialPad
            case .email, .url:
                // জোর করা ইংরেজি: ইউজারের সেভ করা পছন্দ বদলায় না
                persistLanguage = false
                isBanglaMode = false
                persistLanguage = true
                page = .letters
            default:
                if page == .dialPad { page = .letters }
                // ইমেইল/URL ফিল্ড থেকে সাধারণ ফিল্ডে ফিরলে সেভ করা ভাষা ফিরিয়ে আনা
                if oldContext == .email || oldContext == .url,
                   KeyboardSettings.defaults.object(forKey: Self.languageKey) != nil {
                    isBanglaMode = KeyboardSettings.defaults.bool(forKey: Self.languageKey)
                }
            }
            refreshSuggestions()
        }
        rebuildKeys()
    }

    // MARK: - Height

    var baseRowHeight: CGFloat {
        return traitCollection.verticalSizeClass == .compact ? 38 : 50
    }

    var rowHeight: CGFloat {
        return baseRowHeight * CGFloat(settings.heightScale)
    }

    func updateHeight() {
        let top = toolbarHeight + suggestionHeight + (clipboardBar.isHidden ? 0 : clipboardHeight)
        var total = top + rowHeight * CGFloat(renderedRowCount) + bottomInset
        if panel != .keys { total = max(total, 310) }
        heightConstraint?.constant = total
    }
}
