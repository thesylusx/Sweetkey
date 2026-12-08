import Foundation

/// ভুল/এলোমেলো Banglish বানান থেকে শুদ্ধ বাংলা শব্দ খোঁজার ইনডেক্স (Step 2.1)।
///
/// পদ্ধতি (SymSpell-ধাঁচ, "ধ্বনি-কঙ্কাল" কী-এর ওপর):
/// ১) টাইপ করা ইংরেজি ও অভিধানের key দুটোকেই একই "canonical" রূপে আনা হয়: ছোট হাতের, kh/gh/jh/th/dh/bh/ph → এক অক্ষর,
///    sh→s, c/q→k, z→j, v→b, f→p, x→s, w→u, দ্বিত্ব অক্ষর এক।
/// ২) canonical থেকে "কঙ্কাল": স্বরবর্ণ বাদ (শুরুর স্বর একটি 'a' চিহ্ন), স্বরের পরের y বাদ।
///    যেমন karekt → krkt, karkt → krkt, kartekt → krtkt (১ অক্ষর দূরে)।
/// ৩) কঙ্কালগুলোর hash-এর ওপর delete-index (এক অক্ষর বাদ দিয়ে) — তাই কঙ্কালের দূরত্ব ≤ ১ প্রার্থী ব্রুট-ফোর্স ছাড়াই মেলে।
/// ৪) প্রার্থী র‍্যাংক: স্বরবর্ণসহ ওজনযুক্ত দূরত্ব − ০.৩·log10(১+frequency)। বেশি চলতি শব্দ ও কাছের বানান আগে।
///
/// মেমোরি: ফাইল mmap করা থাকে (পুরো ফাইল String হয় না); প্রতি এন্ট্রির জন্য শুধু ১৬ বাইটের একটি জোড়া।
/// কোনো String/অ্যারে প্রতি শব্দে রাখা হয় না — বাংলা শব্দ খোঁজার সময় `BanglishDictionary.lookup` দিয়ে আনা হয়।
/// প্রথম ব্যবহারে একবারই তৈরি হয় (thread-safe lazy static); `preload()` ব্যাকগ্রাউন্ডে আগেভাগে বানায়।
/// ফাইল না থাকলে সব কোয়েরি খালি ফেরত দেয়, ক্র্যাশ করে না।
enum BanglishSkeletonIndex {

    private final class BundleToken {}

    /// banglish_dict.txt-এর একটি লাইন: কঙ্কালের hash, লাইনের শুরুর বাইট-অফসেট, frequency
    private struct Pair {
        var hash: UInt64
        var off: UInt32
        var freq: Int32
    }

    /// delete-index এন্ট্রি: (কঙ্কাল বা তার এক-অক্ষর-বাদ রূপের hash) → কঙ্কাল-গ্রুপ
    private struct Del {
        var key: UInt32
        var group: Int32
    }

    private final class Storage {
        var data = Data()
        var pairs: [Pair] = []
        /// গ্রুপ g = pairs[groupStart[g] ..< groupStart[g+1]] (একই কঙ্কাল; frequency বেশি আগে)
        var groupStart: [Int32] = []
        var dels: [Del] = []
    }

    private static let storage: Storage = BanglishSkeletonIndex.build()

    /// ব্যাকগ্রাউন্ডে আগেভাগে তৈরি (প্রথম কিস্ট্রোকে যেন আটকে না যায়)
    static func preload() {
        DispatchQueue.global(qos: .utility).async { _ = BanglishSkeletonIndex.storage }
    }

    // MARK: - Public

