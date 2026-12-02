import Foundation

/// Avro-style English → Bangla phonetic engine (Sweetkey)
/// - case নিয়ম: `T`=ট, `t`=ত (শব্দের শুরুতে T/D/N/R বড় হাতের হলে Avro-র মতোই থাকে); বাকি অক্ষরে শব্দের প্রথম বড় হাতের অক্ষর বা পুরো-বড়-হাতের শব্দ ছোট ধরা হয়
/// - স্বরবর্ণ/কার, ব্যঞ্জনবর্ণ, যুক্তাক্ষর, হসন্ত, রেফ, য-ফলা, ব-ফলা, র-ফলা
/// - সাধারণ শব্দের জন্য স্মার্ট অভিধান
/// - গিবরিশ গার্ড: অভিধানে নেই এবং ধ্বনিগতভাবে অসম্ভব ইনপুট বাংলায় না গিয়ে ইংরেজিই থাকে
final class BanglaPhoneticEngine {

    enum Language { case bangla, english }

    /// বাফারে ASCII ডিজিট এলে বাংলা ডিজিটে রূপান্তর হবে
    var convertDigits = true

    private var customWords: [String: String] = [:]

    // MARK: - Case folding

    /// true করলে পুরো ইনপুট সবখানে ছোট হাতের ধরা হয় (মাঝখানের বড় হাতের অক্ষরও ছোট হয়ে যায়)।
    /// তখন ট ঠ ড ঢ ণ ষ ঊ ঈ ঔ ঐ ঙ ঞ ৎ বড় হাতের অক্ষর দিয়ে আর লেখা যাবে না।
    /// false (ডিফল্ট): শব্দের প্রথম অক্ষর (Shift একবার) এবং পুরো-বড়-হাতের শব্দ (Caps) ছোট হাতের ধরা হয় —
    /// কিন্তু প্রথম অক্ষর T/D/N/R হলে নয় (T=ট, D=ড, N=ণ, R=ড়); শব্দের মাঝখানের ইচ্ছাকৃত বড় হাতের অক্ষর (যেমন paTa) Avro নিয়মেই থাকে।
    static let strictCaseFold = false

    /// শব্দের শুরুতে বড় হাতের যে অক্ষরগুলো ছোট করা হয় না, কারণ Avro-তে সেগুলোর আলাদা (মূর্ধন্য) অর্থ আছে
    private static let caseSignificantFirst: Set<Character> = ["T", "D", "N", "R"]

    /// কিবোর্ড ও ইঞ্জিন দুটোই এটা ব্যবহার করে, যাতে `Ami` আর `ami` একই ফল দেয় এবং `T`/`t` আলাদা থাকে
    static func foldCase(_ input: String) -> String {
        if strictCaseFold { return input.lowercased() }
        let letters = input.filter { $0.isLetter }
        guard !letters.isEmpty else { return input }
        // Caps: সব অক্ষর বড় হাতের (একাধিক অক্ষর) -> পুরোটা ছোট
        if letters.count > 1 && letters.allSatisfy({ $0.isUppercase }) {
            return input.lowercased()
        }
        // Shift একবার: প্রথম অক্ষর বড় হাতের -> ছোট; তবে T/D/N/R হলে যেমন আছে তেমন (Taka = টাকা)
        guard let first = input.first, first.isUppercase else { return input }
        if caseSignificantFirst.contains(first) { return input }
        return String(first).lowercased() + String(input.dropFirst())
    }

    // MARK: - Gibberish guard

    /// অভিধান-বহির্ভূত শব্দের সর্বোচ্চ অক্ষর সংখ্যা
    private static let maxPlausibleLength = 24
    /// একটানা সর্বোচ্চ কয়টি ব্যঞ্জন-ইউনিট (kh, gh, ch, jh, th, dh, ph, bh, sh, ng, rh এক ইউনিট) পরপর থাকতে পারে
    private static let maxConsonantCluster = 3

