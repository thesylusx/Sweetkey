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

// MARK: - কড়া ফাজি ম্যাচ (শুধু সাজেশন বারের জন্য)

/// `BanglaFuzzyMatcher`-এর ধ্বনি-সরলীকরণ ও ওজনযুক্ত দূরত্ব ব্যবহার করে, কিন্তু অনেক কড়া নিয়মে — যাতে সাজেশন বারে সম্পর্কহীন শব্দ না আসে:
/// - ইনপুট ও কমন-শব্দের সরলীকৃত দৈর্ঘ্য সমান হতে হবে (৭+ অক্ষরের শব্দে সর্বোচ্চ ১ তফাত);
/// - ৩ বা কম অক্ষরে শুধু হুবহু মিল (দূরত্ব ০); ৪–৬ অক্ষরে দূরত্ব ≤ ০.৫ (পাশের কী বা জায়গা-বদল, যেমন larini → parini);
///   ৭+ অক্ষরে ≤ ১.০।
/// তাই `mitar` → মিথ্যা বা `likhle` → লাইক-এর মতো ছোট-শব্দের আলগা মিল আর আসে না।
private enum TightFuzzy {

    private struct Candidate {
        let chars: [Character]
        let word: String
        let rank: Int
    }

    private static let candidates: [Candidate] = {
        var list: [Candidate] = []
        var rank = 0

        for token in BanglaCommonWords.raw.split(whereSeparator: { $0.isWhitespace }) {
            let parts = token.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: true)
            guard parts.count == 2 else { continue }
            let chars = Array(BanglaFuzzyMatcher.normalize(String(parts[0])))
            guard !chars.isEmpty else { continue }
            list.append(Candidate(chars: chars, word: String(parts[1]), rank: rank))
            rank += 1
        }

        for (english, bangla) in BanglishDictionary.allPairs() {
            let chars = Array(BanglaFuzzyMatcher.normalize(english))
            guard !chars.isEmpty else { continue }
            list.append(Candidate(chars: chars, word: bangla, rank: rank))
            rank += 1
        }
        return list
    }()

    static func suggestions(for typed: String, limit: Int) -> [String] {
        guard limit > 0 else { return [] }
        let input = Array(BanglaFuzzyMatcher.normalize(typed))
        guard input.count >= 3, input.allSatisfy({ $0.isASCII && $0.isLetter }) else { return [] }

        var matches: [(cost: Double, rank: Int, word: String)] = []
        for candidate in candidates {
            let length = candidate.chars.count
            let difference = abs(length - input.count)
            let longWord = input.count >= 7 && length >= 7
            if difference > (longWord ? 1 : 0) { continue }

            let allowed: Double
            if input.count <= 3 {
                allowed = 0
            } else if input.count <= 6 {
                allowed = 0.5
            } else {
                allowed = 1.0
            }

            let cost = BanglaFuzzyMatcher.distance(input, candidate.chars)
            if cost <= allowed {
                matches.append((cost, candidate.rank, candidate.word))
            }
        }

        matches.sort { first, second in
            if first.cost != second.cost { return first.cost < second.cost }
            return first.rank < second.rank
        }

        var result: [String] = []
        for match in matches where !result.contains(match.word) {
            result.append(match.word)
            if result.count == limit { break }
        }
        return result
    }
}

// MARK: - ইউজারের শেখানো ম্যাপিং (tyap → ট্যাপ)

enum LearnedBanglishStore {
    private static let storeKey = "sweetkey.learnedBanglish"
    private static let lock = NSLock()
    private static var cache: [String: String] =
        UserDefaults.standard.dictionary(forKey: storeKey) as? [String: String] ?? [:]

    /// হুবহু মিল আগে; না পেলে শেষের একটি 'e' বাদ দিয়ে (tyape → tyap)
    static func lookup(_ typed: String) -> String? {
        let key = typed.lowercased()
        lock.lock(); defer { lock.unlock() }
        if let hit = cache[key] { return hit }
        if key.count > 3, key.hasSuffix("e"), let hit = cache[String(key.dropLast())] { return hit }
        return nil
    }

    static func save(_ typed: String, bangla: String) {
        let key = typed.lowercased()
        guard key.count >= 2, key.allSatisfy({ $0.isASCII && $0.isLetter }) else { return }
        lock.lock(); defer { lock.unlock() }
        cache[key] = bangla
        UserDefaults.standard.set(cache, forKey: storeKey)
    }
}

// MARK: - একীভূত কনভার্টার

