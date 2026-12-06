import Foundation

/// বাংলা মোডে সংখ্যা বাংলা অঙ্কে (০–৯): নাম্বার রো, ১২৩ পেজ ও উপরের সারির লং-প্রেসে।
/// লং-প্রেস করলে ইংরেজি অঙ্ক (1–9, 0) বসে। ডায়াল-প্যাড (ফোন/নাম্বার ফিল্ড) সবসময় ইংরেজি অঙ্কে থাকে।
/// সেটিংস প্যানেলের টগল দিয়ে বন্ধ করা যায় (ডিফল্ট: চালু)।
enum BanglaDigits {

    private static let defaultsKey = "sweetkey.banglaDigits"

    /// ০ থেকে ৯ — ইনডেক্স = ইংরেজি অঙ্কের মান
    static let all: [String] = ["০", "১", "২", "৩", "৪", "৫", "৬", "৭", "৮", "৯"]

    static var enabled: Bool {
        get { return (KeyboardSettings.defaults.object(forKey: defaultsKey) as? Bool) ?? true }
        set { KeyboardSettings.defaults.set(newValue, forKey: defaultsKey) }
    }

    /// "5" → "৫" (শুধু বাংলা মোডে ও টগল চালু থাকলে); অন্যথায় ইনপুট অপরিবর্তিত
    static func localized(_ latin: String, isBanglaMode: Bool) -> String {
        guard isBanglaMode, enabled, latin.count == 1, let value = Int(latin) else { return latin }
        return all[value]
    }

    /// "৫" → "5" (লং-প্রেসের ইংরেজি বিকল্প); বাংলা অঙ্ক না হলে nil
    static func latin(forBangla id: String) -> String? {
        guard let index = all.firstIndex(of: id) else { return nil }
        return String(index)
    }
}
