import Foundation

/// শেখা শব্দের সংরক্ষণ-ফরম্যাট। কিবোর্ডের LearnedWordsManager যে key ও JSON ফরম্যাট ব্যবহার করে, এটা হুবহু সেটাই,
/// তাই Host App থেকে শব্দ দেখা, মোছা ও পরিষ্কার করা যায়।
enum LearnedWordsStore {

    struct Storage: Codable {
        var bangla: [String: Int]
        var english: [String: Int]
    }

    private static let storageKey = "sweetkey.learnedWords"

    static func load() -> Storage {
        guard let data = KeyboardSettings.defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(Storage.self, from: data) else {
            return Storage(bangla: [:], english: [:])
        }
        return decoded
    }

    static func save(_ storage: Storage) {
        guard let data = try? JSONEncoder().encode(storage) else { return }
        KeyboardSettings.defaults.set(data, forKey: storageKey)
    }

    static func clear() {
        save(Storage(bangla: [:], english: [:]))
    }
}
