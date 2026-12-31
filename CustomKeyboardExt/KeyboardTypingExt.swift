import UIKit

// MARK: - টাইপিং, ডিলিট, স্পেস ট্র্যাকপ্যাড, বাফার, অটো-শিফট
// (KeyboardViewController.swift থেকে ৪ ডিসেম্বর ২০২৬-এ আলাদা করা; `private` সরানো। বদল শুধু: handleShiftTap ও updateAutoShift — নিচে মন্তব্য দেখুন)

extension KeyboardViewController {

    // MARK: - Long press (কী লং-প্রেস ডিলে সেটিং অনুযায়ী)

    func startLongPress(for key: KeyButton) {
        key.longPressTimer?.invalidate()
        key.longPressTimer = Timer.scheduledTimer(withTimeInterval: settings.longPressDelay, repeats: false) { [weak self, weak key] _ in
            guard let self = self, let key = key, let alt = key.alternate else { return }
            key.longPressFired = true
            self.showCallout(for: key, text: alt)
            HapticManager.shared.specialTap()
            self.insertAlternate(alt)
        }
    }

    func insertAlternate(_ text: String) {
        if isBanglaMode { commitBuffer() } else { finishEnglishWord(autoCorrect: false) }
        textDocumentProxy.insertText(text)
        afterTextChange()
    }

    // MARK: - Typing

    func handleLetter(_ id: String) {
        let typed = (shiftState == .off) ? id : id.uppercased()
        if shiftState == .once {
            shiftState = .off
            updateShiftUI()
        }

        if isBanglaMode {
            // Avro: বাংলা মোডে অক্ষর বাফারে জমা হয়, স্পেস/সাজেশনে কনভার্ট হয়ে বসে
            currentBuffer += typed
            refreshSuggestions()
        } else {
            textDocumentProxy.insertText(typed)
            afterTextChange()
        }
    }

    /// এই চিহ্নগুলোর আগে ইংরেজি অটো-কারেক্ট চলে না (didn't, well-known, ইমেইল/URL-এর অংশ)
    private static let noAutoCorrectSymbols: Set<String> = ["'", "\u{2019}", "-", "@", "/", "_"]

    func handleSymbol(_ id: String) {
        if isBanglaMode {
            commitBuffer()
        } else {
            finishEnglishWord(autoCorrect: !KeyboardViewController.noAutoCorrectSymbols.contains(id))
        }
        textDocumentProxy.insertText(id)
        afterTextChange()
    }

    func handleSpace() {
        let now = Date()
        if isBanglaMode && !currentBuffer.isEmpty {
            commitBuffer()
            textDocumentProxy.insertText(" ")
        } else {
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

    func shouldConvertDoubleSpace() -> Bool {
        guard context == .standard else { return false }
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let chars = Array(before)
        guard chars.count >= 2, chars[chars.count - 1] == " " else { return false }
        let previous = chars[chars.count - 2]
        return !previous.isWhitespace && !previous.isPunctuation
    }

    func handleReturn() {
        if isBanglaMode { commitBuffer() } else { finishEnglishWord() }
        textDocumentProxy.insertText("\n")
        afterTextChange()
    }

    /// হাতে চাপা Shift বাংলা মোডেও কাজ করে (ট ঠ ড ঢ ণ ষ লেখার জন্য Avro-তে বড় হাতের অক্ষর লাগে)।
    /// বাংলা মোডে শুধু caps-lock (ডাবল-ট্যাপ) বন্ধ — সেটা সব অক্ষর ছোট হাতের করে দিত। অটো-শিফট `updateAutoShift`-এ বন্ধ।
    func handleShiftTap() {
        let now = Date()
        let isDoubleTap = now.timeIntervalSince(lastShiftTap) < 0.35
        lastShiftTap = now
        switch shiftState {
        case .off: shiftState = .once
        case .once: shiftState = (isDoubleTap && !isBanglaMode) ? .caps : .off
        case .caps: shiftState = .off
        }
        updateShiftUI()
    }

    // MARK: - Delete (কুইক ব্যাকস্পেস সেটিং অনুযায়ী)

    func deleteDown() {
        performDelete(wholeWord: false)
        stopDeleteRepeat()
        deleteHoldTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            let wordMode = self.settings.quickBackspace
            let interval: TimeInterval = wordMode ? 0.22 : 0.07
            self.deleteRepeatTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                self?.performDelete(wholeWord: wordMode)
            }
        }
    }

