import UIKit

// MARK: - English স্মার্ট মোড (Step 3): iOS-এর বিল্ট-ইন UITextChecker — কোনো ডেটা ফাইল/নেটওয়ার্ক লাগে না

/// বানান যাচাই, শব্দ-সম্পূর্ণ (completion) ও সংশোধনের প্রস্তাব। সব কাজ `UITextChecker`-এর (`en_US`)।
final class EnglishAssist {
    static let shared = EnglishAssist()

    private let checker = UITextChecker()
    private let language = "en_US"

    /// সর্বশেষ অটো-কারেক্ট (ব্যাকস্পেসে আগের বানান ফেরানোর জন্য)
    var lastCorrection: (original: String, corrected: String)? = nil

    private init() {}

    /// শব্দটি ভুল বানান কি না (২ অক্ষরের কম হলে false)
    func isMisspelled(_ word: String) -> Bool {
        guard word.count >= 2 else { return false }
        let length = (word as NSString).length
        let found = checker.rangeOfMisspelledWord(
            in: word,
            range: NSRange(location: 0, length: length),
            startingAt: 0,
            wrap: false,
            language: language
        )
        return found.location != NSNotFound
    }

    /// অসম্পূর্ণ শব্দ থেকে সম্পূর্ণ শব্দের তালিকা (যেমন "hel" → hello, help …)
    func completions(for prefix: String, limit: Int) -> [String] {
        guard prefix.count >= 2, limit > 0 else { return [] }
        let length = (prefix as NSString).length
        let list = checker.completions(
            forPartialWordRange: NSRange(location: 0, length: length),
            in: prefix,
            language: language
        ) ?? []
        let lowered = prefix.lowercased()
        return Array(list.filter { $0.lowercased() != lowered }.prefix(limit))
    }

    /// ভুল বানানের সংশোধন-প্রস্তাব (যেমন "teh" → the)
    func corrections(for word: String, limit: Int) -> [String] {
        guard word.count >= 2, limit > 0 else { return [] }
        let length = (word as NSString).length
        let list = checker.guesses(
            forWordRange: NSRange(location: 0, length: length),
            in: word,
            language: language
        ) ?? []
        let lowered = word.lowercased()
        return Array(list.filter { $0.lowercased() != lowered }.prefix(limit))
    }

    /// ইনপুটের বড়-হাতের ধরন প্রস্তাবে প্রয়োগ: Hel → Hello, HEL → HELLO, hel → hello
    static func matchCase(_ word: String, like typed: String) -> String {
        guard let first = typed.first, !word.isEmpty else { return word }
        if typed.count > 1, typed == typed.uppercased(), typed != typed.lowercased() {
            return word.uppercased()
        }
        let rest = String(typed.dropFirst())
        if first.isUppercase, rest == rest.lowercased() {
            return word.prefix(1).uppercased() + word.dropFirst()
        }
        return word
    }

    /// অটো-কারেক্টের জন্য নিরাপত্তা-যাচাই: শুধু ইংরেজি হরফ/অ্যাপোস্ট্রফি, দৈর্ঘ্যের তফাত ≤ ২,
    /// আর প্রথম অক্ষর একই বা অক্ষরগুলো একই (জায়গা-বদল: teh → the)।
    static func isSafeCorrection(from typed: String, to guess: String) -> Bool {
        let allowed = Set("abcdefghijklmnopqrstuvwxyz'")
        let candidate = guess.lowercased()
        guard !candidate.isEmpty, candidate.allSatisfy({ allowed.contains($0) }) else { return false }
        guard abs(candidate.count - typed.count) <= 2 else { return false }
        return candidate.first == typed.first || candidate.sorted() == typed.sorted()
    }
}

extension KeyboardViewController {

