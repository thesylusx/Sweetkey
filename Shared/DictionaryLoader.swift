import Foundation

/// বাংলা শব্দতালিকা — bundle-এ `bangla_words.txt` (Shared/ ফোল্ডারে; ~২MB, প্রতি লাইনে একটি বাংলা শব্দ)।
/// - প্রথম ব্যবহারে ব্যাকগ্রাউন্ডে লোড হয় (`preloadInBackground()`), তাই টাইপ আটকায় না।
/// - লোড শেষ না হওয়া পর্যন্ত (বা ফাইল না থাকলে) সব কোয়েরি খালি/nil ফেরত দেয়; ক্র্যাশ করে না।
/// - ফাইল লাইন ধরে ধরে পড়া হয় (পুরো ফাইল একসাথে String হয়ে মেমোরিতে ওঠে না)।
/// - লাইনের প্রথম টোকেন (ফাঁকা/ট্যাব/কমা পর্যন্ত) নেওয়া হয়; বাংলা হরফ নেই এমন লাইন বাদ; সব শব্দ NFC-তে সাধারণীকৃত।
/// - সংরক্ষণ: সব শব্দ একটি flat `[UInt16]` বাফারে পরপর (দৈর্ঘ্য অনুযায়ী সাজানো), সাথে শুরুর অফসেট, দৈর্ঘ্য ও ফ্রিকোয়েন্সির অ্যারে — প্রতি শব্দে আলাদা String/Array নেই, মেমোরি কম।
/// - ফ্রিকোয়েন্সি: শব্দ লোডের পর `bn_freq.txt` ("শব্দ সংখ্যা") লাইন ধরে পড়ে তালিকায় থাকা শব্দের ফ্রিকোয়েন্সি বসায়। ফাইল না থাকলে সব ০ (ক্র্যাশ নয়)।
/// - নতুন শব্দ: `bn_freq.txt`-এ আছে কিন্তু তালিকায় নেই এমন শব্দের মধ্যে সবচেয়ে বেশি ফ্রিকোয়েন্সির `maxNewWords` টি (লোডের সময় সীমিত মেমোরিতে বাছা) তালিকার সাথে যোগ হয়।
/// - `words`: পুরো Set (পড়ার জন্য; প্রতিবার ডাকলে বাফার থেকে বানানো হয়, তাই ঘন ঘন ডাকা ঠিক নয়)। `nearestWord(to:)`: একটি অক্ষর বদল/যোগ/বাদ (দূরত্ব ১) করলে মেলে এমন শব্দ।
/// - `phoneticSuggestions(for:)`: ভুল বানান (Avro-র ফল) থেকে শুদ্ধ শব্দ খোঁজে — কার-চিহ্ন/হসন্ত/সমধ্বনির অক্ষরে কম খরচ (সাজেশন বারের জন্য, স্বয়ংক্রিয় বদলের জন্য নয়)। বেশি ফ্রিকোয়েন্সির শব্দ আগে।
/// - `completions(forPrefix:)`: লেখা অংশ দিয়ে শুরু হওয়া শব্দ (শব্দ সম্পূর্ণ)। বেশি ফ্রিকোয়েন্সির শব্দ আগে।
final class DictionaryLoader {
    static let shared = DictionaryLoader()

    /// সব শব্দ এক বাফারে। শব্দ-সূচক i-এর স্ক্যালার = buffer[starts[i] ..< starts[i] + lengths[i]]।
    /// শব্দগুলো দৈর্ঘ্য অনুযায়ী পাশাপাশি; প্রতি দৈর্ঘ্যের ভেতরে ফাইলের ক্রম অপরিবর্তিত।
    /// `ranges[দৈর্ঘ্য]` = ঐ দৈর্ঘ্যের শব্দ-সূচকের পরিসর।
    /// `freqs[i]` = শব্দ i-এর ফ্রিকোয়েন্সি (bn_freq.txt থেকে; খালি থাকলে সবার ০)।
    private struct Storage {
        var buffer: [UInt16] = []
        var starts: [Int] = []
        var lengths: [UInt16] = []
        var freqs: [UInt32] = []
        var ranges: [Int: Range<Int>] = [:]

