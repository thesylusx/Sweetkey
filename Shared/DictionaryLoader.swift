import Foundation

/// বাংলা শব্দতালিকা — bundle-এ `bangla_words.txt` (Shared/ ফোল্ডারে; ~২MB, প্রতি লাইনে একটি বাংলা শব্দ)।
/// - প্রথম ব্যবহারে ব্যাকগ্রাউন্ডে লোড হয় (`preloadInBackground()`), তাই টাইপ আটকায় না।
/// - লোড শেষ না হওয়া পর্যন্ত (বা ফাইল না থাকলে) সব কোয়েরি খালি/nil ফেরত দেয়; ক্র্যাশ করে না।
/// - লাইনের প্রথম টোকেন (ফাঁকা/ট্যাব/কমা পর্যন্ত) নেওয়া হয়; বাংলা হরফ নেই এমন লাইন বাদ; সব শব্দ NFC-তে সাধারণীকৃত।
/// - সংরক্ষণ: সব শব্দ একটি flat `[UInt16]` বাফারে পরপর (দৈর্ঘ্য অনুযায়ী সাজানো), সাথে শুরুর অফসেট ও দৈর্ঘ্যের অ্যারে — প্রতি শব্দে আলাদা String/Array নেই, মেমোরি কম।
/// - `words`: পুরো Set (পড়ার জন্য; প্রতিবার ডাকলে বাফার থেকে বানানো হয়, তাই ঘন ঘন ডাকা ঠিক নয়)। `nearestWord(to:)`: একটি অক্ষর বদল/যোগ/বাদ (দূরত্ব ১) করলে মেলে এমন শব্দ।
/// - `phoneticSuggestions(for:)`: ভুল বানান (Avro-র ফল) থেকে শুদ্ধ শব্দ খোঁজে — কার-চিহ্ন/হসন্ত/সমধ্বনির অক্ষরে কম খরচ (সাজেশন বারের জন্য, স্বয়ংক্রিয় বদলের জন্য নয়)।
/// - `completions(forPrefix:)`: লেখা অংশ দিয়ে শুরু হওয়া শব্দ (শব্দ সম্পূর্ণ)।
final class DictionaryLoader {
    static let shared = DictionaryLoader()

    /// সব শব্দ এক বাফারে। শব্দ-সূচক i-এর স্ক্যালার = buffer[starts[i] ..< starts[i] + lengths[i]]।
    /// শব্দগুলো দৈর্ঘ্য অনুযায়ী পাশাপাশি; প্রতি দৈর্ঘ্যের ভেতরে ফাইলের ক্রম অপরিবর্তিত।
    /// `ranges[দৈর্ঘ্য]` = ঐ দৈর্ঘ্যের শব্দ-সূচকের পরিসর।
    private struct Storage {
        var buffer: [UInt16] = []
        var starts: [Int] = []
        var lengths: [UInt16] = []
        var ranges: [Int: Range<Int>] = [:]

        var count: Int { return starts.count }

        /// বাফারের ওপর বরাদ্দ-ছাড়া (zero-copy) স্লাইস; সূচক ০ থেকে শুরু
        func entry(_ index: Int, in buf: UnsafeBufferPointer<UInt16>) -> UnsafeBufferPointer<UInt16> {
            let start = starts[index]
            return UnsafeBufferPointer(rebasing: buf[start..<(start + Int(lengths[index]))])
        }

        /// হুবহু এই স্ক্যালার-ক্রমের শব্দ আছে কি না (শুধু একই দৈর্ঘ্যের বাকেটে খোঁজে)
        func contains(_ scalars: [UInt16]) -> Bool {
            guard !scalars.isEmpty, let range = ranges[scalars.count] else { return false }
            return buffer.withUnsafeBufferPointer { (buf: UnsafeBufferPointer<UInt16>) -> Bool in
                for index in range {
                    let candidate = entry(index, in: buf)
                    if candidate.elementsEqual(scalars) { return true }
                }
                return false
            }
        }
    }

    private let lock = NSLock()
    private var started = false
    private var loaded = false
    private var storage = Storage()

    private init() {}