    /// ইনপুট বাংলা ধ্বনির মতো দেখায় কি না। `akdbhsbajsbjsjs`-এর মতো ব্যঞ্জনের লম্বা সারি, অতিদীর্ঘ শব্দ বা
    /// একই ব্যঞ্জন ৩+ বার পরপর থাকলে false — তখন বাংলায় রূপান্তর হয় না।
    static func isPlausibleWord(_ input: String) -> Bool {
        let chars = Array(input.lowercased())
        let vowels: Set<Character> = ["a", "e", "i", "o", "u"]
        let digraphs: Set<String> = ["kh", "gh", "ch", "jh", "th", "dh", "ph", "bh", "sh", "ng", "rh"]

        var letterCount = 0
        var cluster = 0
        var repeatCount = 1
        var previous: Character? = nil
        var i = 0

        while i < chars.count {
            let ch = chars[i]

            // অক্ষর ছাড়া যেকোনো কিছু (ডিজিট, চিহ্ন) সারি ভাঙে
            guard ch.isASCII, ch.isLetter else {
                cluster = 0
                repeatCount = 1
                previous = nil
                i += 1
                continue
            }

            letterCount += 1
            if letterCount > maxPlausibleLength { return false }

            if let prev = previous, prev == ch { repeatCount += 1 } else { repeatCount = 1 }
            previous = ch
            if repeatCount >= 3 && !vowels.contains(ch) { return false }

            if vowels.contains(ch) {
                cluster = 0
                i += 1
                continue
            }

            // ব্যঞ্জন; দুই অক্ষরের (kh, sh ইত্যাদি) জোড়া এক ইউনিট
            var step = 1
            if i + 1 < chars.count, digraphs.contains(String([ch, chars[i + 1]])) {
                step = 2
                letterCount += 1
                previous = chars[i + 1]
                repeatCount = 1
            }
            cluster += 1
            if cluster > maxConsonantCluster { return false }
            i += step
        }
        return true
    }

    // MARK: - Public API

    func convert(_ input: String, language: Language) -> String {
        switch language {
        case .english: return input
        case .bangla:  return phoneticConvert(input)
        }
    }

    /// রানটাইমে নিজের শব্দ যোগ করার জন্য (যেমন: addCustomWord("sweetkey", bangla: "সুইটকি"))
    func addCustomWord(_ latin: String, bangla: String) {
        let key = latin.lowercased()
        guard !key.isEmpty, !bangla.isEmpty else { return }
        customWords[key] = bangla
    }

    /// অভিধান থেকে prefix-ভিত্তিক বাংলা সাজেশন (Suggestion bar-এ ব্যবহারের জন্য)
    func dictionarySuggestions(for prefix: String, limit: Int = 3) -> [String] {
        let key = prefix.lowercased()
        guard key.count >= 2 else { return [] }
        var matches: [(String, String)] = []
        for (latin, bangla) in customWords where latin.hasPrefix(key) && latin != key {
            matches.append((latin, bangla))
        }
        for (latin, bangla) in BanglaPhoneticEngine.dictionary where latin.hasPrefix(key) && latin != key {
            matches.append((latin, bangla))
        }
        let sorted = matches.sorted { a, b in
            a.0.count != b.0.count ? a.0.count < b.0.count : a.0 < b.0
        }
        var seen = Set<String>()
        var result: [String] = []
        for (_, bangla) in sorted where !seen.contains(bangla) {
            seen.insert(bangla)
            result.append(bangla)
            if result.count == limit { break }
        }
        return result
    }

    // MARK: - Core

    private func phoneticConvert(_ raw: String) -> String {
        guard !raw.isEmpty else { return raw }
        // case নিয়ম: Ami/AMI -> ami; Taka -> Taka (T = ট), taka -> taka (t = ত)
        let input = BanglaPhoneticEngine.foldCase(raw)
        if let word = dictionaryLookup(input) { return word }
        // গিবরিশ গার্ড: অভিধানে নেই + ধ্বনিগতভাবে অসম্ভব -> বাংলা যুক্তাক্ষরের জঞ্জাল না বানিয়ে ইংরেজিই থাকে
        guard BanglaPhoneticEngine.isPlausibleWord(input) else { return raw }
        return postProcess(transliterate(input))
    }

