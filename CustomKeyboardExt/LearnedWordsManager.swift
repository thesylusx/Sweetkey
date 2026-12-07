import Foundation

final class LearnedWordsManager {
    /// ⚙️ প্যানেলের "শেখা শব্দ মুছুন" এই নোটিফিকেশন পাঠায়; ম্যানেজার মেমোরি থেকেও খালি করে (নইলে পরের save-এ পুরোনো শব্দ ফিরে আসত)
    static let didResetNotification = Notification.Name("sweetkey.learnedWords.didReset")
    static let defaultsKey = "sweetkey.learnedWords"

    private let storageKey = LearnedWordsManager.defaultsKey
    private let maxWordsPerLanguage = 500
    private var banglaWords: [String: Int] = [:]
    private var englishWords: [String: Int] = [:]
    private var resetObserver: NSObjectProtocol?

    init() {
        resetObserver = NotificationCenter.default.addObserver(
            forName: LearnedWordsManager.didResetNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.load()
        }
    }

    deinit {
        if let observer = resetObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /// সবসময় KeyboardSettings.defaults থেকে পড়ে (App Group না থাকলে লোকাল মোড)
    func load() {
        guard let data = KeyboardSettings.defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(Storage.self, from: data) else {
            banglaWords = [:]
            englishWords = [:]
            return
        }
        banglaWords = decoded.bangla
        englishWords = decoded.english
    }

    func record(word: String, language: BanglaPhoneticEngine.Language) {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty, trimmed.count > 1 else { return }
        switch language {
        case .bangla:
            banglaWords[trimmed, default: 0] += 1
            if banglaWords.count > maxWordsPerLanguage { trim(&banglaWords) }
        case .english:
            englishWords[trimmed, default: 0] += 1
            if englishWords.count > maxWordsPerLanguage { trim(&englishWords) }
        }
        save()
    }

    /// ভুল কমিট হয়ে গেলে (যেমন Last Word Buffer দিয়ে ফেরত আনলে) শব্দটির গণনা এক কমায়
    func forget(word: String, language: BanglaPhoneticEngine.Language) {
        let key = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return }
        switch language {
        case .bangla:
            if let count = banglaWords[key] {
                if count <= 1 {
                    banglaWords.removeValue(forKey: key)
                } else {
                    banglaWords[key] = count - 1
                }
            }
        case .english:
            if let count = englishWords[key] {
                if count <= 1 {
                    englishWords.removeValue(forKey: key)
                } else {
                    englishWords[key] = count - 1
                }
            }
        }
        save()
    }

    /// অটো-কারেক্ট: শব্দটি বাংলা শেখা-তালিকায় আছে কিনা
    func contains(_ word: String) -> Bool {
        let key = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return !key.isEmpty && banglaWords[key] != nil
    }

    /// English অটো-কারেক্ট: শব্দটি ইংরেজি শেখা-তালিকায় অন্তত ২ বার এসেছে কি না (একবারের ভুল টাইপ "শেখা" ধরা হয় না)
    func containsEnglish(_ word: String) -> Bool {
        let key = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return false }
        return (englishWords[key] ?? 0) >= 2
    }

    func suggestions(for prefix: String, language: BanglaPhoneticEngine.Language) -> [String] {
        let lower = prefix.lowercased()
        let dict = language == .bangla ? banglaWords : englishWords
        return dict.filter { $0.key.hasPrefix(lower) && $0.key != lower }
            .sorted { $0.value > $1.value }.prefix(3).map { $0.key }
    }

    private func trim(_ dict: inout [String: Int]) {
        let sorted = dict.sorted { $0.value > $1.value }
        let topItems = sorted.prefix(maxWordsPerLanguage).map { ($0.key, $0.value) }
        dict = Dictionary(uniqueKeysWithValues: topItems)
    }

    private func save() {
        let storage = Storage(bangla: banglaWords, english: englishWords)
        guard let data = try? JSONEncoder().encode(storage) else { return }
        KeyboardSettings.defaults.set(data, forKey: storageKey)
    }

    private struct Storage: Codable {
        let bangla: [String: Int]
        let english: [String: Int]
    }
}