    /// সেরা বাংলা প্রার্থী (স্কোর কম = ভালো)। `typed` = বাফারের ইংরেজি অক্ষর (বড়-ছোট হাত গুরুত্বহীন)।
    static func ranked(for typed: String, limit: Int = 3) -> [(word: String, score: Double)] {
        guard limit > 0 else { return [] }
        let canon = canonical(Array(typed.utf8))
        guard canon.count >= 2 else { return [] }
        let skel = skeleton(canon)
        guard skel.count >= 2, skel.count <= 16 else { return [] }
        let store = storage
        guard !store.pairs.isEmpty else { return [] }

        // কোয়েরির কী: কঙ্কাল নিজে + এক-অক্ষর-বাদ রূপগুলো (বাদ দিলে দৈর্ঘ্য ২-এর নিচে নামলে নয়)
        var keys: [UInt32] = [fold(hash(skel, skipping: -1))]
        if skel.count >= 3 {
            for position in 0..<skel.count {
                keys.append(fold(hash(skel, skipping: position)))
            }
        }

        var groups = Set<Int32>()
        for key in keys {
            var position = lowerBound(store.dels, key)
            var taken = 0
            while position < store.dels.count, store.dels[position].key == key, taken < 300, groups.count < 600 {
                groups.insert(store.dels[position].group)
                position += 1
                taken += 1
            }
        }
        guard !groups.isEmpty else { return [] }

        var scored: [(score: Double, off: Int)] = []
        store.data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Void in
            let bytes = raw.bindMemory(to: UInt8.self)
            for group in groups {
                let start = Int(store.groupStart[Int(group)])
                let end = Int(store.groupStart[Int(group) + 1])
                // hash/৩২-বিট কী-এর সংঘর্ষ ধরতে আসল কঙ্কালের দূরত্ব যাচাই
                let repSkeleton = BanglishSkeletonIndex.skeleton(BanglishSkeletonIndex.canonical(BanglishSkeletonIndex.keyBytes(bytes, Int(store.pairs[start].off))))
                guard BanglishSkeletonIndex.withinOneEdit(skel, repSkeleton) else { continue }
                let penalty: Double = (repSkeleton == skel) ? 0.0 : 0.6

                for index in start..<min(end, start + 40) {
                    let pair = store.pairs[index]
                    let candidate = BanglishSkeletonIndex.canonical(BanglishSkeletonIndex.keyBytes(bytes, Int(pair.off)))
                    let cost = BanglishSkeletonIndex.weightedDistance(canon, candidate)
                    if cost > 2.5 { continue }
                    let score = cost + penalty - 0.3 * log10(1.0 + Double(max(pair.freq, 0)))
                    scored.append((score: score, off: Int(pair.off)))
                }
            }
        }

        scored.sort { (a, b) -> Bool in
            if a.score != b.score { return a.score < b.score }
            return a.off < b.off
        }