    /// শুধু পুরো-ছোট-হাতের (ফোল্ড করার পর) শব্দ অভিধানে খোঁজা হয়।
    /// কোনো বড় হাতের অক্ষর (যেমন Taka-র T, বা মাঝখানে tOmar, OI) থাকলে অভিধান বাদ, Avro rule চলবে — তাই T সবসময় ট।
    private func dictionaryLookup(_ input: String) -> String? {
        guard input == input.lowercased() else { return nil }
        return customWords[input] ?? BanglaPhoneticEngine.dictionary[input]
    }

    private enum Prev { case none, vowel, sign, hasanta, consonant, ra }

    private func transliterate(_ input: String) -> String {
        let chars = Array(input)
        let hasanta = BanglaPhoneticEngine.hasanta
        var out = ""
        var prev = Prev.none
        var i = 0

        while i < chars.count {
            let ch = chars[i]

            // ডিজিট
            if convertDigits, ch.isASCII, let v = ch.wholeNumberValue {
                out += BanglaPhoneticEngine.banglaDigits[v]
                prev = .none
                i += 1
                continue
            }

            guard let match = matchToken(chars, at: i) else {
                out.append(ch)          // অচেনা অক্ষর যেমন আছে তেমন
                prev = .none
                i += 1
                continue
            }

            var token = match.token
            var length = match.length

            // "rr" শুধু ব্যঞ্জনের আগে রেফ; নইলে সাধারণ 'r'
            if case .reph = token, !startsWithConsonant(chars, at: i + length) {
                token = .plainRa
                length = 1
            }

            switch token {

            case .vowel(let independent, let kar):
                out += (prev == .consonant || prev == .ra) ? kar : independent
                prev = .vowel

            case .inherentO:
                switch prev {
                case .consonant, .ra: break          // ব্যঞ্জনের পর 'o' = নীরব, কিন্তু যুক্তাক্ষর আটকায়
                case .vowel:          out += "ও"
                default:              out += "অ"
                }
                prev = .vowel

            case .consonant(let text):
                if prev == .consonant { out += hasanta }   // স্বয়ংক্রিয় যুক্তাক্ষর
                out += text
                prev = .consonant

            case .plainRa:
                if prev == .consonant { out += hasanta }   // র-ফলা (pr → প্র)
                out += "র"
                prev = .ra                                 // র-এর পর ব্যঞ্জন জোড়া লাগে না

            case .reph:
                if prev == .consonant { out += hasanta }
                out += "র" + hasanta                       // রেফ: পরের ব্যঞ্জন সরাসরি বসবে
                prev = .hasanta

            case .ya:
                switch prev {
                case .consonant, .ra:
                    out += hasanta + "য"                   // য-ফলা
                case .hasanta:
                    out += "য"
                default:
                    out += "\u{09DF}"                      // য়
                }
                prev = .consonant

            case .wa:
                switch prev {
                case .consonant, .ra:
                    out += hasanta + "ব"                   // ব-ফলা
                    prev = .consonant
                case .hasanta:
                    out += "ব"
                    prev = .consonant
                default:
                    out += "ও"
                    prev = .vowel
                }

            case .sign(let mark):
                out += mark
                prev = .sign

            case .hasantaMark:
                out += hasanta
                prev = .hasanta
            }

            i += length
        }
        return out
    }

    // MARK: - Token matching

