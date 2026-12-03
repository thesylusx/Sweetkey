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

/// কিবোর্ড ও ভয়েস দুটোই এটা ব্যবহার করে। ক্রম (`convertWord`):
/// ১) Banglish অভিধান (default → ডিফল্ট) + `loanExtras` (auto → অটো, mobile → মোবাইল)
/// ২) অভিধান-অগ্রাধিকার: শুধু প্রথম অক্ষর বড় হাতের হলে (auto-capitalize, যেমন `Tumi`) অভিধানের শব্দ জেতে — `Tumi` = `তুমি`, `টুমি` নয়
/// ৩) Avro ইঞ্জিন (+ অবৈধ যুক্তাক্ষর ঠিক)
/// ৪) স্বয়ংক্রিয় সংশোধন (স্পেস/কমিট): ভুল বানান হলে ফাজি ম্যাচ বা শব্দতালিকার (DictionaryLoader) নিকটতম শব্দ
final class AvroConverter {

    private let engine = BanglaPhoneticEngine()

    /// false করলে স্বয়ংক্রিয় সংশোধন বন্ধ (ডিফল্ট: চালু)
    static var autoCorrectEnabled = true

    /// সবসময় (ছোট হাতে লিখলেও) প্রযোজ্য লোনওয়ার্ড
    private static let loanExtras: [String: String] = [
        "auto": "অটো",
        "mobile": "মোবাইল"
    ]