        var count: Int { return starts.count }

        /// শব্দ-সূচকের ফ্রিকোয়েন্সি; freqs এখনো না বসলে ০
        func freq(at index: Int) -> UInt32 {
            return index < freqs.count ? freqs[index] : 0
        }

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

        /// বাইনারি সার্চ। `order` = প্রতি দৈর্ঘ্যের পরিসরের ভেতরে স্ক্যালার-অনুযায়ী সাজানো শব্দ-সূচক (শুধু লোডের সময়ের অস্থায়ী তালিকা)।
        /// পেলে শব্দ-সূচক ফেরত দেয়, না পেলে nil।
        func find(_ scalars: [UInt16], sortedOrder order: [Int32], in buf: UnsafeBufferPointer<UInt16>) -> Int? {
            guard !scalars.isEmpty, let range = ranges[scalars.count] else { return nil }
            var low = range.lowerBound
            var high = range.upperBound
            while low < high {
                let mid = (low + high) / 2
                let wordIndex = Int(order[mid])
                let candidate = entry(wordIndex, in: buf)
                if candidate.lexicographicallyPrecedes(scalars) {
                    low = mid + 1
                } else if scalars.lexicographicallyPrecedes(candidate) {
                    high = mid
                } else {
                    return wordIndex
                }
            }
            return nil
        }

        /// নতুন শব্দ যোগ করে নতুন Storage বানায়। আগের শব্দের ক্রম ও ফ্রিকোয়েন্সি অক্ষত; প্রতি দৈর্ঘ্যের বাকেটে পুরোনো শব্দের পরে নতুন শব্দ
        /// (`newWords` যে ক্রমে আসে সেই ক্রমে — ডাকার আগে ফ্রিকোয়েন্সি অনুযায়ী সাজানো থাকতে হবে)।
        /// buffer / starts / lengths / freqs / ranges সবই নতুন করে বানানো হয়, কারণ বাকেট পাশাপাশি থাকতে হয়।
        func merged(adding newWords: [NewWord]) -> Storage {
            var newByLength: [Int: [NewWord]] = [:]
            var newScalarTotal = 0
            for word in newWords where !word.scalars.isEmpty && word.scalars.count <= Int(UInt16.max) {
                newByLength[word.scalars.count, default: []].append(word)
                newScalarTotal += word.scalars.count
            }

            var result = Storage()
            let newCount = newByLength.values.reduce(0) { $0 + $1.count }
            result.buffer.reserveCapacity(buffer.count + newScalarTotal)
            result.starts.reserveCapacity(count + newCount)
            result.lengths.reserveCapacity(count + newCount)
            result.freqs.reserveCapacity(count + newCount)

            let allLengths = Set(ranges.keys).union(newByLength.keys).sorted()
            buffer.withUnsafeBufferPointer { (buf: UnsafeBufferPointer<UInt16>) -> Void in
                for length in allLengths {
                    let firstIndex = result.starts.count

                    if let range = ranges[length] {
                        for index in range {
                            result.starts.append(result.buffer.count)
                            result.lengths.append(UInt16(length))
                            result.freqs.append(freq(at: index))
                            result.buffer.append(contentsOf: entry(index, in: buf))
                        }
                    }

                    if let additions = newByLength[length] {
                        for word in additions {
                            result.starts.append(result.buffer.count)
                            result.lengths.append(UInt16(length))
                            result.freqs.append(word.freq)
                            result.buffer.append(contentsOf: word.scalars)
                        }
                    }

                    if result.starts.count > firstIndex {
                        result.ranges[length] = firstIndex..<result.starts.count
                    }
                }
            }
            return result
        }
    }

    /// তালিকায় যোগ হতে যাওয়া নতুন শব্দ (স্ক্যালার + ফ্রিকোয়েন্সি)
    private struct NewWord {
        let scalars: [UInt16]
        let freq: UInt32
    }

