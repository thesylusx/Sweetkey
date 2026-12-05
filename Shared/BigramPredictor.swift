import Foundation

/// `bn_bigrams.txt` ("শব্দ১ শব্দ২ সংখ্যা") থেকে পরের-শব্দ অনুমান। পুরো ফাইল RAM-এ নেওয়া হয় না:
/// ৬৪KB টুকরোয় পড়ে লাইনের শুরু বাইট-তুলনায় মেলানো হয়, শুধু মিলে যাওয়া লাইন parse হয়।
enum BigramPredictor {

    private struct Entry { let word: String; let count: Int }
    private final class BundleToken {}

    private static let chunkSize = 64 * 1024
    private static let maxKeep = 8
    private static let cacheLimit = 32
    private static let lock = NSLock()
    private static var cache: [String: [Entry]] = [:]

    private static let fileURL: URL? = {
        for bundle in [Bundle(for: BundleToken.self), Bundle.main] {
            if let url = bundle.url(forResource: "bn_bigrams", withExtension: "txt") { return url }
        }
        return nil
    }()

    static func predictions(for previousWord: String, limit: Int) -> [String] {
        let key = previousWord.trimmingCharacters(in: .whitespacesAndNewlines)
        guard limit > 0, !key.isEmpty, let url = fileURL else { return [] }

        lock.lock()
        let cached = cache[key]
        lock.unlock()

        let entries = cached ?? scan(url: url, key: key)
        if cached == nil {
            lock.lock()
            if cache.count >= cacheLimit { cache.removeAll() }
            cache[key] = entries
            lock.unlock()
        }
        return entries.prefix(limit).map { $0.word }
    }

    private static func scan(url: URL, key: String) -> [Entry] {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return [] }
        defer { try? handle.close() }

        let prefix = Array(key.utf8)
        var best: [Entry] = []
        var carry = Data()
        while let chunk = try? handle.read(upToCount: chunkSize), !chunk.isEmpty {
            carry.append(chunk)
            guard let lastNewline = carry.lastIndex(of: 0x0A) else { continue }
            consume(carry.prefix(through: lastNewline), prefix: prefix, into: &best)
            carry = Data(carry.suffix(from: lastNewline + 1))
        }
        consume(carry, prefix: prefix, into: &best)
        return best
    }

    private static func consume(_ data: Data, prefix: [UInt8], into best: inout [Entry]) {
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let bytes = raw.bindMemory(to: UInt8.self)
            let total = bytes.count
            var lineStart = 0
            while lineStart < total {
                var lineEnd = lineStart
                while lineEnd < total && bytes[lineEnd] != 0x0A { lineEnd += 1 }
                if lineEnd - lineStart > prefix.count + 1, startsWith(bytes, lineStart, prefix) {
                    let separator = bytes[lineStart + prefix.count]
                    if separator == 0x20 || separator == 0x09 {
                        record(bytes, from: lineStart + prefix.count + 1, to: lineEnd, into: &best)
                    }
                }
                lineStart = lineEnd + 1
            }
        }
    }

    private static func startsWith(_ bytes: UnsafeBufferPointer<UInt8>, _ start: Int, _ prefix: [UInt8]) -> Bool {
        for offset in 0..<prefix.count where bytes[start + offset] != prefix[offset] { return false }
        return true
    }

    /// বাকি অংশ = "শব্দ২ সংখ্যা"; সংখ্যা না থাকলে/ভুল হলে ১ ধরা হয়
    private static func record(_ bytes: UnsafeBufferPointer<UInt8>, from: Int, to: Int, into best: inout [Entry]) {
        let rest = String(decoding: UnsafeBufferPointer(rebasing: bytes[from..<to]), as: UTF8.self)
        let parts = rest.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\r" })
        guard let word = parts.first else { return }
        let count = parts.count > 1 ? (Int(parts[1]) ?? 1) : 1
        best.append(Entry(word: String(word), count: count))
        best.sort { $0.count > $1.count }
        if best.count > maxKeep { best.removeLast() }
    }
}