    /// শুধু প্রথম অক্ষর বড় হাতের হলে প্রযোজ্য অভিধান (ইঞ্জিনের T/D/N/R-দিয়ে-শুরু শব্দ + BanglaCommonWords)।
    /// ইঞ্জিনের নিজস্ব অভিধান `private` বলে এখানে অনুলিপি রাখা হয়েছে।
    private static let priorityWords: [String: String] = {
        let pairs: [(String, String)] = [
            ("tumi", "তুমি"), ("tui", "তুই"), ("tara", "তারা"), ("tomra", "তোমরা"), ("tomar", "তোমার"),
            ("tor", "তোর"), ("tomader", "তোমাদের"), ("tader", "তাদের"), ("tomake", "তোমাকে"), ("take", "তাকে"),
            ("tokhon", "তখন"), ("tobe", "তবে"), ("tahole", "তাহলে"), ("tai", "তাই"), ("taratari", "তাড়াতাড়ি"),
            ("taka", "টাকা"), ("tangail", "টাঙ্গাইল"), ("tin", "তিন"),
            ("dekhbo", "দেখবো"), ("dekho", "দেখো"), ("dekhi", "দেখি"), ("dekhechi", "দেখেছি"),
            ("dui", "দুই"), ("dosh", "দশ"), ("din", "দিন"), ("dukkhito", "দুঃখিত"),
            ("dhonnobad", "ধন্যবাদ"), ("dhanyabad", "ধন্যবাদ"), ("dhaka", "ঢাকা"), ("desh", "দেশ"),
            ("dada", "দাদা"), ("dadu", "দাদু"), ("duto", "দুটো"), ("dhire", "ধীরে"), ("dupur", "দুপুর"),
            ("na", "না"), ("nei", "নেই"), ("nai", "নাই"), ("notun", "নতুন"), ("nomoshkar", "নমস্কার"), ("nanu", "নানু"),
            ("rat", "রাত"), ("ruti", "রুটি")
        ]
        var table = Dictionary(pairs, uniquingKeysWith: { first, _ in first })
        for token in BanglaCommonWords.raw.split(whereSeparator: { $0.isWhitespace }) {
            let parts = token.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: true)
            guard parts.count == 2 else { continue }
            let key = String(parts[0]).lowercased()
            if table[key] == nil { table[key] = String(parts[1]) }
        }
        return table
    }()

    init() {
        DictionaryLoader.shared.preloadInBackground()
    }

    /// একটি শব্দ রূপান্তর (কিবোর্ডের স্পেস/সাজেশন কমিট এটা ডাকে — স্বয়ংক্রিয় সংশোধন সহ)
    func convertWord(_ raw: String) -> String {
        return convert(raw, autoCorrect: AvroConverter.autoCorrectEnabled)
    }

    private func convert(_ raw: String, autoCorrect: Bool) -> String {
        guard !raw.isEmpty else { return raw }

        // ১) Banglish লোনওয়ার্ড অভিধান
        if let loanWord = BanglishDictionary.lookup(raw) { return loanWord }
        if onlyFirstLetterCapital(raw), let extra = AvroConverter.loanExtras[raw.lowercased()] { return extra }

        // ২) অভিধান-অগ্রাধিকার: ফোনেটিক নিয়ম (T = ট) এর আগে
        if raw != raw.lowercased(), onlyFirstLetterCapital(raw),
           let known = AvroConverter.priorityWords[raw.lowercased()] {
            return known
        }

        // ৩) Avro ফোনেটিক ইঞ্জিন
        let converted = BanglaConjunctRules.fix(engine.convert(raw, language: .bangla))

        // ৪) স্বয়ংক্রিয় সংশোধন
        if autoCorrect, let corrected = autoCorrected(raw: raw, converted: converted) {
            return corrected
        }
        return converted
    }

    /// শব্দের শুধু প্রথম অক্ষর বড় হাতের (বা পুরোটাই ছোট) হলে true; মাঝখানে ইচ্ছাকৃত বড় অক্ষর (paTa) থাকলে false
    private func onlyFirstLetterCapital(_ raw: String) -> Bool {
        let tail = String(raw.dropFirst())
        return tail == tail.lowercased()
    }

    private func containsBangla(_ text: String) -> Bool {
        return text.unicodeScalars.contains { $0.value >= 0x0980 && $0.value <= 0x09FF }
    }

    /// ইঞ্জিনের নিজস্ব অভিধানে শব্দটি আছে কি না। অভিধান-শব্দ হলে ফল সাধারণ ট্রান্সলিটারেশন থেকে আলাদা হয়;
    /// শেষে অদৃশ্য চিহ্ন (U+200B) জুড়লে অভিধান-খোঁজা ব্যর্থ হয়, তাই দুই ফলের তুলনায় ধরা যায়।
    private func isEngineDictionaryWord(_ raw: String) -> Bool {
        let lower = raw.lowercased()
        let marker = "\u{200B}"
        let direct = engine.convert(lower, language: .bangla)
        let plain = engine.convert(lower + marker, language: .bangla).replacingOccurrences(of: marker, with: "")
        return direct != plain
    }

    /// ভুল বানান হলে সবচেয়ে কাছের শব্দ; ঠিক থাকলে বা ভরসা না থাকলে nil (তখন ফোনেটিক ফলই থাকে)
    private func autoCorrected(raw: String, converted: String) -> String? {
        let letters = Array(raw)
        guard letters.count >= 4, letters.allSatisfy({ $0.isASCII && $0.isLetter }) else { return nil }
        guard onlyFirstLetterCapital(raw) else { return nil }
        guard containsBangla(converted) else { return nil }

        // ইঞ্জিনের অভিধানের শব্দ বা শব্দতালিকার শব্দ ঠিকই আছে
        if isEngineDictionaryWord(raw) { return nil }
        if DictionaryLoader.shared.contains(converted) { return nil }

        // ক) ধ্বনি-ভিত্তিক ফাজি ম্যাচ (larini → পারিনি, bool → ভুল)
        if let fuzzy = BanglaFuzzyMatcher.suggestions(for: raw, limit: 1).first, fuzzy != converted {
            return fuzzy
        }

        // খ) বাংলা শব্দতালিকায় নিকটতম শব্দ (দূরত্ব ১)
        if converted.unicodeScalars.count >= 4,
           let near = DictionaryLoader.shared.nearestWord(to: converted, maxDistance: 1),
           near != converted {
            return near
        }
        return nil
    }

    /// সাজেশন: Banglish অভিধান (প্রিফিক্স) + ইঞ্জিনের অভিধান + ফাজি ম্যাচ (larini → পারিনি, bool → ভুল) + শব্দতালিকার নিকটতম শব্দ।
    /// ফাজি ম্যাচের জন্য অন্তত একটি জায়গা সংরক্ষিত থাকে, যাতে প্রিফিক্স সাজেশনের ভিড়ে সংশোধন হারিয়ে না যায়।
    func dictionarySuggestions(for prefix: String, limit: Int = 3) -> [String] {
        var base = BanglishDictionary.suggestions(for: prefix, limit: limit)
        for item in engine.dictionarySuggestions(for: prefix, limit: limit) {
            if !base.contains(item) { base.append(item) }
        }

        var fuzzy = BanglaFuzzyMatcher.suggestions(for: prefix, limit: 2)
        if fuzzy.isEmpty, prefix.count >= 4, prefix.allSatisfy({ $0.isASCII && $0.isLetter }) {
            let phonetic = BanglaConjunctRules.fix(engine.convert(BanglaPhoneticEngine.foldCase(prefix), language: .bangla))
            if containsBangla(phonetic),
               let near = DictionaryLoader.shared.nearestWord(to: phonetic, maxDistance: 1),
               near != phonetic {
                fuzzy = [near]
            }
        }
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
    /// ভয়েসে স্বয়ংক্রিয় সংশোধন বন্ধ (বক্তার শব্দ বদলানো হয় না)।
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

        return lead + convert(core, autoCorrect: false) + trail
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
