import Foundation

/// বাংলা শব্দতালিকা (bundle-এ `bangla_words.txt`, প্রতি লাইনে একটি বাংলা শব্দ)।
/// - প্রথম ব্যবহারে ব্যাকগ্রাউন্ডে লোড হয় (`preloadInBackground()`), তাই টাইপ আটকায় না।
/// - লোড শেষ না হওয়া পর্যন্ত (বা ফাইল না থাকলে) সব কোয়েরি খালি/nil ফেরত দেয়; ক্র্যাশ করে না।
/// - `words`: পুরো Set (পড়ার জন্য)। `nearestWord(to:maxDistance:)`: Levenshtein দূরত্বে সবচেয়ে কাছের শব্দ।
final class DictionaryLoader {
    static let shared = DictionaryLoader()

    private struct Entry {
        let word: String
        let scalars: [UInt32]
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

    /// তালিকার সবচেয়ে কাছের শব্দ (দূরত্ব ≤ maxDistance)। হুবহু মিললে সেটাই ফেরত; না মিললে nil।
    func nearestWord(to input: String, maxDistance: Int = 1) -> String? {
        preloadInBackground()
        let target = input.precomposedStringWithCanonicalMapping
        guard !target.isEmpty, maxDistance >= 1 else { return nil }

        lock.lock()
        let ready = loaded
        let snapshotWords = storedWords
        let snapshotBuckets = buckets
        lock.unlock()
        guard ready, !snapshotWords.isEmpty else { return nil }

        if snapshotWords.contains(target) { return target }

        let targetScalars = target.unicodeScalars.map { $0.value }
        var best: String? = nil
        var bestDistance = maxDistance + 1

        let lower = max(1, targetScalars.count - maxDistance)
        let upper = targetScalars.count + maxDistance
        for length in lower...upper {
            guard let bucket = snapshotBuckets[length] else { continue }
            for entry in bucket {
                let distance = DictionaryLoader.boundedDistance(targetScalars, entry.scalars, limit: bestDistance - 1)
                if distance < bestDistance {
                    bestDistance = distance
                    best = entry.word
                }
            }
            if bestDistance <= 1 && best != nil { break }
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
        var grouped: [Int: [Entry]] = [:]

        if let content = content {
            for line in content.components(separatedBy: .newlines) {
                let trimmed = line
                    .replacingOccurrences(of: "\u{FEFF}", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty { continue }
                let word = trimmed.precomposedStringWithCanonicalMapping
                if set.insert(word).inserted {
                    let scalars = word.unicodeScalars.map { $0.value }
                    grouped[scalars.count, default: []].append(Entry(word: word, scalars: scalars))
                }
            }
        } else {
            print("⚠️ bangla_words.txt পাওয়া যায়নি — ফাইলটি Keyboard Extension target-এ যোগ করুন।")
        }

        lock.lock()
        storedWords = set
        buckets = grouped
        loaded = true
        lock.unlock()
    }

    // MARK: - Levenshtein (limit ছাড়ালে তাড়াতাড়ি থামে)

    private static func boundedDistance(_ a: [UInt32], _ b: [UInt32], limit: Int) -> Int {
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
