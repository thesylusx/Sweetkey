import UIKit

// MARK: - সাজেশন, পেজ/ভাষা/প্যানেল, টোস্ট, হোস্ট অ্যাপ/ভয়েস, সব delegate
// (KeyboardViewController.swift থেকে ৪ ডিসেম্বর ২০২৬-এ আলাদা করা; কোড অপরিবর্তিত, শুধু `private` সরানো)

extension KeyboardViewController {

    // MARK: - Suggestions

    /// কঙ্কাল-ইনডেক্স (BanglishSkeletonIndex) একবারই ব্যাকগ্রাউন্ডে আগেভাগে তৈরি হয় (শুধু main thread থেকে পড়া/লেখা)
    static var skeletonWarmed = false

    func refreshSuggestions() {
        nonInsertable.removeAll()
        aiOutputs.removeAll()

        if !KeyboardViewController.skeletonWarmed {
            KeyboardViewController.skeletonWarmed = true
            BanglishSkeletonIndex.preload()
        }

        if isBanglaMode {
            guard !currentBuffer.isEmpty else {
                showNextWordPredictions()
                return
            }
            let raw = currentBuffer
            let folded = BanglaPhoneticEngine.foldCase(raw)
            let converted = converter.convertWord(folded)
            let dictionaryList = converter.dictionarySuggestions(for: folded, limit: 3)
            let learnedList = learnedWords.suggestions(for: converted, language: .bangla)
            var shown = unique([converted] + dictionaryList + learnedList, limit: 4)
            if !shown.contains(raw) { shown.append(raw) }
            suggestionBar.update(suggestions: shown)
            refreshSkeletonSuggestions(raw: raw, converted: converted, dictionaryList: dictionaryList, learnedList: learnedList)
        } else {
            let prefix = currentEnglishPrefix()
            guard !prefix.isEmpty else {
                suggestionBar.clear()
                return
            }
            // টাইপ করা শব্দ + iOS UITextChecker-এর সম্পূর্ণ/সংশোধন (EnglishAssist.swift) + ইউজারের শেখা শব্দ
            var list: [String] = [prefix]
            list += englishSuggestions(for: prefix)
            list += learnedWords.suggestions(for: prefix, language: .english)
            suggestionBar.update(suggestions: unique(list, limit: 4))
        }
    }