/// কিবোর্ড ও ভয়েস দুটোই এটা ব্যবহার করে। ক্রম (`convertWord`):
/// ক) ইউজারের শেখানো ম্যাপিং (`LearnedBanglishStore`) — সবার আগে
/// ০) অভিধান-অগ্রাধিকার: শুধু প্রথম অক্ষর বড় হাতের হলে (যেমন `Tumi`) অভিধানের শব্দ জেতে — `Tumi` = `তুমি`; `টুমি` চাইলে সাজেশন বার থেকে বাছুন
/// ১) Banglish অভিধান (default → ডিফল্ট) + `loanExtras` (auto → অটো, mobile → মোবাইল)
/// ২) Avro ইঞ্জিন (+ অবৈধ যুক্তাক্ষর ঠিক) — **এটাই চূড়ান্ত ফল**, শুধু অটো-কারেক্ট চালু থাকলে (৩) প্রযোজ্য
/// ৩) (অটো-কারেক্ট চালু + standard context) ভুল বানান সংশোধন: প্রথমে `DictionaryLoader` (শুদ্ধ-বানান তালিকা), না হলে কঙ্কাল-ইনডেক্স (`BanglishSkeletonIndex`, Step 2.3)
/// স্বয়ংক্রিয় সংশোধন (`autoCorrectEnabled`) ডিফল্টে **বন্ধ**। শুদ্ধ বানান সাজেশন বারে আসে (`dictionarySuggestions`); ইউজার ট্যাপ করলে বসে।
final class AvroConverter {

    private let engine = BanglaPhoneticEngine()

    /// true করলে স্পেস/কমিটে ভুল বানানের সংশোধন চালু হয় (ডিফল্ট: বন্ধ — Avro-র ফল যেমন আছে তেমন থাকে)
    static var autoCorrectEnabled = false

