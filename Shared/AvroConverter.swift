import Foundation

// MARK: - যুক্তাক্ষর নিয়ম (ajke → আজকে, আজ্কে নয়)

/// Avro ইঞ্জিন পরপর দুটো ব্যঞ্জন পেলেই হসন্ত দিয়ে জুড়ে দেয়। কিন্তু বাংলায় সব জোড়া বৈধ যুক্তাক্ষর নয়
/// (যেমন জ + ক = "জ্ক" বৈধ নয়, তাই "ajke" → "আজকে")। এই নিয়ম ইঞ্জিনের আউটপুট থেকে অবৈধ জোড়ার হসন্ত সরিয়ে দেয়।
///
/// সবসময় বৈধ ধরা হয়: রেফ (র + ্ + যেকোনো), এবং য-ফলা, র-ফলা, ব-ফলা (পরের অক্ষর য/র/ব)।
/// বাকি জোড়া নিচের তালিকায় থাকলে তবেই জোড়া লাগে।
enum BanglaConjunctRules {

    private static let hasanta: UInt32 = 0x09CD
    private static let ra: UInt32 = 0x09B0
    private static let ya: UInt32 = 0x09AF
    private static let ba: UInt32 = 0x09AC

    /// প্রথম অক্ষর → যে অক্ষরগুলো তার পরে (য, র, ব ছাড়া) বসে যুক্তাক্ষর হয়
    private static let allowedSeconds: [UInt32: Set<UInt32>] = {
        let table: [(String, String)] = [
            ("ক", "কটতনমলসষ"),
            ("গ", "গধনমল"),
            ("ঘ", "ন"),
            ("ঙ", "কখগঘম"),
            ("চ", "চছঞ"),
            ("জ", "জঝঞ"),
            ("ঞ", "চছজঝ"),
            ("ট", "ট"),
            ("ড", "ড"),
            ("ণ", "টঠডঢণম"),
            ("ত", "তথনম"),
            ("দ", "গঘদধভম"),
            ("ধ", "নম"),
            ("ন", "টঠডতথদধনমসহ"),
            ("প", "টতনপফমলস"),
            ("ফ", "টল"),
            ("ব", "জদধভল"),
            ("ম", "নপফভমল"),
            ("ল", "কগটডপফমল"),
            ("শ", "চছতনমল"),
            ("ষ", "কটঠণপফম"),
            ("স", "কখটতথনপফমল"),
            ("হ", "ণনমল"),
            ("য", "য")
        ]
        var result: [UInt32: Set<UInt32>] = [:]
        for (first, seconds) in table {
            guard let firstScalar = first.unicodeScalars.first else { continue }
            var set = Set<UInt32>()
            for scalar in seconds.unicodeScalars {
                set.insert(scalar.value)
            }
            result[firstScalar.value] = set
        }
        return result
    }()

    private static func isConsonant(_ value: UInt32) -> Bool {
        return (value >= 0x0995 && value <= 0x09B9) || value == 0x09DC || value == 0x09DD || value == 0x09DF
    }

    private static func isAllowed(_ before: UInt32, _ after: UInt32) -> Bool {
        if before == ra { return true }                              // রেফ
        if after == ya || after == ra || after == ba { return true } // য-ফলা, র-ফলা, ব-ফলা
        return allowedSeconds[before]?.contains(after) ?? false
    }

    /// অবৈধ ব্যঞ্জন+হসন্ত+ব্যঞ্জন জোড়া থেকে হসন্ত সরায়
    static func fix(_ text: String) -> String {
        let scalars = Array(text.unicodeScalars)
        guard scalars.count >= 3 else { return text }

        var output = String.UnicodeScalarView()
        var index = 0
        while index < scalars.count {
            let current = scalars[index]
            if current.value == hasanta && index > 0 && index + 1 < scalars.count {
                let before = scalars[index - 1].value
                let after = scalars[index + 1].value
                if isConsonant(before) && isConsonant(after) && !isAllowed(before, after) {
                    index += 1
                    continue
                }
            }
            output.append(current)
            index += 1
        }
        return String(output)
    }
}