    /// `bn_freq.txt` পড়ার ফল: বিদ্যমান শব্দের ফ্রিকোয়েন্সি (শব্দ-সূচক অনুযায়ী) + বাছা নতুন শব্দ (ফ্রিকোয়েন্সি বেশি আগে)
    private struct FrequencyResult {
        var freqs: [UInt32]
        var newWords: [NewWord]
    }

    /// তালিকায় নেই এমন শব্দের মধ্যে সবচেয়ে বেশি ফ্রিকোয়েন্সির `capacity` টি বাছার সীমিত-মেমোরির সংগ্রহ।
    /// সংখ্যা `capacity * 2`-এ পৌঁছালে ছাঁটাই হয় (শুধু সেরা `capacity` টি থাকে); ছাঁটাইয়ের পর `minimumFreq`-এর সমান বা কম ফ্রিকোয়েন্সির শব্দ সরাসরি বাদ।
    private struct PendingWords {
        let capacity: Int
        var freqByWord: [[UInt16]: UInt32] = [:]
        var minimumFreq: UInt32 = 0

        mutating func offer(_ scalars: [UInt16], freq: UInt32) {
            if let existing = freqByWord[scalars] {
                if freq > existing { freqByWord[scalars] = freq }
                return
            }
            if freq <= minimumFreq { return }
            freqByWord[scalars] = freq
            if freqByWord.count >= capacity * 2 { prune() }
        }

        private mutating func prune() {
            guard freqByWord.count > capacity else { return }
            let items = sortedItems()
            var kept: [[UInt16]: UInt32] = [:]
            kept.reserveCapacity(capacity)
            for item in items.prefix(capacity) { kept[item.key] = item.value }
            minimumFreq = items[capacity - 1].value
            freqByWord = kept
        }

        /// ফ্রিকোয়েন্সি বেশি আগে; সমান হলে স্ক্যালার-ক্রমে (সবসময় একই ফল)
        private func sortedItems() -> [(key: [UInt16], value: UInt32)] {
            return freqByWord.sorted { (a, b) -> Bool in
                if a.value != b.value { return a.value > b.value }
                return a.key.lexicographicallyPrecedes(b.key)
            }
        }

        /// সেরা `capacity` টি, ফ্রিকোয়েন্সি বেশি আগে
        func topWords() -> [NewWord] {
            return sortedItems().prefix(capacity).map { NewWord(scalars: $0.key, freq: $0.value) }
        }
    }

    /// bn_freq.txt থেকে সর্বোচ্চ কতটি নতুন শব্দ যোগ হবে (মেমোরি সীমিত রাখতে)
    private static let maxNewWords = 15_000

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
    /// ক্রম: বেশি ফ্রিকোয়েন্সি আগে, তারপর কম খরচ, তারপর ছোট শব্দ, তারপর তালিকার ক্রম।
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

