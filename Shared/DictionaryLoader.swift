import Foundation

/// বাংলা শব্দতালিকা — bundle-এ `bangla_words.txt` (Shared/ ফোল্ডারে; ~২MB, প্রতি লাইনে একটি বাংলা শব্দ)।
/// - প্রথম ব্যবহারে ব্যাকগ্রাউন্ডে লোড হয় (`preloadInBackground()`), তাই টাইপ আটকায় না।
/// - লোড শেষ না হওয়া পর্যন্ত (বা ফাইল না থাকলে) সব কোয়েরি খালি/nil ফেরত দেয়; ক্র্যাশ করে না।
/// - লাইনের প্রথম টোকেন (ফাঁকা/ট্যাব/কমা পর্যন্ত) নেওয়া হয়; বাংলা হরফ নেই এমন লাইন বাদ; সব শব্দ NFC-তে সাধারণীকৃত।
/// - `words`: পুরো Set (পড়ার জন্য)। `nearestWord(to:)`: একটি অক্ষর বদল/যোগ/বাদ (দূরত্ব ১) করলে মেলে এমন শব্দ।
final class DictionaryLoader {
    static let shared = DictionaryLoader()

    private struct Entry {
        let word: String
        let scalars: [UInt16]
    }

    private let lock = NSLock()
    private var started = false
    private var loaded = false
    private var storedWords: Set<String> = []
    private var buckets: [Int: [Entry]] = [:]

    private init() {}

    /// লোড হওয়া সব শব্দ (লোড শেষ না হলে খালি)
    var words: Set<String> {
        lock.lock()
        defer { lock.unlock() }
        return storedWords
    }

    var wordCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return storedWords.count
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
        lock.lock()
        defer { lock.unlock() }
        return loaded && storedWords.contains(key)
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
        let snapshotWords = storedWords
        let snapshotBuckets = buckets
        lock.unlock()
        guard ready, !snapshotWords.isEmpty else { return nil }

        if snapshotWords.contains(target) { return target }

        let firstScalar = targetScalars.first
        let length = targetScalars.count

        // একই দৈর্ঘ্য আগে (অক্ষর বদল), তারপর ১ কম/বেশি, ...
        var lengths: [Int] = [length]
        for step in 1...maxDistance {
            if length - step >= 1 { lengths.append(length - step) }
            lengths.append(length + step)
        }

        var best: String? = nil
        var bestDistance = maxDistance + 1

        for candidateLength in lengths {
            guard let bucket = snapshotBuckets[candidateLength] else { continue }
            for entry in bucket {
                if requireSameFirstLetter && entry.scalars.first != firstScalar { continue }

                if maxDistance == 1 {
                    if DictionaryLoader.isWithinOneEdit(targetScalars, entry.scalars) {
                        return entry.word
                    }
                } else {
                    let distance = DictionaryLoader.boundedDistance(targetScalars, entry.scalars, limit: bestDistance - 1)
                    if distance < bestDistance {
                        bestDistance = distance
                        best = entry.word
                    }
                }
            }
            if bestDistance <= 1 { break }
        }
        return best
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

        var set = Set<String>()
        set.reserveCapacity(150_000)
        var grouped: [Int: [Entry]] = [:]

        if var text = content {
            if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
            for line in text.split(whereSeparator: { $0.isNewline }) {
                guard let token = line.split(maxSplits: 1, omittingEmptySubsequences: true, whereSeparator: { $0 == " " || $0 == "\t" || $0 == "," }).first else { continue }
                let word = String(token).precomposedStringWithCanonicalMapping
                guard let scalars = DictionaryLoader.scalars(of: word), DictionaryLoader.containsBangla(scalars) else { continue }
                if set.insert(word).inserted {
                    grouped[scalars.count, default: []].append(Entry(word: word, scalars: scalars))
                }
            }
        } else {
            print("⚠️ bangla_words.txt পাওয়া যায়নি — ফাইলটি Shared/ ফোল্ডারে আছে কি না ও Keyboard Extension target-এ যুক্ত কি না দেখুন।")
        }

        lock.lock()
        storedWords = set
        buckets = grouped
        loaded = true
        lock.unlock()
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
    private static func isWithinOneEdit(_ a: [UInt16], _ b: [UInt16]) -> Bool {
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
    private static func boundedDistance(_ a: [UInt16], _ b: [UInt16], limit: Int) -> Int {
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
}