    /// লোড হওয়া সব শব্দ (লোড শেষ না হলে খালি)। প্রতিবার ডাকলে বাফার থেকে নতুন Set বানায় — ভারী।
    var words: Set<String> {
        lock.lock()
        let snapshot = storage
        lock.unlock()
        var result = Set<String>()
        result.reserveCapacity(snapshot.count)
        snapshot.buffer.withUnsafeBufferPointer { (buf: UnsafeBufferPointer<UInt16>) -> Void in
            for index in 0..<snapshot.count {
                result.insert(String(decoding: snapshot.entry(index, in: buf), as: UTF16.self))
            }
        }
        return result
    }

    var wordCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return storage.count
    }

    var isLoaded: Bool {
        lock.lock()
        defer { lock.unlock() }
        return loaded
    }

    /// সিঙ্ক্রোনাসভাবে লোড (পুরোনো API; ফাইল পড়া শেষ না হওয়া পর্যন্ত অপেক্ষা)
    func load() {
        lock.lock()
        started = true
        lock.unlock()
        loadFromDisk()
    }

    /// ব্যাকগ্রাউন্ডে একবারই লোড শুরু করে
    func preloadInBackground() {
        lock.lock()
        if started {
            lock.unlock()
            return
        }
        started = true
        lock.unlock()
        DispatchQueue.global(qos: .utility).async { [weak self] in
            self?.loadFromDisk()
        }
    }

    /// শব্দটি তালিকায় আছে কি না (লোড না হলে false)
    func contains(_ word: String) -> Bool {
        preloadInBackground()
        let key = word.precomposedStringWithCanonicalMapping
        guard let keyScalars = DictionaryLoader.scalars(of: key) else { return false }
        lock.lock()
        let ready = loaded
        let snapshot = storage
        lock.unlock()
        return ready && snapshot.contains(keyScalars)
    }

    /// তালিকার সবচেয়ে কাছের শব্দ। হুবহু মিললে সেটাই ফেরত; না মিললে দূরত্ব ≤ maxDistance-এর শব্দ; নইলে nil।
    /// `requireSameFirstLetter` (ডিফল্ট true): প্রথম অক্ষর একই হতে হবে — নাম/নতুন শব্দ ভুল শব্দে বদলানো কমায় এবং খোঁজা দ্রুত করে।
    /// দূরত্ব ১-এর জন্য ডিপি ছাড়া O(n) দ্রুত পথ; মেইন থ্রেডে ডাকলেও হালকা।
    func nearestWord(to input: String, maxDistance: Int = 1, requireSameFirstLetter: Bool = true) -> String? {
        preloadInBackground()
        guard maxDistance >= 1 else { return nil }
        let target = input.precomposedStringWithCanonicalMapping
        guard !target.isEmpty, let targetScalars = DictionaryLoader.scalars(of: target) else { return nil }

        lock.lock()
        let ready = loaded
        let snapshot = storage
        lock.unlock()
        guard ready, snapshot.count > 0 else { return nil }

        if snapshot.contains(targetScalars) { return target }

        let firstScalar = targetScalars.first
        let length = targetScalars.count

        // একই দৈর্ঘ্য আগে (অক্ষর বদল), তারপর ১ কম/বেশি, ...
        var lengths: [Int] = [length]
        for step in 1...maxDistance {
            if length - step >= 1 { lengths.append(length - step) }
            lengths.append(length + step)
        }

        return snapshot.buffer.withUnsafeBufferPointer { (buf: UnsafeBufferPointer<UInt16>) -> String? in
            var best: String? = nil
            var bestDistance = maxDistance + 1

            for candidateLength in lengths {
                guard let range = snapshot.ranges[candidateLength] else { continue }
                for index in range {
                    let entry = snapshot.entry(index, in: buf)
                    if requireSameFirstLetter && entry.first != firstScalar { continue }

                    if maxDistance == 1 {
                        if DictionaryLoader.isWithinOneEdit(targetScalars, entry) {
                            return String(decoding: entry, as: UTF16.self)
                        }
                    } else {
                        let distance = DictionaryLoader.boundedDistance(targetScalars, entry, limit: bestDistance - 1)
                        if distance < bestDistance {
                            bestDistance = distance
                            best = String(decoding: entry, as: UTF16.self)
                        }
                    }
                }
                if bestDistance <= 1 { break }
            }
            return best
        }
    }

    // MARK: - Phonetic suggestions (সাজেশন বারের জন্য)

    /// `bengali` = Avro-র ফল (যেমন কিবরদ)। শব্দটি তালিকায় না থাকলে শুদ্ধ শব্দ খোঁজে (যেমন কিবোর্ড)।
    /// খরচ: কার-চিহ্ন/হসন্ত/নুকতা যোগ-বাদ ০.৪, সমধ্বনির অক্ষর বদল (ি/ী, ন/ণ, শ/ষ/স, ত/ট, দ/ড …) ০.৩, কার-চিহ্ন বদল ০.৬, বাকি ১.০।
    /// অনুমোদিত মোট খরচ: ৪ স্ক্যালার বা কমে ০.৫, ৫–৬-এ ১.২, ৭+ এ ১.৬। শুধু একটি সম্পর্কহীন ব্যঞ্জন বদলের মিল (পারিনি → পাণিনি) বাদ।
    /// প্রথম অক্ষর একই বা সমধ্বনির হতে হবে। মেইন থ্রেডে ডাকলেও হালকা (কয়েক হাজার তুলনা)।
    func phoneticSuggestions(for bengali: String, limit: Int = 2) -> [String] {
        preloadInBackground()
        guard limit > 0 else { return [] }
        let target = bengali.precomposedStringWithCanonicalMapping
        guard let targetScalars = DictionaryLoader.scalars(of: target), targetScalars.count >= 3 else { return [] }

        lock.lock()
        let ready = loaded
        let snapshot = storage
        lock.unlock()
        guard ready, snapshot.count > 0, !snapshot.contains(targetScalars) else { return [] }

        let count = targetScalars.count
        let allowed: Double = count <= 4 ? 0.5 : (count <= 6 ? 1.2 : 1.6)
        let firstScalar = targetScalars[0]

        var matches: [(cost: Double, word: String)] = []
        let lowerLength = max(2, count - 3)
        snapshot.buffer.withUnsafeBufferPointer { (buf: UnsafeBufferPointer<UInt16>) -> Void in
            for length in lowerLength...(count + 3) {
                guard let range = snapshot.ranges[length] else { continue }
                for index in range {
                    let entry = snapshot.entry(index, in: buf)
                    if !DictionaryLoader.sameClass(entry[0], firstScalar) { continue }
                    if DictionaryLoader.isSingleUnrelatedSubstitution(targetScalars, entry) { continue }
                    let cost = DictionaryLoader.phoneticCost(targetScalars, entry, limit: allowed)
                    if cost <= allowed {
                        matches.append((cost, String(decoding: entry, as: UTF16.self)))
                    }
                }
            }
        }

        matches.sort { $0.cost < $1.cost }
        var result: [String] = []
        for match in matches where !result.contains(match.word) {
            result.append(match.word)
            if result.count == limit { break }
        }
        return result
    }

    /// লেখা অংশ দিয়ে শুরু হওয়া শব্দ (ছোট শব্দ আগে)। অন্তত ৩ স্ক্যালার দরকার।
    func completions(forPrefix bengali: String, limit: Int = 2) -> [String] {
        preloadInBackground()
        guard limit > 0 else { return [] }
        let target = bengali.precomposedStringWithCanonicalMapping
        guard let targetScalars = DictionaryLoader.scalars(of: target), targetScalars.count >= 3 else { return [] }

        lock.lock()
        let ready = loaded
        let snapshot = storage
        lock.unlock()
        guard ready else { return [] }

        let count = targetScalars.count
        return snapshot.buffer.withUnsafeBufferPointer { (buf: UnsafeBufferPointer<UInt16>) -> [String] in
            var result: [String] = []
            for length in (count + 1)...(count + 5) {
                guard let range = snapshot.ranges[length] else { continue }
                for index in range {
                    let entry = snapshot.entry(index, in: buf)
                    if entry.starts(with: targetScalars) {
                        result.append(String(decoding: entry, as: UTF16.self))
                        if result.count == limit { return result }
                    }
                }
            }
            return result
        }
    }

    // MARK: - Loading

    private func loadFromDisk() {
        var content: String? = nil
        let bundles: [Bundle] = [Bundle.main, Bundle(for: DictionaryLoader.self)]
        for bundle in bundles {
            if let url = bundle.url(forResource: "bangla_words", withExtension: "txt"),
               let text = try? String(contentsOf: url, encoding: .utf8) {
                content = text
                break
            }
        }

        var built = Storage()

        if let text = content {
            let grouped = DictionaryLoader.groupByLength(text)

            var totalScalars = 0
            var totalWords = 0
            for (length, block) in grouped {
                totalScalars += block.count
                totalWords += block.count / length
            }
            built.buffer.reserveCapacity(totalScalars)
            built.starts.reserveCapacity(totalWords)
            built.lengths.reserveCapacity(totalWords)

            for length in grouped.keys.sorted() {
                guard let block = grouped[length], length > 0, length <= Int(UInt16.max) else { continue }
                let wordsInBlock = block.count / length
                let firstIndex = built.starts.count
                var offset = built.buffer.count
                built.buffer.append(contentsOf: block)
                for _ in 0..<wordsInBlock {
                    built.starts.append(offset)
                    built.lengths.append(UInt16(length))
                    offset += length
                }
                built.ranges[length] = firstIndex..<(firstIndex + wordsInBlock)
            }
        } else {
            print("⚠️ bangla_words.txt পাওয়া যায়নি — ফাইলটি Shared/ ফোল্ডারে আছে কি না ও Keyboard Extension target-এ যুক্ত কি না দেখুন।")
        }

        lock.lock()
        storage = built
        loaded = true
        lock.unlock()
    }

    /// ফাইলের লেখা পার্স করে: দৈর্ঘ্য -> ঐ দৈর্ঘ্যের সব (অনন্য) শব্দের স্ক্যালার পরপর। ফাইলের ক্রম বজায় থাকে।
    /// ডুপ্লিকেট বাদ দেওয়ার Set<String> শুধু এই ফাংশনের ভেতরে থাকে, শেষে ছাড়া পায়।
    private static func groupByLength(_ source: String) -> [Int: [UInt16]] {
        var text = source
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }

        var seen = Set<String>()
        seen.reserveCapacity(150_000)
        var grouped: [Int: [UInt16]] = [:]

        for line in text.split(whereSeparator: { $0.isNewline }) {
            guard let token = line.split(maxSplits: 1, omittingEmptySubsequences: true, whereSeparator: { $0 == " " || $0 == "\t" || $0 == "," }).first else { continue }
            let word = String(token).precomposedStringWithCanonicalMapping
            guard let scalars = DictionaryLoader.scalars(of: word), DictionaryLoader.containsBangla(scalars) else { continue }
            if seen.insert(word).inserted {
                grouped[scalars.count, default: []].append(contentsOf: scalars)
            }
        }
        return grouped
    }

    // MARK: - Helpers

    /// শুধু BMP-র স্ক্যালার (সব বাংলা হরফ এর মধ্যে) UInt16-এ; বাইরের কিছু থাকলে nil
    private static func scalars(of text: String) -> [UInt16]? {
        var result = [UInt16]()
        result.reserveCapacity(text.unicodeScalars.count)
        for scalar in text.unicodeScalars {
            guard scalar.value <= 0xFFFF else { return nil }
            result.append(UInt16(scalar.value))
        }
        return result
    }

    private static func containsBangla(_ scalars: [UInt16]) -> Bool {
        return scalars.contains { $0 >= 0x0980 && $0 <= 0x09FF }
    }

    /// দুটি অ্যারের দূরত্ব ঠিক ১ বা ০ কি না (একটি বদল / যোগ / বাদ) — কোনো মেমোরি বরাদ্দ ছাড়া
    private static func isWithinOneEdit(_ a: [UInt16], _ b: UnsafeBufferPointer<UInt16>) -> Bool {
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

    /// Levenshtein (দূরত্ব ২+ এর জন্য; limit ছাড়ালে তাড়াতাড়ি থামে)
    private static func boundedDistance(_ a: [UInt16], _ b: UnsafeBufferPointer<UInt16>, limit: Int) -> Int {
        if limit < 0 { return 0 }
        if abs(a.count - b.count) > limit { return limit + 1 }
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }

        var previous = Array(0...b.count)
        var current = [Int](repeating: 0, count: b.count + 1)

        for i in 1...a.count {
            current[0] = i
            var rowMinimum = current[0]
            for j in 1...b.count {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + cost)
                if current[j] < rowMinimum { rowMinimum = current[j] }
            }
            if rowMinimum > limit { return limit + 1 }
            swap(&previous, &current)
        }
        return previous[b.count]
    }

    // MARK: - Phonetic cost tables

    /// সমধ্বনির অক্ষর/চিহ্নের দল (দলের ভেতরে বদল সস্তা)
    private static let classGroups: [[UInt16]] = [
        [0x09A8, 0x09A3],           // ন ণ
        [0x09B6, 0x09B7, 0x09B8],   // শ ষ স
        [0x099C, 0x09AF],           // জ য
        [0x09A4, 0x099F],           // ত ট
        [0x09A5, 0x09A0],           // থ ঠ
        [0x09A6, 0x09A1],           // দ ড
        [0x09A7, 0x09A2],           // ধ ঢ
        [0x0982, 0x0999],           // ং ঙ
        [0x0987, 0x0988],           // ই ঈ
        [0x0989, 0x098A],           // উ ঊ
        [0x09BF, 0x09C0],           // ি ী
        [0x09C1, 0x09C2],           // ু ূ
        [0x09C7, 0x09C8],           // ে ৈ
        [0x09CB, 0x09CC]            // ো ৌ
    ]

    private static let classIndex: [UInt16: Int] = {
        var table: [UInt16: Int] = [:]
        for (index, group) in classGroups.enumerated() {
            for scalar in group { table[scalar] = index }
        }
        return table
    }()

    private static func sameClass(_ a: UInt16, _ b: UInt16) -> Bool {
        if a == b { return true }
        guard let first = classIndex[a], let second = classIndex[b] else { return false }
        return first == second
    }

    /// কার-চিহ্ন (া ি ী ু ূ ৃ ে ৈ ো ৌ), হসন্ত, নুকতা, চন্দ্রবিন্দু/অনুস্বার/বিসর্গ
    private static func isSign(_ scalar: UInt16) -> Bool {
        return (scalar >= 0x09BE && scalar <= 0x09CC) || scalar == 0x09CD || scalar == 0x09BC || (scalar >= 0x0981 && scalar <= 0x0983)
    }

    private static func gapCost(_ scalar: UInt16) -> Double {
        if isSign(scalar) { return 0.4 }
        if scalar >= 0x0985 && scalar <= 0x0994 { return 0.6 }
        return 1.0
    }

    private static func substitutionCost(_ a: UInt16, _ b: UInt16) -> Double {
        if a == b { return 0 }
        if sameClass(a, b) { return 0.3 }
        if isSign(a) && isSign(b) { return 0.6 }
        return 1.0
    }

    /// সমান দৈর্ঘ্য, ঠিক একটি অমিল, আর সেই জোড়া সমধ্বনি/কার-চিহ্ন নয় (যেমন র ↔ ণ)
    private static func isSingleUnrelatedSubstitution(_ a: [UInt16], _ b: UnsafeBufferPointer<UInt16>) -> Bool {
        guard a.count == b.count else { return false }
        var mismatches = 0
        var pair: (UInt16, UInt16) = (0, 0)
        for index in 0..<a.count where a[index] != b[index] {
            mismatches += 1
            if mismatches > 1 { return false }
            pair = (a[index], b[index])
        }
        guard mismatches == 1 else { return false }
        return !sameClass(pair.0, pair.1) && !(isSign(pair.0) && isSign(pair.1))
    }

    /// ওজনযুক্ত দূরত্ব; limit ছাড়ালে তাড়াতাড়ি থামে
    private static func phoneticCost(_ a: [UInt16], _ b: UnsafeBufferPointer<UInt16>, limit: Double) -> Double {
        let n = a.count
        let m = b.count
        guard n > 0, m > 0 else { return limit + 1 }

        var previous = [Double](repeating: 0, count: m + 1)
        var current = previous
        for j in 1...m {
            previous[j] = previous[j - 1] + gapCost(b[j - 1])
        }

        for i in 1...n {
            current[0] = previous[0] + gapCost(a[i - 1])
            var rowMinimum = current[0]
            for j in 1...m {
                let substitute = previous[j - 1] + substitutionCost(a[i - 1], b[j - 1])
                let removal = previous[j] + gapCost(a[i - 1])
                let insertion = current[j - 1] + gapCost(b[j - 1])
                let value = min(substitute, removal, insertion)
                current[j] = value
                if value < rowMinimum { rowMinimum = value }
            }
            if rowMinimum > limit { return limit + 1 }
            swap(&previous, &current)
        }
        return previous[m]
    }
}
