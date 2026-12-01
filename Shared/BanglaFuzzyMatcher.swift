import Foundation

// MARK: - ফাজি ম্যাচিং (অটো-কারেক্ট সাজেশন)

/// ভুল/অসম্পূর্ণ Banglish টাইপ থেকে সবচেয়ে কাছের বাংলা শব্দ খোঁজে।
/// যেমন: larini → পারিনি (l ও p কিবোর্ডে পাশাপাশি), bool → ভুল (bhul-এর কাছাকাছি উচ্চারণ)।
///
/// পদ্ধতি: ইনপুট ও অভিধানের কী — দুটোকেই ধ্বনি-অনুযায়ী সহজ করা হয় (oo→u, bh→b, sh→s ইত্যাদি),
/// তারপর Levenshtein দূরত্ব (প্রতিস্থাপন-খরচ কমানো: কিবোর্ডে পাশাপাশি বা কাছাকাছি ধ্বনির অক্ষর ০.৫,
/// পাশাপাশি দুই অক্ষরের জায়গা বদল ০.৫, বাকি সব ১) দিয়ে মেলানো হয়।
/// ইঞ্জিনের আউটপুটের ওপর নির্ভর করে না — শুধু টাইপ করা ইংরেজি অক্ষর ও অভিধানের কী তুলনা হয়।
enum BanglaFuzzyMatcher {

    private struct Candidate {
        let chars: [Character]
        let word: String
        let rank: Int
    }

    /// এর চেয়ে ছোট ইনপুটে ফাজি চলে না (অযথা আবর্জনা সাজেশন এড়াতে)
    static let minimumInputLength = 3

    private static let transpositionCost = 0.5

    // MARK: - Public

    /// typed = বাফারের ইংরেজি অক্ষর। সবচেয়ে কাছের (কম খরচ আগে, তারপর শব্দের জনপ্রিয়তা-ক্রম) বাংলা শব্দ ফেরত দেয়।
    static func suggestions(for typed: String, limit: Int = 2) -> [String] {
        guard limit > 0 else { return [] }
        let input = Array(normalize(typed))
        guard input.count >= minimumInputLength else { return [] }
        guard input.allSatisfy({ $0.isASCII && $0.isLetter }) else { return [] }

        var matches: [(cost: Double, rank: Int, word: String)] = []
        for candidate in candidates {
            let allowed = allowedCost(forLength: candidate.chars.count)
            if Double(abs(candidate.chars.count - input.count)) > allowed { continue }
            let cost = distance(input, candidate.chars)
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

    /// ধ্বনি-অনুযায়ী সহজ রূপ: ছোট হাতের, দুই-অক্ষরের জোড়া এক অক্ষরে, পরপর একই অক্ষর একটিতে
    static func normalize(_ text: String) -> String {
        var value = text.lowercased()
        for (from, to) in digraphs {
            value = value.replacingOccurrences(of: from, with: to)
        }
        var result = ""
        var previous: Character? = nil
        for character in value {
            if character == previous { continue }
            result.append(character)
            previous = character
        }
        return result
    }

    /// ওজনযুক্ত Levenshtein (+ পাশাপাশি জায়গা-বদল)। দুটোই সহজ-করা অক্ষরের অ্যারে।
    static func distance(_ a: [Character], _ b: [Character]) -> Double {
        let n = a.count
        let m = b.count
        if n == 0 { return Double(m) }
        if m == 0 { return Double(n) }

        var d = Array(repeating: Array(repeating: 0.0, count: m + 1), count: n + 1)
        for i in 0...n { d[i][0] = Double(i) }
        for j in 0...m { d[0][j] = Double(j) }

        for i in 1...n {
            for j in 1...m {
                var best = min(
                    d[i - 1][j] + 1,
                    d[i][j - 1] + 1,
                    d[i - 1][j - 1] + substitutionCost(a[i - 1], b[j - 1])
                )
                if i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1] {
                    best = min(best, d[i - 2][j - 2] + transpositionCost)
                }
                d[i][j] = best
            }
        }
        return d[n][m]
    }

    // MARK: - Tolerance

    /// অভিধানের শব্দ যত ছোট, তত কড়া। (৩ বা কম: ০.৫; ৪–৫: ১.০; ৬+: ১.৫)
    private static func allowedCost(forLength length: Int) -> Double {
        if length <= 3 { return 0.5 }
        if length <= 5 { return 1.0 }
        return 1.5
    }

    // MARK: - Normalization / similarity tables

    private static let digraphs: [(String, String)] = [
        ("oo", "u"), ("ee", "i"), ("sh", "s"), ("ch", "c"), ("bh", "b"), ("kh", "k"),
        ("gh", "g"), ("dh", "d"), ("th", "t"), ("ph", "f"), ("jh", "j"), ("ng", "n")
    ]

    private static func pairKey(_ x: Character, _ y: Character) -> String {
        return x < y ? "\(x)\(y)" : "\(y)\(x)"
    }

    private static func substitutionCost(_ x: Character, _ y: Character) -> Double {
        if x == y { return 0 }
        return similarPairs.contains(pairKey(x, y)) ? 0.5 : 1
    }

    /// QWERTY-তে পাশাপাশি কী (ভুল টাইপ) + কাছাকাছি ধ্বনির অক্ষর
    private static let similarPairs: Set<String> = {
        var set = Set<String>()
        let rows = ["qwertyuiop", "asdfghjkl", "zxcvbnm"].map { Array($0) }
        for (r, row) in rows.enumerated() {
            for (i, character) in row.enumerated() {
                if i + 1 < row.count {
                    set.insert(BanglaFuzzyMatcher.pairKey(character, row[i + 1]))
                }
                if r + 1 < rows.count {
                    let below = rows[r + 1]
                    if i < below.count {
                        set.insert(BanglaFuzzyMatcher.pairKey(character, below[i]))
                    }
                    if i >= 1 && i - 1 < below.count {
                        set.insert(BanglaFuzzyMatcher.pairKey(character, below[i - 1]))
                    }
                }
            }
        }
        for pair in ["ou", "ie", "iy", "bv", "jz", "kq", "sc", "wo", "fp"] {
            let chars = Array(pair)
            set.insert(BanglaFuzzyMatcher.pairKey(chars[0], chars[1]))
        }
        return set
    }()

    // MARK: - Candidates (বাংলা কমন শব্দ আগে, তারপর ইংরেজি লোনওয়ার্ড)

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
}

// MARK: - বাংলা কমন শব্দ (Avro-ধাঁচের টাইপ = বাংলা)

/// "টাইপ=বাংলা" ফরম্যাট, ফাঁকা বা নতুন লাইনে আলাদা। বেশি চলতি শব্দ আগে (র‍্যাংকিংয়ে অগ্রাধিকার)।
/// নতুন শব্দ যোগ করতে শুধু এখানে লাইন বাড়ান।
enum BanglaCommonWords {