// MARK: - একীভূত কনভার্টার

/// কিবোর্ড ও ভয়েস দুটোই এটা ব্যবহার করে। ক্রম:
/// ১) Banglish অভিধান (default → ডিফল্ট)  ২) Avro ইঞ্জিন (+ ইঞ্জিনের নিজস্ব অভিধান)  ৩) অবৈধ যুক্তাক্ষর ঠিক করা
final class AvroConverter {

    private let engine = BanglaPhoneticEngine()

    /// একটি শব্দ রূপান্তর
    func convertWord(_ raw: String) -> String {
        guard !raw.isEmpty else { return raw }
        if let loanWord = BanglishDictionary.lookup(raw) { return loanWord }
        let converted = engine.convert(raw, language: .bangla)
        return BanglaConjunctRules.fix(converted)
    }

    /// সাজেশন: Banglish অভিধান (প্রিফিক্স) + ইঞ্জিনের অভিধান + ফাজি ম্যাচ (larini → পারিনি, bool → ভুল)।
    /// ফাজি ম্যাচের জন্য অন্তত একটি জায়গা সংরক্ষিত থাকে, যাতে প্রিফিক্স সাজেশনের ভিড়ে সংশোধন হারিয়ে না যায়।
    func dictionarySuggestions(for prefix: String, limit: Int = 3) -> [String] {
        var base = BanglishDictionary.suggestions(for: prefix, limit: limit)
        for item in engine.dictionarySuggestions(for: prefix, limit: limit) {
            if !base.contains(item) { base.append(item) }
        }

        let fuzzy = BanglaFuzzyMatcher.suggestions(for: prefix, limit: 2)
        let reserved = fuzzy.isEmpty ? 0 : 1

        var result: [String] = []
        for item in base where result.count < limit - reserved && !result.contains(item) {
            result.append(item)
        }
        for item in fuzzy where result.count < limit && !result.contains(item) {
            result.append(item)
        }
        for item in base where result.count < limit && !result.contains(item) {
            result.append(item)
        }
        return Array(result.prefix(limit))
    }

    func addCustomWord(_ latin: String, bangla: String) {
        engine.addCustomWord(latin, bangla: bangla)
    }

    /// পুরো বাক্য রূপান্তর (ভয়েস ইনপুটের জন্য): বাংলা শব্দ যেমন আছে তেমন থাকে,
    /// ইংরেজি হরফে লেখা শব্দগুলো (Banglish) বাংলায় যায়, যতিচিহ্ন অক্ষত থাকে।
    func convertText(_ text: String) -> String {
        let parts = text.components(separatedBy: " ")
        return parts.map { convertToken($0) }.joined(separator: " ")
    }

    private func convertToken(_ part: String) -> String {
        let scalars = Array(part.unicodeScalars)
        var start = 0
        var end = scalars.count
        while start < end && !isWordScalar(scalars[start]) { start += 1 }
        while end > start && !isWordScalar(scalars[end - 1]) { end -= 1 }
        if start >= end { return part }

        let lead = makeString(scalars[0..<start])
        let core = makeString(scalars[start..<end])
        let trail = makeString(scalars[end..<scalars.count])

        // ইতিমধ্যে বাংলা হরফ থাকলে ছোঁয়া হয় না
        let hasBangla = core.unicodeScalars.contains { $0.value >= 0x0980 && $0.value <= 0x09FF }
        if hasBangla { return part }

        // ইংরেজি হরফ না থাকলে (শুধু সংখ্যা ইত্যাদি) যেমন আছে
        let hasLatin = core.unicodeScalars.contains { ($0.value >= 65 && $0.value <= 90) || ($0.value >= 97 && $0.value <= 122) }
        if !hasLatin { return part }

        return lead + convertWord(core) + trail
    }

    private func isWordScalar(_ scalar: Unicode.Scalar) -> Bool {
        return scalar.properties.isAlphabetic || (scalar.value >= 48 && scalar.value <= 57)
    }

    private func makeString(_ slice: ArraySlice<Unicode.Scalar>) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: slice)
        return String(view)
    }
}