    /// "Learned word" (ইউজারের শেখানো/ব্যক্তিগত শব্দ) চেক। ডাকার জায়গা (keyboard) নিজের store-এর সাথে জুড়বে।
    /// আর্গুমেন্ট = Avro-র বাংলা ফল। true হলে auto-correct সেই শব্দ ছোঁয় না।
    static var isLearnedWord: (String) -> Bool = { _ in false }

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
        BanglishDictionary.preload()
    }

    /// একটি শব্দ রূপান্তর (কিবোর্ডের স্পেস/সাজেশন কমিট এটা ডাকে)।
    /// স্বয়ংক্রিয় সংশোধন চলে শুধু `autoCorrectEnabled == true` **এবং** `isStandardContext == true` হলে।
    /// ডিফল্ট false — caller স্পষ্ট না জানালে (URL/ইমেইল/পাসওয়ার্ড ইত্যাদি) কখনো সংশোধন হয় না।
    func convertWord(_ raw: String, isStandardContext: Bool = false) -> String {
        return convert(raw, autoCorrect: AvroConverter.autoCorrectEnabled && isStandardContext)
    }

    private func convert(_ raw: String, autoCorrect: Bool) -> String {
        guard !raw.isEmpty else { return raw }

        // ক) learned ম্যাপিং আগে (tyap / tyape → ট্যাপ)
        if let learned = LearnedBanglishStore.lookup(raw) { return learned }

        // ০) অভিধান-অগ্রাধিকার: ফোনেটিক নিয়ম (T = ট) এর আগে — Tumi = তুমি
        if raw != raw.lowercased(), onlyFirstLetterCapital(raw),
           let known = AvroConverter.priorityWords[raw.lowercased()] {
            return known
        }

        // ১) Banglish লোনওয়ার্ড অভিধান
        if let loanWord = BanglishDictionary.lookup(raw) { return loanWord }
        if onlyFirstLetterCapital(raw), let extra = AvroConverter.loanExtras[raw.lowercased()] { return extra }

        // ২) Avro ফোনেটিক ইঞ্জিন
        let converted = BanglaConjunctRules.fix(engine.convert(raw, language: .bangla))

        // ঐচ্ছিক (ডিফল্ট বন্ধ) সংশোধন: আগে শুদ্ধ-বানান তালিকা, তারপর কঙ্কাল-ইনডেক্স
        if autoCorrect {
            if let corrected = autoCorrected(raw: raw, converted: converted) { return corrected }
            if let corrected = skeletonCorrected(raw: raw, converted: converted) { return corrected }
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

    /// (শুধু `autoCorrectEnabled = true` ও standard context হলে) `DictionaryLoader.getBestAutoCorrection` যা দেয় তা; নইলে nil (ফোনেটিক ফলই থাকে)।
    /// খরচ ≤ ০.৪ ও ফ্রিকোয়েন্সিতে ১০× এগিয়ে থাকা একক প্রার্থী ছাড়া কিছু বদলায় না। learned word কখনো বদলায় না।
    private func autoCorrected(raw: String, converted: String) -> String? {
        let letters = Array(raw)
        guard letters.count >= 4, letters.allSatisfy({ $0.isASCII && $0.isLetter }) else { return nil }
        guard onlyFirstLetterCapital(raw) else { return nil }
        guard containsBangla(converted) else { return nil }

        if isEngineDictionaryWord(raw) { return nil }
        if DictionaryLoader.shared.contains(converted) { return nil }
        if AvroConverter.isLearnedWord(converted) { return nil }

        return DictionaryLoader.shared.getBestAutoCorrection(for: converted)
    }

    /// Step 2.3: ভুল/এলোমেলো Banglish বানান (karekt/karkt/kartekt → কারেক্ট) — `BanglishSkeletonIndex` দিয়ে।
    /// `autoCorrected`-এর সব সুরক্ষা একই: ≥৪ ইংরেজি অক্ষর, মাঝখানে ইচ্ছাকৃত বড় হাতের অক্ষর নেই (paTa), Avro-র ফল ইঞ্জিন/শব্দতালিকার চেনা শব্দ নয়,
    /// learned word নয়। তার ওপর কড়া শর্ত: সেরা প্রার্থীর স্কোর < ০.৪৫ **এবং** দ্বিতীয়টির চেয়ে কমপক্ষে ০.৩ এগিয়ে (দ্ব্যর্থক হলে কিছু বদলায় না)।
    /// ইনডেক্স তখনও তৈরি না হলে (প্রথম শব্দ) প্রথম ডাকে অল্প অপেক্ষা হতে পারে; `refreshSuggestions` আগেভাগে তৈরি শুরু করে রাখে।
    private func skeletonCorrected(raw: String, converted: String) -> String? {
        let letters = Array(raw)
        guard letters.count >= 4, letters.allSatisfy({ $0.isASCII && $0.isLetter }) else { return nil }
        guard onlyFirstLetterCapital(raw) else { return nil }
        guard containsBangla(converted) else { return nil }

        if isEngineDictionaryWord(raw) { return nil }
        if DictionaryLoader.shared.contains(converted) { return nil }
        if AvroConverter.isLearnedWord(converted) { return nil }

        let found = BanglishSkeletonIndex.ranked(for: raw, limit: 2)
        guard let best = found.first, best.score < 0.45 else { return nil }
        if found.count > 1, found[1].score - best.score < 0.3 { return nil }
        return best.word
    }

    /// `Tumi`-র মতো শব্দে অভিধানের ফল (তুমি) প্রধান; ফোনেটিক বিকল্প (টুমি) সাজেশন বারে দেখানোর জন্য
    private func capitalPhoneticAlternative(for raw: String) -> String? {
        guard let first = raw.first, first.isUppercase, onlyFirstLetterCapital(raw),
              AvroConverter.priorityWords[raw.lowercased()] != nil else { return nil }
        let phonetic = BanglaConjunctRules.fix(engine.convert(raw, language: .bangla))
        return containsBangla(phonetic) ? phonetic : nil
    }

    /// সাজেশন (প্রথম জায়গা কিবোর্ড নিজে Avro-র ফল দেয়): Banglish/ইঞ্জিন প্রিফিক্স + কড়া ধ্বনি-মিল (larini → পারিনি)
    /// + **শব্দতালিকা থেকে শুদ্ধ বানান** (kibord → কিবোর্ড: কার-চিহ্ন/সমধ্বনির ভুল ধরে) + শব্দ সম্পূর্ণ (likh → লিখলে)
    /// + (Tumi হলে) ফোনেটিক বিকল্প (টুমি)। সম্পর্কহীন শব্দ আর যোগ হয় না। কোনো শব্দ নিজে বদলায় না — ইউজার ট্যাপ করলে বসে।
    func dictionarySuggestions(for prefix: String, limit: Int = 3) -> [String] {
        var base = BanglishDictionary.suggestions(for: prefix, limit: limit)
        for item in engine.dictionarySuggestions(for: prefix, limit: limit) {
            if !base.contains(item) { base.append(item) }
        }

        var extras = TightFuzzy.suggestions(for: prefix, limit: 2)

        let converted = convert(prefix, autoCorrect: false)
        if containsBangla(converted) {
            let loader = DictionaryLoader.shared
            for item in loader.phoneticSuggestions(for: converted, limit: 2) where !extras.contains(item) && item != converted {
                extras.append(item)
            }
            for item in loader.completions(forPrefix: converted, limit: 2) where !extras.contains(item) && item != converted {
                extras.append(item)
            }
        }
        if let alternative = capitalPhoneticAlternative(for: prefix), !extras.contains(alternative) {
            extras.append(alternative)
        }
        let reserved = min(extras.count, 2)

        var result: [String] = []
        for item in base where result.count < limit - reserved && !result.contains(item) {
            result.append(item)
        }
        for item in extras where result.count < limit && !result.contains(item) {
            result.append(item)
        }
        for item in base where result.count < limit && !result.contains(item) {
            result.append(item)
        }
        return Array(result.prefix(limit))
    }

    /// পরের-শব্দ অনুমান (`bn_bigrams.txt`)। ফাইল stream করে পড়া হয় (পুরোটা RAM-এ নয়), ছোট cache আছে;
    /// ফাইল না থাকলে খালি array। ফাইল-স্ক্যান হয় বলে main thread-এর বাইরে ডাকা ভালো।
    func getNextWordPredictions(for previousWord: String, limit: Int = 3) -> [String] {
        return BigramPredictor.predictions(for: previousWord, limit: limit)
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
