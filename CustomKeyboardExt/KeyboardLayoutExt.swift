import UIKit

// MARK: - কী-র সারি, কী বানানো, callout, কী-টাচ, শিফট UI
// (KeyboardViewController.swift থেকে ৪ ডিসেম্বর ২০২৬-এ আলাদা করা; নিচের সারি ৪ ডিসেম্বর ২০২৬-এ নতুন সাজে)

extension KeyboardViewController {

    /// কী চেপে ধরলে যে অক্ষর বসবে (সব অক্ষরের জন্য একই তালিকা)
    static let commonAlternates: [String: String] = [
        "a": "@", "s": "#", "d": "৳", "f": "&", "g": "*", "h": "-", "j": "+", "k": "(", "l": ")",
        "z": "%", "x": "\"", "c": "'", "v": ":", "b": ";", "n": "!", "m": "?"
    ]
    /// নাম্বার রো বন্ধ থাকলে উপরের সারির কীগুলো সংখ্যা দেয়
    static let topRowDigitAlternates: [String: String] = [
        "q": "1", "w": "2", "e": "3", "r": "4", "t": "5", "y": "6", "u": "7", "i": "8", "o": "9", "p": "0"
    ]
    /// নাম্বার রো চালু থাকলে উপরের সারির কীগুলো চিহ্ন দেয়
    static let topRowSymbolAlternates: [String: String] = [
        "q": "[", "w": "]", "e": "{", "r": "}", "t": "<", "y": ">", "u": "^", "i": "~", "o": "|", "p": "\\"
    ]

    // MARK: - Key rows

    func rows(for page: Page) -> [[KeySpec]] {
        switch page {
        case .letters: return letterRows()
        case .numbers: return numberRows(symbols: false)
        case .symbols: return numberRows(symbols: true)
        case .dialPad: return dialPadRows()
        }
    }

    func returnKeyTitle() -> String? {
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

    func returnSpec(weight: CGFloat) -> KeySpec {
        let title = returnKeyTitle()
        return KeySpec(id: "return", title: title, symbol: title == nil ? "return" : nil, weight: weight, kind: .action)
    }

    func letterRows() -> [[KeySpec]] {
        var result: [[KeySpec]] = []

        if settings.showNumberRow {
            // বাংলা মোডে ০–৯ (লং-প্রেসে ইংরেজি), নইলে 1–0
            result.append("1234567890".map {
                KeySpec(id: BanglaDigits.localized(String($0), isBanglaMode: isBanglaMode), kind: .symbol)
            })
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

    /// নিচের সারি (বাম থেকে ডানে): ১২৩ · ইমোজি · কমা · 🌐 (ভাষা বদল) · স্পেস · দাঁড়ি/ডট · রিটার্ন
    /// ইমোজি বাটন লুকানো থাকলে ইমোজি বাদ, স্পেস একটু চওড়া। ইমেইল/URL ফিল্ডে আলাদা সারি।
    func letterBottomRow() -> [KeySpec] {
        let punctuation = isBanglaMode ? "।" : "."

        if context == .email || context == .url {
            let special = (context == .email) ? "@" : "/"
            return [
                KeySpec(id: "123", title: "123", weight: 1.3, kind: .function),
                KeySpec(id: "lang", symbol: "globe", weight: 1.0, kind: .function),
                KeySpec(id: special, weight: 1.0, kind: .symbol),
                KeySpec(id: "space", weight: 3.0, kind: .space),
                KeySpec(id: ".", weight: 1.0, kind: .symbol),
                KeySpec(id: ".com", weight: 1.3, kind: .symbol),
                returnSpec(weight: 1.4)
            ]
        }

        var row: [KeySpec] = [KeySpec(id: "123", title: "123", weight: 1.3, kind: .function)]
        if !settings.hideEmojiButton {
            row.append(KeySpec(id: "emoji", symbol: "face.smiling", weight: 1.0, kind: .function))
        }
        row.append(KeySpec(id: ",", weight: 1.0, kind: .symbol))
        row.append(KeySpec(id: "lang", symbol: "globe", weight: 1.0, kind: .function))
        row.append(KeySpec(id: "space", weight: settings.hideEmojiButton ? 4.2 : 3.2, kind: .space))
        row.append(KeySpec(id: punctuation, weight: 1.0, kind: .symbol))
        row.append(returnSpec(weight: 2.0))
        return row
    }

    func numberRows(symbols: Bool) -> [[KeySpec]] {
        let first: [String]
        let second: [String]
        if symbols {
            first = ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="]
            second = ["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"]
        } else {
            // বাংলা মোডে ০–৯ (লং-প্রেসে ইংরেজি), নইলে 1–0
            first = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
                .map { BanglaDigits.localized($0, isBanglaMode: isBanglaMode) }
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

    func dialPadRows() -> [[KeySpec]] {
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

    func alternate(for id: String) -> String? {
        if let common = KeyboardViewController.commonAlternates[id] { return common }
        if settings.showNumberRow {
            return KeyboardViewController.topRowSymbolAlternates[id]
        }
        return KeyboardViewController.topRowDigitAlternates[id]
            .map { BanglaDigits.localized($0, isBanglaMode: isBanglaMode) }
    }

    // MARK: - Build keys

    func rebuildKeys() {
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

    func makeKey(_ spec: KeySpec) -> KeyButton {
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
        } else if spec.kind == .symbol, let latin = BanglaDigits.latin(forBangla: spec.id) {
            // বাংলা অঙ্কের কী: লং-প্রেসে ইংরেজি অঙ্ক
            key.alternate = latin
            if !settings.hidePopupKeys { key.setHint(latin) }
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

    func displayLetter(_ id: String) -> String {
        return shiftState == .off ? id : id.uppercased()
    }

    // MARK: - Callout (key preview)

    func showCallout(for key: KeyButton, text: String?) {
        guard settings.showKeyPreview, !settings.hidePopupKeys else { return }
        guard let text = text, !text.isEmpty else { return }
        let callout = key.callout ?? KeyCalloutView()
        key.callout = callout
        callout.configure(text: text, theme: theme)
        let faceRect = key.convert(key.face.frame, to: view)
        callout.present(above: faceRect, in: view)
    }

    func hideAllCallouts() {
        for key in allKeys {
            key.longPressTimer?.invalidate()
            key.longPressTimer = nil
            key.callout?.removeFromSuperview()
        }
    }

    // MARK: - Key touch handling

    @objc func keyTouchDown(_ sender: KeyButton) {
        sender.longPressFired = false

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

    @objc func keyTouchEnd(_ sender: KeyButton) {
        sender.longPressTimer?.invalidate()
        sender.longPressTimer = nil
        sender.callout?.removeFromSuperview()
        if sender.keyID == "delete" { stopDeleteRepeat() }
    }

    @objc func keyTapped(_ sender: KeyButton) {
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

    // MARK: - Shift UI

    func updateShiftUI() {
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

    func updateSpaceLabel() {
        spaceKey?.setKeyTitle(isBanglaMode ? "বাংলা (Avro)" : "English")
    }
}