    private func matchToken(_ chars: [Character], at index: Int) -> (token: Token, length: Int)? {
        let maxLen = min(BanglaPhoneticEngine.maxKeyLength, chars.count - index)
        guard maxLen > 0 else { return nil }

        // ধাপ ১: case মিলিয়ে দীর্ঘতম ম্যাচ
        for len in stride(from: maxLen, through: 1, by: -1) {
            let key = String(chars[index..<(index + len)])
            if let token = BanglaPhoneticEngine.tokenTable[key] { return (token, len) }
        }
        // ধাপ ২: বড় হাতের অক্ষরের জন্য lowercase fallback (যেমন "Ami", "Kh")
        for len in stride(from: maxLen, through: 1, by: -1) {
            let key = String(chars[index..<(index + len)]).lowercased()
            if let token = BanglaPhoneticEngine.tokenTable[key] { return (token, len) }
        }
        return nil
    }

    private func startsWithConsonant(_ chars: [Character], at index: Int) -> Bool {
        guard index < chars.count, let match = matchToken(chars, at: index) else { return false }
        switch match.token {
        case .consonant, .plainRa, .ya, .wa: return true
        default: return false
        }
    }

    private func postProcess(_ text: String) -> String {
        let h = BanglaPhoneticEngine.hasanta
        var result = text
        while result.contains(h + h) {
            result = result.replacingOccurrences(of: h + h, with: h)
        }
        return result
    }

    // MARK: - Tables

    private enum Token {
        case vowel(String, String)      // (স্বরবর্ণ, কার)
        case inherentO                  // 'o'
        case consonant(String)          // ব্যঞ্জন বা তৈরি যুক্তাক্ষর
        case plainRa                    // 'r'
        case reph                       // 'rr' (ব্যঞ্জনের আগে)
        case ya                         // 'y'
        case wa                         // 'w'
        case sign(String)               // ং ঃ ঁ ৎ
        case hasantaMark                // ,,  অথবা \
    }

    private static let hasanta = "\u{09CD}"
    private static let banglaDigits = ["০", "১", "২", "৩", "৪", "৫", "৬", "৭", "৮", "৯"]

    private static let maxKeyLength: Int = {
        return tokenTable.keys.map { $0.count }.max() ?? 1
    }()