    /// English মোডের সাজেশন (বানান ঠিক হলে শব্দ-সম্পূর্ণ; ভুল হলে সংশোধন-প্রস্তাব আগে, তারপর শব্দ-সম্পূর্ণ)।
    /// ইমেইল/URL/নাম্বার ফিল্ডে খালি (সেখানে বানান-সাজেশন বিরক্তিকর)।
    func englishSuggestions(for prefix: String) -> [String] {
        guard context == .standard else { return [] }
        let assist = EnglishAssist.shared
        let lowered = prefix.lowercased()
        var result: [String]
        if assist.isMisspelled(lowered) {
            // ভুল বানানে সংশোধন আগে (helo → hello), নইলে অদ্ভুত completion (helots) আগে চলে আসে
            result = assist.corrections(for: lowered, limit: 3)
            for item in assist.completions(for: lowered, limit: 2) where !result.contains(item) {
                result.append(item)
            }
        } else {
            result = assist.completions(for: lowered, limit: 3)
        }
        return result.map { EnglishAssist.matchCase($0, like: prefix) }
    }

    /// English: শব্দ শেষ হলে (স্পেস/যতি/রিটার্ন) ভুল বানান নিরাপদ শর্তে ঠিক করে। বদলালে true।
    /// চালু থাকে শুধু ⚙️-এর অটো-কারেক্ট টগল চালু থাকলে (ডিফল্ট বন্ধ) ও সাধারণ টেক্সট ফিল্ডে।
    /// ছোঁয় না: ৩ অক্ষরের কম, ইমেইল/URL-ধাঁচের শব্দ, শেখা শব্দ, নাম (বড়-হাতের শুরু, বাক্যের শুরু ছাড়া), সব-বড়-হাতের শব্দ।
    @discardableResult
    func autoCorrectEnglishWord() -> Bool {
        let assist = EnglishAssist.shared
        assist.lastCorrection = nil
        guard AvroConverter.autoCorrectEnabled, context == .standard else { return false }

        let prefix = currentEnglishPrefix()
        guard prefix.count >= 3, !prefix.hasPrefix("'"), !prefix.hasSuffix("'") else { return false }

        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        guard before.hasSuffix(prefix) else { return false }
        let head = String(before.dropLast(prefix.count))
        if let previous = head.last {
            if previous.isNumber || previous.isLetter || "@/._#:-'\u{2019}".contains(previous) { return false }
        }

        let rest = String(prefix.dropFirst())
        let isLower = (prefix == prefix.lowercased())
        let isCapitalized = (prefix.first?.isUppercase == true) && rest == rest.lowercased()
        guard isLower || (isCapitalized && isSentenceStart(head)) else { return false }

        let lowered = prefix.lowercased()
        if learnedWords.containsEnglish(lowered) { return false }
        guard assist.isMisspelled(lowered),
              let best = assist.corrections(for: lowered, limit: 1).first,
              EnglishAssist.isSafeCorrection(from: lowered, to: best) else { return false }

        let fixed = EnglishAssist.matchCase(best, like: prefix)
        for _ in 0..<prefix.count {
            textDocumentProxy.deleteBackward()
        }
        textDocumentProxy.insertText(fixed)
        assist.lastCorrection = (original: prefix, corrected: fixed)
        learnedWords.record(word: fixed, language: .english)
        return true
    }

    /// অটো-কারেক্টের ঠিক পরেই (সংশোধিত শব্দ + স্পেস) ব্যাকস্পেস চাপলে আগের বানান ফেরে, আর শব্দটি "শেখা" হয় যাতে আর বদলানো না হয়।
    /// ফেরানো হলে true (তখন সাধারণ ব্যাকস্পেস চলে না)।
    func undoEnglishAutoCorrect() -> Bool {
        let assist = EnglishAssist.shared
        guard let last = assist.lastCorrection else { return false }
        assist.lastCorrection = nil
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        guard before.hasSuffix(last.corrected + " ") else { return false }
        for _ in 0..<(last.corrected.count + 1) {
            textDocumentProxy.deleteBackward()
        }
        textDocumentProxy.insertText(last.original + " ")
        learnedWords.forget(word: last.corrected, language: .english)
        learnedWords.record(word: last.original, language: .english)
        learnedWords.record(word: last.original, language: .english)
        return true
    }
}