    func stopDeleteRepeat() {
        deleteHoldTimer?.invalidate()
        deleteHoldTimer = nil
        deleteRepeatTimer?.invalidate()
        deleteRepeatTimer = nil
    }

    func performDelete(wholeWord: Bool) {
        // English অটো-কারেক্টের ঠিক পরেই ব্যাকস্পেস: আগের বানান ফেরে (EnglishAssist.swift)
        if !isBanglaMode && !wholeWord && undoEnglishAutoCorrect() {
            afterTextChange()
            return
        }
        // বাফারে অক্ষর জমা থাকলে (এখনো টেক্সট বক্সে বসেনি) আগে বাফার থেকে মোছে
        if isBanglaMode && !currentBuffer.isEmpty {
            if wholeWord {
                currentBuffer = ""
            } else {
                currentBuffer.removeLast()
            }
            refreshSuggestions()
            return
        }
        // নইলে সাধারণ ব্যাকস্পেস: বসে যাওয়া বাংলা টেক্সটই মোছে, ইংরেজি রূপ ফেরত আসে না
        // (বাংলা অটো-কারেক্টের ঠিক পরেই হলে আগের Avro-ফল ফিরে আসে — `undoBanglaAutoCorrect`)
        if isBanglaMode && !wholeWord && undoBanglaAutoCorrect() {
            afterTextChange()
            return
        }
        if wholeWord {
            deleteWordBackward()
        } else {
            textDocumentProxy.deleteBackward()
        }
        afterTextChange()
    }