    private static let tokenTable: [String: Token] = {
        let h = BanglaPhoneticEngine.hasanta
        var t: [String: Token] = [:]

        // স্বরবর্ণ ও কার
        t["o"] = .inherentO
        t["a"]  = .vowel("আ", "া")
        t["i"]  = .vowel("ই", "ি")
        t["I"]  = .vowel("ঈ", "ী")
        t["ii"] = .vowel("ঈ", "ী")
        t["ee"] = .vowel("ঈ", "ী")
        t["u"]  = .vowel("উ", "ু")
        t["oo"] = .vowel("উ", "ু")
        t["U"]  = .vowel("ঊ", "ূ")
        t["uu"] = .vowel("ঊ", "ূ")
        t["e"]  = .vowel("এ", "ে")
        t["oi"] = .vowel("ঐ", "ৈ")
        t["OI"] = .vowel("ঐ", "ৈ")
        t["ou"] = .vowel("ঔ", "ৌ")
        t["OU"] = .vowel("ঔ", "ৌ")
        t["O"]  = .vowel("ও", "ো")
        t["rri"] = .vowel("ঋ", "ৃ")

        // ব্যঞ্জনবর্ণ
        let consonants: [(String, String)] = [
            ("k", "ক"), ("kh", "খ"), ("g", "গ"), ("gh", "ঘ"), ("Ng", "ঙ"),
            ("c", "চ"), ("ch", "ছ"), ("j", "জ"), ("jh", "ঝ"), ("NG", "ঞ"),
            ("T", "ট"), ("Th", "ঠ"), ("D", "ড"), ("Dh", "ঢ"), ("N", "ণ"),
            ("t", "ত"), ("th", "থ"), ("d", "দ"), ("dh", "ধ"), ("n", "ন"),
            ("p", "প"), ("ph", "ফ"), ("f", "ফ"), ("b", "ব"), ("bh", "ভ"), ("v", "ভ"), ("m", "ম"),
            ("z", "য"), ("Z", "য"), ("J", "জ"),
            ("l", "ল"), ("sh", "শ"), ("S", "শ"), ("Sh", "ষ"), ("s", "স"), ("h", "হ"),
            ("R", "\u{09DC}"),      // ড়
            ("Rh", "\u{09DD}"),     // ঢ়
            ("Y", "\u{09DF}"),      // য়
            ("q", "ক")
        ]
        for (key, value) in consonants { t[key] = .consonant(value) }

        // তৈরি যুক্তাক্ষর (হসন্ত দিয়ে জোড়া)
        let clusters: [(String, [String])] = [
            ("kkh", ["ক", "ষ"]), ("kSh", ["ক", "ষ"]), ("ksh", ["ক", "ষ"]),   // ক্ষ
            ("jNG", ["জ", "ঞ"]), ("GG", ["জ", "ঞ"]), ("gy", ["জ", "ঞ"]),     // জ্ঞ
            ("ngkh", ["ঙ", "খ"]), ("nggh", ["ঙ", "ঘ"]),                      // ঙ্খ, ঙ্ঘ
            ("ngk", ["ঙ", "ক"]), ("ngg", ["ঙ", "গ"]),                        // ঙ্ক, ঙ্গ
            ("nch", ["ঞ", "ছ"]), ("nc", ["ঞ", "চ"]),                         // ঞ্ছ, ঞ্চ
            ("njh", ["ঞ", "ঝ"]), ("nj", ["ঞ", "জ"]),                         // ঞ্ঝ, ঞ্জ
            ("x", ["ক", "স"])                                                // ক্স
        ]
        for (key, parts) in clusters { t[key] = .consonant(parts.joined(separator: h)) }

        // ং ঃ ঁ ৎ
        t["ng"]  = .sign("ং")
        t[":"]   = .sign("ঃ")
        t["^"]   = .sign("ঁ")
        t["qq"]  = .sign("ঁ")
        t["t``"] = .sign("ৎ")
        t["TH"]  = .sign("ৎ")

        // হসন্ত (সরাসরি)
        t[",,"]  = .hasantaMark
        t["\\"]  = .hasantaMark

        // র, রেফ, য, ব (প্রসঙ্গ অনুযায়ী আচরণ বদলায়)
        t["r"]  = .plainRa
        t["rr"] = .reph
        t["y"]  = .ya
        t["w"]  = .wa

        return t
    }()

    // MARK: - স্মার্ট অভিধান