        var result: [(word: String, score: Double)] = []
        var seen = Set<String>()
        store.data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Void in
            let bytes = raw.bindMemory(to: UInt8.self)
            for item in scored.prefix(40) {
                let key = String(decoding: BanglishSkeletonIndex.keyBytes(bytes, item.off), as: UTF8.self).lowercased()
                guard let word = BanglishDictionary.lookup(key), seen.insert(word).inserted else { continue }
                result.append((word: word, score: item.score))
                if result.count == limit { break }
            }
        }
        return result
    }

    /// শুধু বাংলা শব্দগুলো (সাজেশন বারের জন্য)
    static func suggestions(for typed: String, limit: Int = 3) -> [String] {
        return ranked(for: typed, limit: limit).map { $0.word }
    }

    // MARK: - Canonical / skeleton

    private static func isVowel(_ b: UInt8) -> Bool {
        return b == 97 || b == 101 || b == 105 || b == 111 || b == 117 // a e i o u
    }

    /// ছোট হাতের a–z ছাড়া সব বাদ; digraph/সমধ্বনি এক রূপে; দ্বিত্ব অক্ষর এক
    static func canonical(_ input: [UInt8]) -> [UInt8] {
        var letters: [UInt8] = []
        letters.reserveCapacity(input.count)
        for b in input {
            if b >= 65 && b <= 90 { letters.append(b + 32) }
            else if b >= 97 && b <= 122 { letters.append(b) }
        }

        var out: [UInt8] = []
        out.reserveCapacity(letters.count)
        var i = 0
        while i < letters.count {
            let c = letters[i]
            let next: UInt8 = (i + 1 < letters.count) ? letters[i + 1] : 0
            var mapped = c
            var advance = 1

            // কোনো h-যুক্ত জোড়া: sh ch kh gh jh th dh bh ph → এক অক্ষর (c-এর জন্য 'c' থাকে, একা c → k)
            if next == 104 && (c == 115 || c == 99 || c == 107 || c == 103 || c == 106 || c == 116 || c == 100 || c == 98 || c == 112) {
                advance = 2
            } else {
                switch c {
                case 99, 113: mapped = 107   // c q → k
                case 122: mapped = 106       // z → j
                case 118: mapped = 98        // v → b
                case 102: mapped = 112       // f → p
                case 120: mapped = 115       // x → s
                case 119: mapped = 117       // w → u
                default: mapped = c
                }
            }

            i += advance
            if let last = out.last, last == mapped { continue }
            out.append(mapped)
        }
        return out
    }

    /// স্বরবর্ণ বাদ (শুরুর স্বর = একটি 'a'), স্বরের পরের y বাদ, পরপর একই অক্ষর এক
    static func skeleton(_ canon: [UInt8]) -> [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(canon.count)
        for (index, c) in canon.enumerated() {
            if isVowel(c) {
                if index == 0 { out.append(97) }
                continue
            }
            if c == 121 && index > 0 && isVowel(canon[index - 1]) { continue }
            if let last = out.last, last == c { continue }
            out.append(c)
        }
        return out
    }

    // MARK: - Weighted distance (স্বরবর্ণসহ canonical রূপের মধ্যে)

    private static let softConsonantPairs: Set<UInt16> = {
        var set = Set<UInt16>()
        for pair in ["gk", "dt", "bp", "cs", "cj", "mn", "lr"] {
            let chars = Array(pair.utf8)
            let low = min(chars[0], chars[1])
            let high = max(chars[0], chars[1])
            set.insert(UInt16(low) << 8 | UInt16(high))
        }
        return set
    }()

    private static func gapCost(_ b: UInt8) -> Double {
        if isVowel(b) { return 0.35 }
        if b == 104 || b == 121 { return 0.6 } // h y
        return 1.0
    }

    private static func substitutionCost(_ a: UInt8, _ b: UInt8) -> Double {
        if a == b { return 0 }
        let va = isVowel(a)
        let vb = isVowel(b)
        if va && vb { return 0.3 }
        if va != vb { return 1.0 }
        let low = min(a, b)
        let high = max(a, b)
        return softConsonantPairs.contains(UInt16(low) << 8 | UInt16(high)) ? 0.6 : 1.0
    }

    private static func weightedDistance(_ a: [UInt8], _ b: [UInt8]) -> Double {
        let n = a.count
        let m = b.count
        var previous = [Double](repeating: 0, count: m + 1)
        var current = previous
        if m > 0 {
            for j in 1...m { previous[j] = previous[j - 1] + gapCost(b[j - 1]) }
        }
        if n == 0 { return previous[m] }

        for i in 1...n {
            current[0] = previous[0] + gapCost(a[i - 1])
            if m > 0 {
                for j in 1...m {
                    let substitute = previous[j - 1] + substitutionCost(a[i - 1], b[j - 1])
                    let removal = previous[j] + gapCost(a[i - 1])
                    let insertion = current[j - 1] + gapCost(b[j - 1])
                    current[j] = min(substitute, removal, insertion)
                }
            }
            swap(&previous, &current)
        }
        return previous[m]
    }

    /// দূরত্ব ০ বা ১ কি না (একটি বদল / যোগ / বাদ)
    private static func withinOneEdit(_ a: [UInt8], _ b: [UInt8]) -> Bool {
        let la = a.count
        let lb = b.count
        if abs(la - lb) > 1 { return false }
        var i = 0
        var j = 0
        var edits = 0
        while i < la && j < lb {
            if a[i] == b[j] {
                i += 1
                j += 1
                continue
            }
            edits += 1
            if edits > 1 { return false }
            if la == lb {
                i += 1
                j += 1
            } else if la > lb {
                i += 1
            } else {
                j += 1
            }
        }
        edits += (la - i) + (lb - j)
        return edits <= 1
    }

    // MARK: - Hash

    /// FNV-1a; `skipping` সূচকের বাইট বাদ (−১ হলে কিছু বাদ নয়)
    private static func hash(_ bytes: [UInt8], skipping skip: Int) -> UInt64 {
        var h: UInt64 = 0xcbf29ce484222325
        for (index, b) in bytes.enumerated() where index != skip {
            h ^= UInt64(b)
            h = h &* 0x100000001b3
        }
        return h
    }

    private static func fold(_ h: UInt64) -> UInt32 {
        return UInt32(truncatingIfNeeded: h ^ (h >> 32))
    }

    private static func lowerBound(_ dels: [Del], _ key: UInt32) -> Int {
        var low = 0
        var high = dels.count
        while low < high {
            let mid = (low + high) / 2
            if dels[mid].key < key { low = mid + 1 } else { high = mid }
        }
        return low
    }

    // MARK: - ফাইল পড়া ও ইনডেক্স তৈরি

    /// লাইনের শুরু (offset) থেকে প্রথম বিভাজক (কমা/ফাঁকা/ট্যাব/নতুন লাইন) পর্যন্ত বাইট = banglish key
    private static func keyBytes(_ bytes: UnsafeBufferPointer<UInt8>, _ offset: Int) -> [UInt8] {
        var out: [UInt8] = []
        var j = offset
        while j < bytes.count {
            let b = bytes[j]
            if b == 44 || b == 32 || b == 9 || b == 10 || b == 13 { break }
            out.append(b)
            j += 1
        }
        return out
    }

    /// `banglish,bangla[,freq]` (বা ফাঁকা/ট্যাব দিয়ে)। মন্তব্য (#), খালি বা অগ্রহণযোগ্য key বাদ।
    private static func parseLine(_ bytes: UnsafeBufferPointer<UInt8>, _ lineStart: Int, _ lineEnd: Int) -> Pair? {
        var end = lineEnd
        while end > lineStart && bytes[end - 1] == 13 { end -= 1 }
        guard end > lineStart, bytes[lineStart] != 35 else { return nil }

        var sep1 = -1
        var sep2 = -1
        var j = lineStart
        while j < end {
            let b = bytes[j]
            if b == 44 || b == 32 || b == 9 {
                if sep1 < 0 { sep1 = j } else { sep2 = j; break }
            }
            j += 1
        }
        guard sep1 > lineStart, sep1 + 1 < end else { return nil }
        // দ্বিতীয় ক্ষেত্র (বাংলা শব্দ) খালি হলে বাদ
        if sep2 == sep1 + 1 { return nil }

        var key: [UInt8] = []
        key.reserveCapacity(sep1 - lineStart)
        for k in lineStart..<sep1 {
            let b = bytes[k]
            guard b > 0x20 && b < 0x80 && b != 34 else { return nil }
            key.append(b)
        }

        let skel = skeleton(canonical(key))
        guard skel.count >= 2 else { return nil }

        var freq: Int32 = 0
        if sep2 > 0 && sep2 + 1 < end {
            var value: Int64 = 0
            var valid = true
            for k in (sep2 + 1)..<end {
                let b = bytes[k]
                if b >= 48 && b <= 57 {
                    value = min(value * 10 + Int64(b - 48), Int64(Int32.max))
                } else {
                    valid = false
                    break
                }
            }
            if valid { freq = Int32(value) }
        }
        return Pair(hash: hash(skel, skipping: -1), off: UInt32(lineStart), freq: freq)
    }

    private static func build() -> Storage {
        let store = Storage()
        let name = "banglish_dict"
        guard let url = Bundle.main.url(forResource: name, withExtension: "txt")
                ?? Bundle(for: BundleToken.self).url(forResource: name, withExtension: "txt"),
              let data = try? Data(contentsOf: url, options: .alwaysMapped) else {
            print("⚠️ banglish_dict.txt পাওয়া যায়নি — কঙ্কাল-ইনডেক্স খালি থাকবে।")
            return store
        }
        store.data = data

        var pairs: [Pair] = []
        pairs.reserveCapacity(160_000)
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Void in
            let bytes = raw.bindMemory(to: UInt8.self)
            var lineStart = (bytes.count >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF) ? 3 : 0
            for index in 0...bytes.count {
                guard index == bytes.count || bytes[index] == 0x0A else { continue }
                if index > lineStart, let pair = BanglishSkeletonIndex.parseLine(bytes, lineStart, index) {
                    pairs.append(pair)
                }
                lineStart = index + 1
            }
        }

        // hash বাড়তি → frequency কমতি → অফসেট (সবসময় একই ক্রম)
        pairs.sort { (a, b) -> Bool in
            if a.hash != b.hash { return a.hash < b.hash }
            if a.freq != b.freq { return a.freq > b.freq }
            return a.off < b.off
        }

        var groupStart: [Int32] = []
        var i = 0
        while i < pairs.count {
            groupStart.append(Int32(i))
            let h = pairs[i].hash
            var j = i + 1
            while j < pairs.count && pairs[j].hash == h { j += 1 }
            i = j
        }
        groupStart.append(Int32(pairs.count))

        var dels: [Del] = []
        dels.reserveCapacity(max(0, groupStart.count - 1) * 6)
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Void in
            let bytes = raw.bindMemory(to: UInt8.self)
            for group in 0..<(groupStart.count - 1) {
                let representative = pairs[Int(groupStart[group])]
                let skel = BanglishSkeletonIndex.skeleton(BanglishSkeletonIndex.canonical(BanglishSkeletonIndex.keyBytes(bytes, Int(representative.off))))
                dels.append(Del(key: BanglishSkeletonIndex.fold(BanglishSkeletonIndex.hash(skel, skipping: -1)), group: Int32(group)))
                if skel.count >= 3 {
                    for position in 0..<skel.count {
                        dels.append(Del(key: BanglishSkeletonIndex.fold(BanglishSkeletonIndex.hash(skel, skipping: position)), group: Int32(group)))
                    }
                }
            }
        }
        dels.sort { (a, b) -> Bool in
            if a.key != b.key { return a.key < b.key }
            return a.group < b.group
        }

        store.pairs = pairs
        store.groupStart = groupStart
        store.dels = dels
        return store
    }
}