    /// ভুল/এলোমেলো Banglish বানানের জন্য কঙ্কাল-ইনডেক্স (Step 2.2)। ব্যাকগ্রাউন্ডে খোঁজে (main thread ব্লক হয় না);
    /// ফল ফিরলে অবস্থা বদলে গেলে (নতুন অক্ষর, AI আউটপুট ইত্যাদি) আর দেখায় না।
    /// সেরা প্রার্থী (স্কোর < ০.৫) দ্বিতীয় জায়গায় ওঠে; বাকিরা Banglish-প্রিফিক্স সাজেশনের পরে।
    /// Step 2.4: অটো-কারেক্ট চালু + সাধারণ ফিল্ড হলে স্পেসে যে শব্দ বসবে (`convertWord`-এর সংশোধিত ফল), সেটাই
    /// প্রথম স্লটে দেখায় (কনভার্ট ফল ২য় স্লটে নামে) — প্রথম স্লট ও স্পেস-কমিটের অসঙ্গতি দূর।
    func refreshSkeletonSuggestions(raw: String, converted: String, dictionaryList: [String], learnedList: [String]) {
        guard raw.count >= 2, panel == .keys else { return }
        let generation = self.skeletonSuggestionGeneration &+ 1
        self.skeletonSuggestionGeneration = generation

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let found = BanglishSkeletonIndex.ranked(for: raw, limit: 3)
            guard !found.isEmpty else { return }
            DispatchQueue.main.async {
                guard let self = self,
                      self.skeletonSuggestionGeneration == generation,   // stale results ignored
                      self.isBanglaMode, self.currentBuffer == raw,
                      self.aiOutputs.isEmpty, self.nonInsertable.isEmpty else { return }
                let best = found.filter { $0.score < 0.5 }.prefix(1).map { $0.word }
                let rest = found.map { $0.word }
                var first = converted
                if AvroConverter.autoCorrectEnabled, self.context == .standard {
                    let corrected = self.converter.convertWord(BanglaPhoneticEngine.foldCase(raw), isStandardContext: true)
                    if !corrected.isEmpty { first = corrected }
                }
                var shown = self.unique([first, converted] + best + dictionaryList + rest + learnedList, limit: 4)
                if !shown.contains(raw) { shown.append(raw) }
                self.suggestionBar.update(suggestions: shown)
            }
        }
    }

    /// বাফার খালি (এইমাত্র স্পেস পড়েছে) হলে সাজেশন বারে পরের-শব্দ অনুমান দেখায়।
    /// ফাইল-স্ক্যান ব্যাকগ্রাউন্ডে চলে (main thread ব্লক হয় না); ফল ফিরলে অবস্থা বদলে গেলে (নতুন অক্ষর, অন্য শব্দ,
    /// AI আউটপুট) আর দেখানো হয় না। শুধু বাংলা মোড, সাধারণ টেক্সট ফিল্ড, কীবোর্ড প্যানেল খোলা থাকলে।
    func showNextWordPredictions() {
        suggestionBar.clear()
        guard isBanglaMode, panel == .keys, context == .standard,
              let word = lastBanglaWordBeforeSpace() else { return }

        let converter = self.converter
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let predictions = converter.getNextWordPredictions(for: word, limit: 3)
            DispatchQueue.main.async {
                guard let self = self, !predictions.isEmpty,
                      self.isBanglaMode, self.currentBuffer.isEmpty,
                      self.aiOutputs.isEmpty, self.nonInsertable.isEmpty,
                      self.lastBanglaWordBeforeSpace() == word else { return }
                self.suggestionBar.update(suggestions: predictions)
            }
        }
    }

    func unique(_ items: [String], limit: Int) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for item in items where !item.isEmpty && !seen.contains(item) {
            seen.insert(item)
            result.append(item)
            if result.count == limit { break }
        }
        return result
    }

    // MARK: - Page / language / panels

    func switchPage(_ newPage: Page) {
        commitBuffer()
        page = newPage
        rebuildKeys()
        afterTextChange()
    }

    func toggleLanguage() {
        commitBuffer()
        isBanglaMode.toggle()
        // বাংলা মোডে ঢুকলে শিফট সবসময় বন্ধ (ইংরেজি মোডের অটো-শিফট/caps সাথে আসতে পারে না)
        if isBanglaMode { shiftState = .off }
        rebuildKeys()
        afterTextChange()
    }

    func showPanel(_ newPanel: Panel) {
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

    func togglePanel(_ target: Panel) {
        showPanel(panel == target ? .keys : target)
    }

    // MARK: - Toast

    func showToast(_ message: String) {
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
    func openHostApp(_ urlString: String) {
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

    func checkPendingVoiceText() {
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

    /// AI: সাজেশন বারে দুটো অপশন (English অনুবাদ / Polish) — AIActions.swift
    func toolbarDidTapAI() {
        showAIActions()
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

    /// Keyboard Height / Font Size: মান KeyboardSettings-এ সেভ হয়ে গেছে; এখানে সাথে সাথে কিবোর্ডে প্রয়োগ হয়
    /// (উচ্চতা -> updateHeight, ফন্ট সাইজ বদলালে -> rebuildKeys; দুটোই reloadSettings-এর ভেতরে)
    func settingsPanelDidChangeLayout() {
        reloadSettings()
        HapticManager.shared.selectionTap()
    }

    func settingsPanelDidReport(_ message: String) {
        showToast(message)
    }

    func settingsPanelDidRequestClose() {
        showPanel(.keys)
    }
}

// MARK: - Suggestion Bar Delegate

extension KeyboardViewController: SuggestionBarDelegate {

    func suggestionBarDidSelect(_ suggestion: String) {
        // AI অপশন (English অনুবাদ / Polish) আগে — এগুলো nonInsertable-এও থাকে
        if handleAIActionSelection(suggestion) { return }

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
            textDocumentProxy.insertText(suggestion)
            afterTextChange()
            return
        }

        if isBanglaMode {
            let raw = currentBuffer
            // বাফারে Banglish আছে + বাংলা সাজেশন ট্যাপ: শেখা + বসানো (commitSuggestion নিজেই afterTextChange ডাকে)
            if !raw.isEmpty, suggestion != raw {
                commitSuggestion(suggestion)
                return
            }
            currentBuffer = ""
            let language: BanglaPhoneticEngine.Language = (!raw.isEmpty && suggestion == raw) ? .english : .bangla
            insertSuggestedWord(suggestion, replacing: "", language: language)
        } else {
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