    /// শেষের ফাঁকাগুলো + শেষ শব্দটি মোছে
    func deleteWordBackward() {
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

    // MARK: - Space trackpad

    @objc func handleSpacePan(_ gesture: UIPanGestureRecognizer) {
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

    func setTrackpadMode(_ on: Bool) {
        for key in allKeys where key.kind != .space {
            key.setLabelsDimmed(on)
        }
    }

    // MARK: - Buffer / words

    @discardableResult
    func commitBuffer() -> String? {
        guard !currentBuffer.isEmpty else { return nil }
        let raw = currentBuffer
        currentBuffer = ""
        // case-insensitive: Tumi / TUMI / tumi একই ফল (T = t)
        let folded = BanglaPhoneticEngine.foldCase(raw)
        // AvroConverter: Banglish অভিধান -> Avro ইঞ্জিন -> অবৈধ যুক্তাক্ষর ঠিক
        let converted = converter.convertWord(folded, isStandardContext: context == .standard)
        // অটো-কারেক্ট সত্যিই শব্দ বদলালে আগের Avro-ফল মনে রাখি — ঠিক পরের ব্যাকস্পেসে ফেরাতে
        lastBanglaCorrection = nil
        if AvroConverter.autoCorrectEnabled, context == .standard {
            let plain = converter.convertWord(folded, isStandardContext: false)
            if plain != converted {
                lastBanglaCorrection = (original: plain, corrected: converted)
            }
        }
        textDocumentProxy.insertText(converted)
        learnedWords.record(word: converted, language: .bangla)
        suggestionBar.clear()
        return converted
    }

    // MARK: - বাংলা অটো-কারেক্ট undo

    /// অটো-কারেক্টের ঠিক পরে (সংশোধিত শব্দ + স্পেস) ব্যাকস্পেস চাপলে আগের Avro-ফল ফিরে আসে আর মূল রূপটি
    /// শেখা-তালিকায় যায়, যাতে পরের বার আর বদল না হয় (English-এর `undoEnglishAutoCorrect`-এর মতো)।
    /// ফেরানো হলে true — তখন সাধারণ ব্যাকস্পেস চলে না।
    func undoBanglaAutoCorrect() -> Bool {
        guard let last = lastBanglaCorrection else { return false }
        lastBanglaCorrection = nil
        let proxy = textDocumentProxy
        guard (proxy.documentContextBeforeInput ?? "").hasSuffix(last.corrected + " ") else { return false }
        // শেষের স্পেস + সংশোধিত শব্দ মুছি (প্রতি ডাকে এক Character), তারপর আগের Avro-ফল + স্পেস বসাই
        for _ in 0..<(last.corrected.count + 1) {
            proxy.deleteBackward()
        }
        proxy.insertText(last.original + " ")
        learnedWords.forget(word: last.corrected, language: .bangla)
        learnedWords.record(word: last.original, language: .bangla)
        return true
    }

    /// English মোডে কার্সারের ঠিক আগের অসম্পূর্ণ শব্দ (শুধু ASCII অক্ষর/')
    func currentEnglishPrefix() -> String {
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

    /// English শব্দ শেষ: (ঐচ্ছিক) নিরাপদ অটো-কারেক্ট, নইলে শব্দটি শেখা-তালিকায়। অটো-কারেক্ট `autoCorrectEnglishWord`-এ (EnglishAssist.swift)।
    func finishEnglishWord(autoCorrect: Bool = true) {
        if autoCorrect, autoCorrectEnglishWord() { return }
        let prefix = currentEnglishPrefix()
        if prefix.count > 1 {
            learnedWords.record(word: prefix, language: .english)
        }
    }

    /// কার্সারের ঠিক আগের সম্পূর্ণ বাংলা শব্দ — শুধু যখন তার পরে ঠিক একটি স্পেস আছে (যেমন "আমি ")।
    /// নেক্সট-ওয়ার্ড প্রেডিকশনের ইনপুট। বাংলা হরফ ছাড়া কিছু পেলে (যতি, ইংরেজি, দ্বিতীয় স্পেস) nil।
    func lastBanglaWordBeforeSpace() -> String? {
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        guard before.last == " " else { return nil }
        var chars: [Character] = []
        for character in before.dropLast().reversed() {
            let isBangla = character.unicodeScalars.contains { $0.value >= 0x0980 && $0.value <= 0x09FF }
            if isBangla { chars.append(character) } else { break }
        }
        guard !chars.isEmpty else { return nil }
        return String(chars.reversed())
    }

    /// সাজেশন বারে ট্যাপ করলে এটা ডাকতে হবে (বাংলা মোড, বাফার সক্রিয়)।
    /// বাফারের Banglish → নির্বাচিত বাংলা শব্দ শেখে, তারপর বসায়।
    func commitSuggestion(_ word: String) {
        let folded = BanglaPhoneticEngine.foldCase(currentBuffer)
        currentBuffer = ""
        lastBanglaCorrection = nil
        // ডিফল্ট ফলের সাথে মিললে শেখার দরকার নেই
        if !folded.isEmpty, converter.convertWord(folded, isStandardContext: false) != word {
            LearnedBanglishStore.save(folded, bangla: word)
        }
        textDocumentProxy.insertText(word + " ")
        learnedWords.record(word: word, language: .bangla)
        suggestionBar.clear()
        afterTextChange()
    }

    func insertSuggestedWord(_ word: String, replacing prefix: String, language: BanglaPhoneticEngine.Language) {
        lastBanglaCorrection = nil
        for _ in 0..<prefix.count {
            textDocumentProxy.deleteBackward()
        }
        textDocumentProxy.insertText(word + " ")
        learnedWords.record(word: word, language: language)
    }

    func afterTextChange() {
        DispatchQueue.main.async { [weak self] in
            self?.updateAutoShift()
            self?.refreshSuggestions()
        }
    }

    // MARK: - Auto-capitalization

    /// অটো-শিফট শুধু ইংরেজি মোডে। বাংলা (Avro) মোডে কখনো নয়: সেখানে বড় হাতের অক্ষরের মানে ভিন্ন (T = ট), তাই
    /// অটো-ক্যাপিটালাইজ ফোনেটিক টাইপ ভাঙত। বাংলা মোডে পুরোনো/বাসি `.once` (৩ সেকেন্ডের বেশি আগে চাপা) ও `.caps` সাফ হয়ে `.off` হয়;
    /// ইউজার এইমাত্র হাতে Shift চাপলে সেটা থাকে।
    func updateAutoShift() {
        if isBanglaMode {
            let manualIsFresh = Date().timeIntervalSince(lastShiftTap) < 3
            if shiftState == .caps || (shiftState == .once && !manualIsFresh) {
                shiftState = .off
                updateShiftUI()
            }
            return
        }
        guard settings.autoCapitalization, page == .letters, shiftState == .off else { return }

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

    func isSentenceStart(_ text: String) -> Bool {
        if text.isEmpty { return true }
        guard let last = text.last, last.isWhitespace else { return false }
        if last == "\n" { return true }
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard let end = trimmed.last else { return true }
        return end == "\n" || ".!?".contains(end)
    }
}