        var matches: [(freq: UInt32, cost: Double, length: Int, index: Int, word: String)] = []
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
                        matches.append((snapshot.freq(at: index), cost, length, index, String(decoding: entry, as: UTF16.self)))
                    }
                }
            }
        }

        matches.sort { (a, b) -> Bool in
            if a.freq != b.freq { return a.freq > b.freq }
            if a.cost != b.cost { return a.cost < b.cost }
            if a.length != b.length { return a.length < b.length }
            return a.index < b.index
        }
        var result: [String] = []
        for match in matches where !result.contains(match.word) {
            result.append(match.word)
            if result.count == limit { break }
        }
        return result
    }

    // MARK: - Safe auto-correct

    /// স্বয়ংক্রিয় সংশোধনের জন্য — সাজেশনের চেয়ে অনেক কড়া। `input` = Avro-র ফল (বাংলা)।
    /// শব্দটি তালিকায় না থাকলে এবং দুটো শর্তই মিললে একটি শব্দ ফেরত দেয়, নইলে nil:
    /// ১) খরচ ≤ ০.৪ (শুধু একটি কার-চিহ্ন/হসন্ত/নুকতা যোগ-বাদ, বা একটি সমধ্বনির বদল);
    /// ২) সেরা প্রার্থীর ফ্রিকোয়েন্সি দ্বিতীয় প্রার্থীর অন্তত ১০ গুণ (প্রার্থী একটিই হলে দ্বিতীয়ের ফ্রিকোয়েন্সি ০ ধরা হয়)।
    /// সেরা প্রার্থীর ফ্রিকোয়েন্সি ০ হলে (bn_freq.txt লোড হয়নি বা শব্দ নেই) nil — ফ্রিকোয়েন্সি ছাড়া নিরাপদ বাছাই সম্ভব নয়।
    func getBestAutoCorrection(for input: String) -> String? {
        preloadInBackground()
        let target = input.precomposedStringWithCanonicalMapping
        guard let targetScalars = DictionaryLoader.scalars(of: target), targetScalars.count >= 3 else { return nil }

        lock.lock()
        let ready = loaded
        let snapshot = storage
        lock.unlock()
        // freqs খালি = ফ্রিকোয়েন্সি এখনো বসেনি; শব্দ আগে থেকেই তালিকায় থাকলে সংশোধন লাগে না
        guard ready, snapshot.count > 0, !snapshot.freqs.isEmpty, !snapshot.contains(targetScalars) else { return nil }

        let count = targetScalars.count
        let maxCost = 0.4 + 1e-9 // ফ্লোটিং-পয়েন্ট ত্রুটি এড়াতে
        let firstScalar = targetScalars[0]

        var matches: [(freq: UInt32, cost: Double, length: Int, index: Int, word: String)] = []
        snapshot.buffer.withUnsafeBufferPointer { (buf: UnsafeBufferPointer<UInt16>) -> Void in
            // খরচ ≤ ০.৪ মানে একটিমাত্র সম্পাদনা, তাই দৈর্ঘ্য সর্বোচ্চ ±১
            for length in max(2, count - 1)...(count + 1) {
                guard let range = snapshot.ranges[length] else { continue }
                for index in range {
                    let entry = snapshot.entry(index, in: buf)
                    if !DictionaryLoader.sameClass(entry[0], firstScalar) { continue }
                    let cost = DictionaryLoader.phoneticCost(targetScalars, entry, limit: maxCost)
                    if cost <= maxCost {
                        matches.append((snapshot.freq(at: index), cost, length, index, String(decoding: entry, as: UTF16.self)))
                    }
                }
            }
        }

        matches.sort { (a, b) -> Bool in
            if a.freq != b.freq { return a.freq > b.freq }
            if a.cost != b.cost { return a.cost < b.cost }
            if a.length != b.length { return a.length < b.length }
            return a.index < b.index
        }

        guard let best = matches.first, best.freq > 0 else { return nil }
        let secondFreq: UInt64 = matches.count > 1 ? UInt64(matches[1].freq) : 0
        // UInt64 — UInt32 * 10 ওভারফ্লো করতে পারে
        guard UInt64(best.freq) >= secondFreq * 10 else { return nil }
        return best.word
    }

    /// লেখা অংশ দিয়ে শুরু হওয়া শব্দ। অন্তত ৩ স্ক্যালার দরকার।
    /// ক্রম: বেশি ফ্রিকোয়েন্সি আগে, তারপর ছোট শব্দ, তারপর তালিকার ক্রম।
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
        var matches: [(freq: UInt32, length: Int, index: Int, word: String)] = []
        snapshot.buffer.withUnsafeBufferPointer { (buf: UnsafeBufferPointer<UInt16>) -> Void in
            for length in (count + 1)...(count + 5) {
                guard let range = snapshot.ranges[length] else { continue }
                for index in range {
                    let entry = snapshot.entry(index, in: buf)
                    if entry.starts(with: targetScalars) {
                        matches.append((snapshot.freq(at: index), length, index, String(decoding: entry, as: UTF16.self)))
                    }
                }
            }
        }

        matches.sort { (a, b) -> Bool in
            if a.freq != b.freq { return a.freq > b.freq }
            if a.length != b.length { return a.length < b.length }
            return a.index < b.index
        }
        return matches.prefix(limit).map { $0.word }
    }

    // MARK: - Loading

    private func loadFromDisk() {
        // ধাপ ১: শব্দতালিকা (লাইন ধরে ধরে পড়ে)
        var grouped: [Int: [UInt16]]? = nil
        for url in DictionaryLoader.resourceURLs(named: "bangla_words") {
            if let result = DictionaryLoader.groupByLength(from: url) {
                grouped = result
                break
            }
        }

        var built = Storage()

        if let grouped = grouped {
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

        // ধাপ ২: ফ্রিকোয়েন্সি + সেরা নতুন শব্দ (শব্দ আগেই ব্যবহারযোগ্য; এটি শেষ হলে একবারে বদলে যায়)
        guard built.count > 0, let result = DictionaryLoader.loadFrequencies(for: built) else { return }
        var withFreqs = built
        withFreqs.freqs = result.freqs
        let finalStorage = result.newWords.isEmpty ? withFreqs : withFreqs.merged(adding: result.newWords)
        lock.lock()
        storage = finalStorage
        lock.unlock()
    }

    /// bundle-এ নাম অনুযায়ী `.txt` রিসোর্সের URL (Bundle.main আগে)
    private static func resourceURLs(named name: String) -> [URL] {
        var urls: [URL] = []
        let bundles: [Bundle] = [Bundle.main, Bundle(for: DictionaryLoader.self)]
        for bundle in bundles {
            if let url = bundle.url(forResource: name, withExtension: "txt"), !urls.contains(url) {
                urls.append(url)
            }
        }
        return urls
    }

    /// ফাইল লাইন ধরে ধরে পড়ে — পুরো ফাইল মেমোরিতে আনে না। লাইনের শেষের \n / \r বাদ। ফাইল খুলতে না পারলে false।
    @discardableResult
    private static func forEachLine(in url: URL, _ body: (String) -> Void) -> Bool {
        guard let file = fopen(url.path, "r") else { return false }
        defer { fclose(file) }
        var linePointer: UnsafeMutablePointer<CChar>? = nil
        var capacity = 0
        defer { free(linePointer) }

        while true {
            let length = getline(&linePointer, &capacity, file)
            if length < 0 { break }
            guard let pointer = linePointer else { break }

            var end = length
            while end > 0 {
                let byte = UInt8(bitPattern: pointer[end - 1])
                if byte == 0x0A || byte == 0x0D { end -= 1 } else { break }
            }

            let bytes = UnsafeBufferPointer(start: UnsafeRawPointer(pointer).assumingMemoryBound(to: UInt8.self), count: end)
            let line = String(decoding: bytes, as: UTF8.self)
            autoreleasepool { body(line) }
        }
        return true
    }

    /// শব্দতালিকা ফাইল লাইন ধরে পার্স করে: দৈর্ঘ্য -> ঐ দৈর্ঘ্যের সব (অনন্য) শব্দের স্ক্যালার পরপর। ফাইলের ক্রম বজায় থাকে।
    /// ডুপ্লিকেট বাদ দেওয়ার Set<String> শুধু এই ফাংশনের ভেতরে থাকে, শেষে ছাড়া পায়। ফাইল খুলতে না পারলে nil।
    private static func groupByLength(from url: URL) -> [Int: [UInt16]]? {
        var seen = Set<String>()
        seen.reserveCapacity(150_000)
        var grouped: [Int: [UInt16]] = [:]
        var isFirstLine = true

        let opened = forEachLine(in: url) { (rawLine: String) -> Void in
            var line = rawLine
            if isFirstLine {
                isFirstLine = false
                if line.hasPrefix("\u{FEFF}") { line.removeFirst() }
            }
            guard let token = line.split(maxSplits: 1, omittingEmptySubsequences: true, whereSeparator: { $0 == " " || $0 == "\t" || $0 == "," }).first else { return }
            let word = String(token).precomposedStringWithCanonicalMapping
            guard let scalars = DictionaryLoader.scalars(of: word), DictionaryLoader.containsBangla(scalars) else { return }
            if seen.insert(word).inserted {
                grouped[scalars.count, default: []].append(contentsOf: scalars)
            }
        }
        return opened ? grouped : nil
    }

    /// `bn_freq.txt` ("শব্দ সংখ্যা", ফাঁকা/ট্যাব দিয়ে আলাদা) লাইন ধরে পড়ে প্রতিটি শব্দ বাইনারি সার্চে খোঁজে।
    /// - পেলে: ফ্রিকোয়েন্সি বসায় (একই শব্দ একাধিকবার থাকলে বড় সংখ্যাটি)।
    /// - না পেলে এবং ফ্রিকোয়েন্সি > ০ এবং `isAcceptableNewWord`: `PendingWords`-এ জমা — সেরা `maxNewWords` টি থাকে।
    /// ফাইল না থাকলে nil (সব ফ্রিকোয়েন্সি ০ ধরা হয়, নতুন শব্দ যোগ হয় না)।
    private static func loadFrequencies(for storage: Storage) -> FrequencyResult? {
        guard let url = resourceURLs(named: "bn_freq").first else {
            print("⚠️ bn_freq.txt পাওয়া যায়নি — ফ্রিকোয়েন্সি ছাড়াই চলবে।")
            return nil
        }

        var freqs = [UInt32](repeating: 0, count: storage.count)
        var pending = PendingWords(capacity: maxNewWords)

        // বাইনারি সার্চের জন্য অস্থায়ী সাজানো সূচক (প্রতি দৈর্ঘ্যের পরিসরের ভেতরে); শেষে ছাড়া পায়।
        // মূল buffer/starts-এর ক্রম বদলায় না, তাই সাজেশনের tie-break ক্রম অক্ষত থাকে।
        var order = [Int32](repeating: 0, count: storage.count)
        for index in 0..<storage.count { order[index] = Int32(index) }

        var opened = false
        storage.buffer.withUnsafeBufferPointer { (buf: UnsafeBufferPointer<UInt16>) -> Void in
            for (_, range) in storage.ranges {
                order[range].sort { (x: Int32, y: Int32) -> Bool in
                    return storage.entry(Int(x), in: buf).lexicographicallyPrecedes(storage.entry(Int(y), in: buf))
                }
            }

            opened = forEachLine(in: url) { (line: String) -> Void in
                let parts = line.split(maxSplits: 2, omittingEmptySubsequences: true, whereSeparator: { $0 == " " || $0 == "\t" })
                guard parts.count >= 2, let rawCount = UInt64(parts[1]), rawCount > 0 else { return }
                let word = String(parts[0]).precomposedStringWithCanonicalMapping
                guard let scalars = DictionaryLoader.scalars(of: word) else { return }
                let value = UInt32(clamping: rawCount)

                if let wordIndex = storage.find(scalars, sortedOrder: order, in: buf) {
                    if value > freqs[wordIndex] { freqs[wordIndex] = value }
                } else if DictionaryLoader.isAcceptableNewWord(scalars) {
                    pending.offer(scalars, freq: value)
                }
            }
        }

        if !opened {
            print("⚠️ bn_freq.txt খোলা যায়নি — ফ্রিকোয়েন্সি ছাড়াই চলবে।")
            return nil
        }
        return FrequencyResult(freqs: freqs, newWords: pending.topWords())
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

    /// bn_freq.txt থেকে আসা নতুন শব্দ নেওয়ার শর্ত (আবর্জনা এড়াতে, শুধু নতুন শব্দের জন্য):
    /// সব স্ক্যালার বাংলা ব্লকে (U+0980–U+09FF), বাংলা অঙ্ক (U+09E6–U+09EF) নয়, আর প্রথম স্ক্যালার স্বরবর্ণ/ব্যঞ্জনবর্ণ (U+0985–U+09B9)।
    private static func isAcceptableNewWord(_ scalars: [UInt16]) -> Bool {
        guard let first = scalars.first, first >= 0x0985 && first <= 0x09B9 else { return false }
        for scalar in scalars {
            if scalar < 0x0980 || scalar > 0x09FF { return false }
            if scalar >= 0x09E6 && scalar <= 0x09EF { return false }
        }
        return true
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
