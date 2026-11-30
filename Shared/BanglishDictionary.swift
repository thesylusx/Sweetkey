import Foundation

/// ইংরেজি (লোনওয়ার্ড) শব্দ → বাংলা উচ্চারণ-বানান। যেমন: default → ডিফল্ট, mobile → মোবাইল।
/// কিবোর্ডে (বাংলা মোডে) আর ভয়েস ইনপুটে — Avro নিয়মে যাওয়ার আগে এই অভিধান দেখা হয়।
enum BanglishDictionary {

    /// শব্দ ছোট হাতের হলে বা শুধু প্রথম অক্ষর বড় হাতের হলে খোঁজে।
    /// মাঝখানে ইচ্ছাকৃত বড় অক্ষর (যেমন tOmar) থাকলে অভিধান বাদ, Avro নিয়ম চলে।
    static func lookup(_ word: String) -> String? {
        guard !word.isEmpty else { return nil }
        let tail = String(word.dropFirst())
        guard tail == tail.lowercased() else { return nil }
        return table[word.lowercased()]
    }

    /// প্রিফিক্স দিয়ে সাজেশন (অভিধানের শব্দ থেকে)
    static func suggestions(for prefix: String, limit: Int = 3) -> [String] {
        let key = prefix.lowercased()
        guard key.count >= 2 else { return [] }
        let matches = table.filter { $0.key.hasPrefix(key) && $0.key != key }
        let sorted = matches.sorted { first, second in
            if first.key.count != second.key.count { return first.key.count < second.key.count }
            return first.key < second.key
        }
        var result: [String] = []
        for item in sorted {
            if !result.contains(item.value) { result.append(item.value) }
            if result.count == limit { break }
        }
        return result
    }