    static let raw = """
        ami=আমি tumi=তুমি apni=আপনি tui=তুই se=সে tara=তারা amra=আমরা tomra=তোমরা apnara=আপনারা eta=এটা ota=ওটা ei=এই oi=ওই
        ki=কি kena=কেন kothay=কোথায় kokhon=কখন kemon=কেমন koto=কত kon=কোন keu=কেউ kichu=কিছু sob=সব
        amar=আমার tomar=তোমার apnar=আপনার tar=তার amader=আমাদের tader=তাদের amake=আমাকে tomake=তোমাকে take=তাকে apnake=আপনাকে nijer=নিজের

        ache=আছে achi=আছি acho=আছো achen=আছেন nai=নাই hobe=হবে hoy=হয় hoyeche=হয়েছে hoyni=হয়নি hoyto=হয়তো
        korbo=করব korte=করতে korchi=করছি korechi=করেছি korini=করিনি koro=করো korun=করুন korchen=করছেন korben=করবেন
        jabo=যাব jachchi=যাচ্ছি gelam=গেলাম jao=যাও jai=যাই jaben=যাবেন ashbo=আসব esechi=এসেছি esho=এসো ashi=আসি
        dekhbo=দেখব dekhechi=দেখেছি dekho=দেখো dekhi=দেখি dekhun=দেখুন bolbo=বলব bolchi=বলছি bolechi=বলেছি bolo=বলো bolun=বলুন bolchen=বলছেন
        shunbo=শুনব shunechi=শুনেছি shono=শোনো shunun=শুনুন khabo=খাব khachchi=খাচ্ছি khai=খাই khaben=খাবেন
        parbo=পারব parini=পারিনি parchi=পারছি pari=পারি paren=পারেন pareni=পারেনি pelam=পেলাম
        nibo=নিব nilam=নিলাম nao=নাও nin=নিন dibo=দিব dilam=দিলাম dao=দাও thakbo=থাকব thakbe=থাকবে thako=থাকো
        bujhini=বুঝিনি bujhte=বুঝতে bujhi=বুঝি bujhlam=বুঝলাম jani=জানি janini=জানিনি janlam=জানলাম
        bhabchi=ভাবছি bhabo=ভাবো likhbo=লিখব porbo=পড়ব pori=পড়ি ghumabo=ঘুমাব ghumai=ঘুমাই uthbo=উঠব boshbo=বসব
        chai=চাই lagbe=লাগবে lagche=লাগছে obosshoi=অবশ্যই doya=দয়া

        bhalo=ভালো kharap=খারাপ sundor=সুন্দর bhul=ভুল thik=ঠিক shotti=সত্যি mittha=মিথ্যা notun=নতুন purono=পুরোনো boro=বড় choto=ছোট
        onek=অনেক kom=কম beshi=বেশি aro=আরও aj=আজ ajke=আজকে kal=কাল porshu=পরশু ekhon=এখন tarpor=তারপর pore=পরে age=আগে
        ekhane=এখানে okhane=ওখানে shudhu=শুধু abar=আবার ekdom=একদম khub=খুব tai=তাই kintu=কিন্তু ar=আর ba=বা jodi=যদি tahole=তাহলে karon=কারণ
        ekhono=এখনো kokhono=কখনো shobshomoy=সবসময় kothao=কোথাও kono=কোনো onno=অন্য protidin=প্রতিদিন

        bhai=ভাই bon=বোন baba=বাবা ma=মা bondhu=বন্ধু manush=মানুষ chele=ছেলে meye=মেয়ে bou=বউ bari=বাড়ি ghor=ঘর desh=দেশ shohor=শহর gram=গ্রাম
        rasta=রাস্তা dokan=দোকান bazar=বাজার taka=টাকা poisha=পয়সা kaj=কাজ somoy=সময় din=দিন raat=রাত shokal=সকাল bikel=বিকেল shondha=সন্ধ্যা dupur=দুপুর
        pani=পানি khabar=খাবার bhat=ভাত ruti=রুটি mach=মাছ mangsho=মাংস dim=ডিম cha=চা chakri=চাকরি poribar=পরিবার shikkha=শিক্ষা boi=বই kolom=কলম
        apu=আপু didi=দিদি dada=দাদা bhaiya=ভাইয়া khala=খালা chacha=চাচা mama=মামা nana=নানা nani=নানি dadu=দাদু dadi=দাদি bhabi=ভাবি

        valobasha=ভালোবাসা bhalobashi=ভালোবাসি mon=মন shukhi=সুখী dukkho=দুঃখ shanti=শান্তি shokti=শক্তি shahosh=সাহস bishwas=বিশ্বাস shopno=স্বপ্ন
        jibon=জীবন bhobishyot=ভবিষ্যৎ rag=রাগ bhoy=ভয় hashi=হাসি kanna=কান্না dorkar=দরকার prayojon=প্রয়োজন shomosha=সমস্যা shomadhan=সমাধান
        proshno=প্রশ্ন uttor=উত্তর khobor=খবর kotha=কথা golpo=গল্প gan=গান chobi=ছবি khela=খেলা porikkha=পরীক্ষা

        songe=সঙ্গে shathe=সাথে jonno=জন্য theke=থেকে porjonto=পর্যন্ত moddhe=মধ্যে upor=উপর niche=নিচে bhitore=ভিতরে bahire=বাইরে
        shamne=সামনে pichone=পিছনে kache=কাছে dure=দূরে dan=ডান bam=বাম shuru=শুরু shesh=শেষ majhe=মাঝে protham=প্রথম ekta=একটা duita=দুইটা tinta=তিনটা

        dhonnobad=ধন্যবাদ shagotom=স্বাগতম shubhechha=শুভেচ্ছা shubho=শুভ kshoma=ক্ষমা dukkhito=দুঃখিত
        alhamdulillah=আলহামদুলিল্লাহ inshallah=ইনশাআল্লাহ mashallah=মাশাআল্লাহ bismillah=বিসমিল্লাহ allah=আল্লাহ eid=ঈদ ramadan=রমজান
        bangla=বাংলা bangladesh=বাংলাদেশ dhaka=ঢাকা tangail=টাঙ্গাইল chattogram=চট্টগ্রাম sylhet=সিলেট rajshahi=রাজশাহী khulna=খুলনা
        barishal=বরিশাল rangpur=রংপুর mymensingh=ময়মনসিংহ cumilla=কুমিল্লা bogura=বগুড়া
        ek=এক dui=দুই tin=তিন char=চার pach=পাঁচ choy=ছয় shat=সাত aat=আট noy=নয় dosh=দশ lakh=লাখ hajar=হাজার koti=কোটি
        """
}