    private static let dictionary: [String: String] = {
        let pairs: [(String, String)] = [
            // সর্বনাম
            ("ami", "আমি"), ("tumi", "তুমি"), ("tui", "তুই"), ("apni", "আপনি"), ("se", "সে"),
            ("tara", "তারা"), ("amra", "আমরা"), ("tomra", "তোমরা"), ("apnara", "আপনারা"),
            ("amar", "আমার"), ("tomar", "তোমার"), ("tor", "তোর"), ("apnar", "আপনার"), ("tar", "তার"),
            ("amader", "আমাদের"), ("tomader", "তোমাদের"), ("tader", "তাদের"),
            ("amake", "আমাকে"), ("tomake", "তোমাকে"), ("apnake", "আপনাকে"), ("take", "তাকে"),
            ("eta", "এটা"), ("eti", "এটি"), ("ota", "ওটা"), ("seta", "সেটা"), ("ei", "এই"), ("oi", "ওই"),

            // প্রশ্ন
            ("ki", "কি"), ("kemon", "কেমন"), ("keno", "কেন"), ("kothay", "কোথায়"), ("kokhon", "কখন"),
            ("kobe", "কবে"), ("ke", "কে"), ("kara", "কারা"), ("kon", "কোন"), ("koto", "কত"),
            ("kibhabe", "কীভাবে"), ("kivabe", "কীভাবে"),

            // ক্রিয়া
            ("korbo", "করবো"), ("korte", "করতে"), ("kore", "করে"), ("korechi", "করেছি"), ("koreche", "করেছে"),
            ("korchi", "করছি"), ("korcho", "করছো"), ("kori", "করি"), ("koro", "করো"), ("korun", "করুন"), ("korbe", "করবে"),
            ("hobe", "হবে"), ("hobo", "হবো"), ("hoy", "হয়"), ("hoyeche", "হয়েছে"), ("hocche", "হচ্ছে"),
            ("hoyni", "হয়নি"), ("holo", "হলো"),
            ("jabo", "যাবো"), ("jabe", "যাবে"), ("jai", "যাই"), ("jacchi", "যাচ্ছি"), ("jacche", "যাচ্ছে"),
            ("gelo", "গেলো"), ("gechi", "গেছি"), ("geche", "গেছে"),
            ("asbo", "আসবো"), ("ashbo", "আসবো"), ("asbe", "আসবে"), ("ashi", "আসি"), ("esho", "এসো"),
            ("esechi", "এসেছি"), ("eseche", "এসেছে"), ("aschi", "আসছি"),
            ("dekhbo", "দেখবো"), ("dekho", "দেখো"), ("dekhi", "দেখি"), ("dekhechi", "দেখেছি"),
            ("bolbo", "বলবো"), ("bolo", "বলো"), ("boli", "বলি"), ("bolechi", "বলেছি"), ("bolte", "বলতে"),
            ("bojhbo", "বোঝবো"), ("bujhbo", "বুঝবো"), ("bujhi", "বুঝি"), ("bujhte", "বুঝতে"),
            ("bujhechi", "বুঝেছি"), ("bujhlam", "বুঝলাম"),
            ("jani", "জানি"), ("janbo", "জানবো"), ("jante", "জানতে"),
            ("khabo", "খাবো"), ("khai", "খাই"), ("kheyechi", "খেয়েছি"),
            ("likhbo", "লিখবো"), ("likhi", "লিখি"), ("porbo", "পড়বো"), ("pori", "পড়ি"), ("porchi", "পড়ছি"),
            ("achi", "আছি"), ("acho", "আছো"), ("ache", "আছে"), ("achen", "আছেন"),
            ("nei", "নেই"), ("nai", "নাই"), ("na", "না"), ("hya", "হ্যাঁ"), ("hyan", "হ্যাঁ"),

            // বিশেষণ, ক্রিয়াবিশেষণ, অব্যয়
            ("valo", "ভালো"), ("bhalo", "ভালো"), ("bhalobasha", "ভালোবাসা"), ("bhalobashi", "ভালোবাসি"),
            ("kharap", "খারাপ"), ("sundor", "সুন্দর"), ("shundor", "সুন্দর"),
            ("onek", "অনেক"), ("khub", "খুব"), ("ektu", "একটু"), ("ekdom", "একদম"),
            ("ekhon", "এখন"), ("tokhon", "তখন"), ("pore", "পরে"), ("age", "আগে"),
            ("ekhane", "এখানে"), ("okhane", "ওখানে"), ("sekhane", "সেখানে"),
            ("kintu", "কিন্তু"), ("ar", "আর"), ("ba", "বা"), ("o", "ও"), ("ebong", "এবং"), ("tobe", "তবে"),
            ("jodi", "যদি"), ("tahole", "তাহলে"), ("karon", "কারণ"), ("tai", "তাই"),
            ("sudhu", "শুধু"), ("shudhu", "শুধু"), ("sob", "সব"), ("shob", "সব"),
            ("kichu", "কিছু"), ("kono", "কোনো"), ("ekta", "একটা"), ("ekti", "একটি"), ("duto", "দুটো"),
            ("taratari", "তাড়াতাড়ি"), ("dhire", "ধীরে"), ("abar", "আবার"),
            ("notun", "নতুন"), ("purono", "পুরোনো"), ("boro", "বড়"), ("choto", "ছোট"),
            ("thik", "ঠিক"), ("theek", "ঠিক"), ("bondho", "বন্ধ"), ("khola", "খোলা"),
            ("ek", "এক"), ("dui", "দুই"), ("tin", "তিন"), ("char", "চার"), ("panch", "পাঁচ"), ("dosh", "দশ"),

            // সময়
            ("aj", "আজ"), ("aaj", "আজ"), ("kal", "কাল"), ("porshu", "পরশু"), ("din", "দিন"), ("rat", "রাত"),
            ("shokal", "সকাল"), ("sokal", "সকাল"), ("dupur", "দুপুর"), ("bikel", "বিকেল"),
            ("sondha", "সন্ধ্যা"), ("shomoy", "সময়"), ("somoy", "সময়"),

            // সম্পর্ক ও মানুষ
            ("bhai", "ভাই"), ("bon", "বোন"), ("apu", "আপু"), ("apa", "আপা"), ("amma", "আম্মা"), ("abba", "আব্বা"),
            ("baba", "বাবা"), ("ma", "মা"), ("dada", "দাদা"), ("dadu", "দাদু"), ("nanu", "নানু"),
            ("chacha", "চাচা"), ("mama", "মামা"), ("khala", "খালা"), ("fupu", "ফুপু"),
            ("bondhu", "বন্ধু"), ("bandhobi", "বান্ধবী"), ("shikkhok", "শিক্ষক"),
            ("chhele", "ছেলে"), ("meye", "মেয়ে"), ("manush", "মানুষ"), ("bou", "বউ"), ("shami", "স্বামী"), ("stri", "স্ত্রী"),

            // সৌজন্য ও ধর্মীয়
            ("dhonnobad", "ধন্যবাদ"), ("dhanyabad", "ধন্যবাদ"), ("salam", "সালাম"),
            ("assalamualaikum", "আসসালামু আলাইকুম"), ("nomoshkar", "নমস্কার"),
            ("shubho", "শুভ"), ("shubhechha", "শুভেচ্ছা"), ("swagotom", "স্বাগতম"),
            ("khoma", "ক্ষমা"), ("dukkhito", "দুঃখিত"),
            ("allah", "আল্লাহ"), ("bismillah", "বিসমিল্লাহ"), ("inshallah", "ইনশাআল্লাহ"),
            ("alhamdulillah", "আলহামদুলিল্লাহ"), ("mashallah", "মাশাআল্লাহ"),

            // স্থান ও জিনিস
            ("bangla", "বাংলা"), ("bangladesh", "বাংলাদেশ"), ("bangali", "বাঙালি"),
            ("dhaka", "ঢাকা"), ("tangail", "টাঙ্গাইল"), ("chattogram", "চট্টগ্রাম"),
            ("desh", "দেশ"), ("bari", "বাড়ি"), ("basa", "বাসা"), ("ghor", "ঘর"), ("kaj", "কাজ"),
            ("taka", "টাকা"), ("pani", "পানি"), ("bhat", "ভাত"), ("ruti", "রুটি"), ("cha", "চা"),

            // ইংরেজি/প্রযুক্তি শব্দ
            ("school", "স্কুল"), ("college", "কলেজ"), ("university", "ইউনিভার্সিটি"),
            ("mobile", "মোবাইল"), ("phone", "ফোন"), ("computer", "কম্পিউটার"), ("laptop", "ল্যাপটপ"),
            ("internet", "ইন্টারনেট"), ("online", "অনলাইন"), ("offline", "অফলাইন"),
            ("facebook", "ফেসবুক"), ("youtube", "ইউটিউব"), ("google", "গুগল"), ("whatsapp", "হোয়াটসঅ্যাপ"),
            ("messenger", "মেসেঞ্জার"), ("instagram", "ইনস্টাগ্রাম"), ("telegram", "টেলিগ্রাম"),
            ("video", "ভিডিও"), ("photo", "ফটো"), ("game", "গেম"), ("app", "অ্যাপ"),
            ("hello", "হ্যালো"), ("hi", "হাই"), ("bye", "বাই"), ("ok", "ওকে"), ("coffee", "কফি")
        ]
        return Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }()
}