    private static let table: [String: String] = {
        let pairs: [(String, String)] = [
            // ডিভাইস ও প্রযুক্তি
            ("default", "ডিফল্ট"), ("mobile", "মোবাইল"), ("phone", "ফোন"), ("smartphone", "স্মার্টফোন"),
            ("computer", "কম্পিউটার"), ("laptop", "ল্যাপটপ"), ("desktop", "ডেস্কটপ"), ("tablet", "ট্যাবলেট"),
            ("internet", "ইন্টারনেট"), ("software", "সফটওয়্যার"), ("hardware", "হার্ডওয়্যার"),
            ("app", "অ্যাপ"), ("application", "অ্যাপ্লিকেশন"), ("update", "আপডেট"), ("upgrade", "আপগ্রেড"),
            ("download", "ডাউনলোড"), ("upload", "আপলোড"), ("install", "ইনস্টল"), ("uninstall", "আনইনস্টল"),
            ("setting", "সেটিং"), ("settings", "সেটিংস"), ("password", "পাসওয়ার্ড"), ("account", "অ্যাকাউন্ট"),
            ("login", "লগইন"), ("logout", "লগআউট"), ("signup", "সাইনআপ"), ("user", "ইউজার"),
            ("admin", "অ্যাডমিন"), ("developer", "ডেভেলপার"), ("profile", "প্রোফাইল"), ("status", "স্ট্যাটাস"),
            ("keyboard", "কিবোর্ড"), ("button", "বাটন"), ("theme", "থিম"), ("color", "কালার"),
            ("font", "ফন্ট"), ("size", "সাইজ"), ("screen", "স্ক্রিন"), ("screenshot", "স্ক্রিনশট"),
            ("camera", "ক্যামেরা"), ("battery", "ব্যাটারি"), ("charger", "চার্জার"), ("charge", "চার্জ"),
            ("headphone", "হেডফোন"), ("speaker", "স্পিকার"), ("bluetooth", "ব্লুটুথ"), ("sim", "সিম"),
            ("wifi", "ওয়াইফাই"), ("data", "ডাটা"), ("network", "নেটওয়ার্ক"), ("server", "সার্ভার"),
            ("system", "সিস্টেম"), ("program", "প্রোগ্রাম"), ("project", "প্রজেক্ট"), ("github", "গিটহাব"),
            ("code", "কোড"), ("test", "টেস্ট"), ("error", "এরর"), ("bug", "বাগ"), ("feature", "ফিচার"),
            ("option", "অপশন"), ("version", "ভার্সন"), ("router", "রাউটার"), ("cable", "ক্যাবল"),
            ("cctv", "সিসিটিভি"), ("dns", "ডিএনএস"), ("vpn", "ভিপিএন"), ("cloudflare", "ক্লাউডফ্লেয়ার"),
            ("windows", "উইন্ডোজ"), ("android", "অ্যান্ড্রয়েড"), ("iphone", "আইফোন"), ("ios", "আইওএস"),
            ("apple", "অ্যাপল"), ("samsung", "স্যামসাং"), ("redmi", "রেডমি"), ("xiaomi", "শাওমি"),

            // ওয়েব ও সোশ্যাল
            ("email", "ইমেইল"), ("gmail", "জিমেইল"), ("message", "মেসেজ"), ("sms", "এসএমএস"),
            ("call", "কল"), ("video", "ভিডিও"), ("audio", "অডিও"), ("photo", "ফটো"), ("image", "ইমেজ"),
            ("file", "ফাইল"), ("folder", "ফোল্ডার"), ("link", "লিংক"), ("website", "ওয়েবসাইট"),
            ("web", "ওয়েব"), ("browser", "ব্রাউজার"), ("chrome", "ক্রোম"), ("safari", "সাফারি"),
            ("search", "সার্চ"), ("online", "অনলাইন"), ("offline", "অফলাইন"), ("facebook", "ফেসবুক"),
            ("youtube", "ইউটিউব"), ("google", "গুগল"), ("whatsapp", "হোয়াটসঅ্যাপ"),
            ("messenger", "মেসেঞ্জার"), ("instagram", "ইনস্টাগ্রাম"), ("telegram", "টেলিগ্রাম"),
            ("tiktok", "টিকটক"), ("twitter", "টুইটার"), ("emoji", "ইমোজি"), ("sticker", "স্টিকার"),
            ("gif", "জিআইএফ"), ("clipboard", "ক্লিপবোর্ড"), ("copy", "কপি"), ("paste", "পেস্ট"),
            ("cut", "কাট"), ("delete", "ডিলিট"), ("edit", "এডিট"), ("save", "সেভ"), ("share", "শেয়ার"),
            ("send", "সেন্ড"), ("reply", "রিপ্লাই"), ("forward", "ফরোয়ার্ড"), ("block", "ব্লক"),
            ("unblock", "আনব্লক"), ("mute", "মিউট"), ("like", "লাইক"), ("comment", "কমেন্ট"),
            ("subscribe", "সাবস্ক্রাইব"), ("follow", "ফলো"), ("post", "পোস্ট"), ("story", "স্টোরি"),
            ("live", "লাইভ"), ("notification", "নোটিফিকেশন"), ("permission", "পারমিশন"),
            ("access", "এক্সেস"), ("allow", "অ্যালাউ"), ("cancel", "ক্যান্সেল"), ("confirm", "কনফার্ম"),
            ("submit", "সাবমিট"), ("menu", "মেনু"), ("list", "লিস্ট"), ("table", "টেবিল"),
            ("chart", "চার্ট"), ("graph", "গ্রাফ"), ("note", "নোট"), ("voice", "ভয়েস"),
            ("alarm", "অ্যালার্ম"), ("timer", "টাইমার"), ("calendar", "ক্যালেন্ডার"), ("map", "ম্যাপ"),
            ("location", "লোকেশন"), ("address", "অ্যাড্রেস"),

            // কথোপকথন
            ("hello", "হ্যালো"), ("hi", "হাই"), ("bye", "বাই"), ("sorry", "সরি"), ("please", "প্লিজ"),
            ("thanks", "থ্যাংকস"), ("welcome", "ওয়েলকাম"), ("ok", "ওকে"), ("okay", "ওকে"), ("yes", "ইয়েস"),

            // ব্যবসা ও দোকান
            ("order", "অর্ডার"), ("delivery", "ডেলিভারি"), ("payment", "পেমেন্ট"), ("bkash", "বিকাশ"),
            ("nagad", "নগদ"), ("bank", "ব্যাংক"), ("card", "কার্ড"), ("cash", "ক্যাশ"), ("price", "প্রাইস"),
            ("discount", "ডিসকাউন্ট"), ("product", "প্রোডাক্ট"), ("perfume", "পারফিউম"), ("shop", "শপ"),
            ("customer", "কাস্টমার"), ("report", "রিপোর্ট"), ("balance", "ব্যালেন্স"), ("stock", "স্টক"),
            ("sales", "সেলস"), ("profit", "প্রফিট"), ("loss", "লস"), ("bill", "বিল"), ("invoice", "ইনভয়েস"),
            ("grocery", "গ্রোসারি"), ("market", "মার্কেট"), ("office", "অফিস"), ("meeting", "মিটিং"),
            ("manager", "ম্যানেজার"),

            // শিক্ষা ও স্বাস্থ্য
            ("class", "ক্লাস"), ("school", "স্কুল"), ("college", "কলেজ"), ("university", "ইউনিভার্সিটি"),
            ("exam", "এক্সাম"), ("result", "রেজাল্ট"), ("teacher", "টিচার"), ("student", "স্টুডেন্ট"),
            ("doctor", "ডাক্তার"), ("hospital", "হাসপাতাল"), ("medicine", "মেডিসিন"),

            // যানবাহন ও যন্ত্র
            ("car", "কার"), ("bus", "বাস"), ("train", "ট্রেন"), ("bike", "বাইক"), ("helmet", "হেলমেট"),
            ("engine", "ইঞ্জিন"), ("oil", "অয়েল"), ("service", "সার্ভিস"), ("tire", "টায়ার"),
            ("brake", "ব্রেক"), ("chain", "চেইন"), ("design", "ডিজাইন"), ("cad", "ক্যাড"), ("cam", "ক্যাম"),
            ("cnc", "সিএনসি"), ("machine", "মেশিন"), ("plastic", "প্লাস্টিক"), ("switch", "সুইচ"),
            ("socket", "সকেট"), ("pocket", "পকেট"),

            // বিনোদন ও গেম
            ("game", "গেম"), ("gamepad", "গেমপ্যাড"), ("level", "লেভেল"), ("player", "প্লেয়ার"),
            ("farm", "ফার্ম"), ("movie", "মুভি"), ("film", "ফিল্ম"), ("series", "সিরিজ"),
            ("music", "মিউজিক"), ("song", "সং"),

            // মোবাইল অপারেটর
            ("airtel", "এয়ারটেল"), ("grameenphone", "গ্রামীণফোন"), ("robi", "রবি"), ("banglalink", "বাংলালিংক")
        ]
        return Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }()
}
