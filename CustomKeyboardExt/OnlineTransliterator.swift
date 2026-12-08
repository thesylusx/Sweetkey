import UIKit

// MARK: - অনলাইন ট্রান্সলিটারেশন (Google Input Tools, bn-t-i0-und)
// Gboard / Google Input Tools-এর মতো: যেকোনো এলোমেলো Banglish বানান (vool, karekt, tim) থেকে ranked বাংলা প্রার্থী।
// শুধু কিবোর্ড এক্সটেনশনে (Full Access লাগে)। অফলাইন/ব্যর্থ হলে আগের অফলাইন ইঞ্জিনই কাজ করে।
// গোপনীয়তা: যে ইংরেজি অক্ষরগুলো বাফারে টাইপ হচ্ছে (শুধু বর্তমান শব্দ) Google-এ যায়; পাসওয়ার্ড/ইমেইল/URL ফিল্ডে যায় না;
// ⚙️ সেটিংসে "অনলাইন সাজেশন" টগলে বন্ধ করা যায়।

final class OnlineTransliterator {

    static let shared = OnlineTransliterator()

    // MARK: - Settings (UserDefaults.standard, ডিফল্ট চালু)

    private static let enabledKey = "sweetkey.onlineSuggest"
    private static let preferredKey = "sweetkey.onlinePreferred"

    static var enabled: Bool {
        get { (KeyboardSettings.defaults.object(forKey: enabledKey) as? Bool) ?? true }
        set { KeyboardSettings.defaults.set(newValue, forKey: enabledKey) }
    }

    /// ইউজার সাজেশনে ট্যাপ করে যে শব্দ বেছেছে: folded Banglish -> বাংলা। স্পেসে সেটাই বসে।
    static func preferred(for folded: String) -> String? {
        let map = KeyboardSettings.defaults.dictionary(forKey: preferredKey) as? [String: String]
        return map?[folded]
    }

    static func setPreferred(_ bangla: String, for folded: String) {
        guard !folded.isEmpty, !bangla.isEmpty else { return }
        var map = (KeyboardSettings.defaults.dictionary(forKey: preferredKey) as? [String: String]) ?? [:]
        if map.count > 3000 { map.removeAll() }
        map[folded] = bangla
        KeyboardSettings.defaults.set(map, forKey: preferredKey)
    }

    // MARK: - State (শুধু main thread)

    private var cache: [String: [String]] = [:]
    private var pending: DispatchWorkItem?
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 3
        config.timeoutIntervalForResource = 4
        config.waitsForConnectivity = false
        session = URLSession(configuration: config)
    }

    /// আগে এনে রাখা প্রার্থী (স্পেসে সাথে সাথে বসানোর জন্য)
    func cached(_ word: String) -> [String]? {
        return cache[word.lowercased()]
    }

    /// ১২০ms debounce দিয়ে প্রার্থী আনে। `completion` সবসময় main thread-এ; ব্যর্থ হলে খালি অ্যারে।
    /// নতুন কল এলে আগের অপেক্ষমাণ (এখনো পাঠানো হয়নি) কল বাতিল।
    func suggest(for word: String, completion: @escaping ([String]) -> Void) {
        pending?.cancel()
        let key = word.lowercased()
        guard !key.isEmpty else { return }
        if let hit = cache[key] {
            completion(hit)
            return
        }
        let work = DispatchWorkItem { [weak self] in
            self?.fetch(key, completion: completion)
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    private func fetch(_ key: String, completion: @escaping ([String]) -> Void) {
        var components = URLComponents(string: "https://inputtools.google.com/request")
        components?.queryItems = [
            URLQueryItem(name: "text", value: key),
            URLQueryItem(name: "itc", value: "bn-t-i0-und"),
            URLQueryItem(name: "num", value: "8"),
            URLQueryItem(name: "cp", value: "0"),
            URLQueryItem(name: "cs", value: "1"),
            URLQueryItem(name: "ie", value: "utf-8"),
            URLQueryItem(name: "oe", value: "utf-8"),
            URLQueryItem(name: "app", value: "test")
        ]
        guard let url = components?.url else {
            completion([])
            return
        }
        session.dataTask(with: url) { [weak self] data, _, _ in
            let result = OnlineTransliterator.parse(data)
            DispatchQueue.main.async {
                guard let self = self else { return }
                if !result.isEmpty {
                    if self.cache.count > 500 { self.cache.removeAll() }
                    self.cache[key] = result
                }
                completion(result)
            }
        }.resume()
    }

    /// ["SUCCESS",[["vool",["ভুল","ভূল",...],[],{...}]]] -> ["ভুল","ভূল",...]
    private static func parse(_ data: Data?) -> [String] {
        guard let data = data,
              let json = try? JSONSerialization.jsonObject(with: data) as? [Any],
              json.count >= 2,
              (json[0] as? String) == "SUCCESS",
              let groups = json[1] as? [Any],
              let first = groups.first as? [Any],
              first.count >= 2,
              let candidates = first[1] as? [String] else { return [] }
        return candidates.filter { !$0.isEmpty }
    }
}

extension KeyboardViewController {

    /// অনলাইন সাজেশন চলবে কি না: টগল চালু + Full Access + সাধারণ টেক্সট ফিল্ড (পাসওয়ার্ড/ইমেইল/URL নয়)
    var onlineSuggestAllowed: Bool {
        return OnlineTransliterator.enabled && hasFullAccess && context == .standard
    }
}
