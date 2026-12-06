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
        let key = word.lowercased()
        return table[key] ?? massiveLookup(key)
    }

    // MARK: - বড় অভিধান (banglish_dict.txt)

    private final class BundleToken {}

    private struct Entry {
        let key: String
        let value: String
        let freq: Int32
        let order: Int32   // ফাইলের ক্রম (সমান frequency-তে আগেরটা জেতার জন্য)
    }

    /// লাইন-প্রতি ফরম্যাট: `banglish bangla [frequency]` অথবা CSV `banglish,bangla[,frequency]`; `#` দিয়ে শুরু লাইন মন্তব্য।
    /// লোডের পর key-ক্রমে sorted array (একই key-এর একাধিক এন্ট্রিতে বেশি frequency জেতে, সমান হলে আগেরটা)।
    /// হুবহু খোঁজা ও প্রিফিক্স সাজেশন দুটোই binary search দিয়ে — আলাদা Dictionary রাখা হয় না (RAM সাশ্রয়)।
    /// প্রথম ব্যবহারে একবারই লোড হয় (thread-safe lazy static)। ফাইল না থাকলে খালি।
    private static let massive: [Entry] = loadMassive()

    /// ব্যাকগ্রাউন্ডে আগেভাগে লোড (প্রথম কিস্ট্রোকে যেন আটকে না যায়)
    static func preload() {
        DispatchQueue.global(qos: .utility).async { _ = massive }
    }

    private static func loadMassive() -> [Entry] {
        let name = "banglish_dict", ext = "txt"
        guard let url = Bundle.main.url(forResource: name, withExtension: ext)
                ?? Bundle(for: BundleToken.self).url(forResource: name, withExtension: ext),
              let data = try? Data(contentsOf: url, options: .alwaysMapped) else { return [] }

        var entries: [Entry] = []
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let bytes = raw.bindMemory(to: UInt8.self)
            // UTF-8 BOM থাকলে বাদ
            var lineStart = (bytes.count >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF) ? 3 : 0
            var order: Int32 = 0
            // mmap করা বাইট থেকে এক লাইন করে পড়া — পুরো ফাইল কখনো একটা String হয় না
            for index in 0...bytes.count {
                guard index == bytes.count || bytes[index] == 0x0A else { continue }
                if index > lineStart {
                    let line = String(decoding: UnsafeBufferPointer(rebasing: bytes[lineStart..<index]), as: UTF8.self)
                    if let entry = parse(line, order: order) {
                        entries.append(entry)
                        order &+= 1
                    }
                }
                lineStart = index + 1
            }
        }

        // key বাড়তি → frequency কমতি → ফাইলের ক্রম
        entries.sort { first, second in
            if first.key != second.key { return first.key < second.key }
            if first.freq != second.freq { return first.freq > second.freq }
            return first.order < second.order
        }

        // একই key-এর সেরা (প্রথম) এন্ট্রিটাই রাখা
        var unique: [Entry] = []
        unique.reserveCapacity(entries.count)
        for entry in entries {
            if let last = unique.last, last.key == entry.key { continue }
            unique.append(entry)
        }
        return unique
    }

    private static func parse(_ line: String, order: Int32) -> Entry? {
        guard !line.hasPrefix("#") else { return nil }
        // CSV (কমা আছে): শুধু কমা দিয়ে ভাগ; নইলে space/tab দিয়ে। দুই ক্ষেত্রেই trim + কোটেশন ছাঁটা
        let trimSet = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\""))
        let parts: [String]
        if line.contains(",") {
            parts = line.split(separator: ",", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: trimSet) }
        } else {
            parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\r" }).map(String.init)
        }
        guard parts.count >= 2, !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
        let key = parts[0].lowercased()
        // শুধু ফাঁকা/কনট্রোল-বিহীন ASCII key (সাজানো-ক্রম ও প্রিফিক্স সর্চের নির্ভরযোগ্যতার জন্য)
        guard key.utf8.allSatisfy({ $0 > 0x20 && $0 < 0x80 }) else { return nil }
        let freq = parts.count >= 3 ? Int32(clamping: Int(parts[2]) ?? 0) : 0
        return Entry(key: key, value: parts[1], freq: freq, order: order)
    }

    /// প্রথম যে ইনডেক্সে key >= target (binary search)
    private static func lowerBound(_ target: String, in entries: [Entry]) -> Int {
        var low = 0
        var high = entries.count
        while low < high {
            let mid = (low + high) / 2
            if entries[mid].key < target { low = mid + 1 } else { high = mid }
        }
        return low
    }

    private static func massiveLookup(_ key: String) -> String? {
        let entries = massive
        let index = lowerBound(key, in: entries)
        guard index < entries.count, entries[index].key == key else { return nil }
        return entries[index].value
    }

    /// বেশি frequency আগে; সমান হলে ছোট key (যা টাইপ করার সবচেয়ে কাছের) আগে
    private static func isBetter(_ first: Entry, _ second: Entry) -> Bool {
        if first.freq != second.freq { return first.freq > second.freq }
        return first.key.utf8.count < second.key.utf8.count
    }

    /// বড় অভিধান থেকে প্রিফিক্স সাজেশন: binary search-এ শুরুর জায়গা বের করে মিলে যাওয়া আশেপাশের অংশটুকু স্ক্যান
    /// (সর্বোচ্চ ৪০০০ এন্ট্রি), সেরা `limit` টির বাংলা শব্দ ফেরত। হুবহু মিল (যা আগের স্লটে আছে) বাদ।
    private static func massiveSuggestions(for prefix: String, limit: Int) -> [String] {
        let entries = massive
        guard !entries.isEmpty, limit > 0 else { return [] }
        let maxScan = 4000

        var best: [Entry] = []
        var index = lowerBound(prefix, in: entries)
        var scanned = 0
        while index < entries.count, scanned < maxScan {
            let entry = entries[index]
            index += 1
            guard entry.key.hasPrefix(prefix) else { break }
            scanned += 1
            if entry.key == prefix { continue }

            // একই বাংলা শব্দ দুইবার নয় — ভালোটা রাখা
            if let duplicate = best.firstIndex(where: { $0.value == entry.value }) {
                guard isBetter(entry, best[duplicate]) else { continue }
                best.remove(at: duplicate)
            }

            var position = best.count
            while position > 0, isBetter(entry, best[position - 1]) { position -= 1 }
            if position < limit {
                best.insert(entry, at: position)
                if best.count > limit { best.removeLast() }
            }
        }
        return best.map { $0.value }
    }

    /// প্রিফিক্স দিয়ে সাজেশন: আগে বড় অভিধান (frequency-ক্রমে), তারপর হাতে-লেখা ছোট তালিকা দিয়ে ভরাট
    static func suggestions(for prefix: String, limit: Int = 3) -> [String] {
        let key = prefix.lowercased()
        guard key.count >= 2 else { return [] }

        var result = massiveSuggestions(for: key, limit: limit)
        if result.count >= limit { return result }

        let matches = table.filter { $0.key.hasPrefix(key) && $0.key != key }
        let sorted = matches.sorted { first, second in
            if first.key.count != second.key.count { return first.key.count < second.key.count }
            return first.key < second.key
        }
        for item in sorted {
            if !result.contains(item.value) { result.append(item.value) }
            if result.count == limit { break }
        }
        return result
    }

    /// সব (ইংরেজি, বাংলা) জোড়া — অক্ষর-ক্রমে সাজানো (ফাজি ম্যাচিং এটা ব্যবহার করে)
    static func allPairs() -> [(String, String)] {
        var result: [(String, String)] = []
        for key in table.keys.sorted() {
            if let value = table[key] {
                result.append((key, value))
            }
        }
        return result
    }

    /// "ইংরেজি:বাংলা" ফরম্যাটের ফাঁকা-দিয়ে-আলাদা তালিকা থেকে জোড়া বানায় (বাংলা অংশে ফাঁকা থাকা চলবে না)
    private static func parseCompact(_ raw: String) -> [(String, String)] {
        var result: [(String, String)] = []
        for token in raw.split(whereSeparator: { $0.isWhitespace }) {
            let parts = token.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: true)
            if parts.count == 2 {
                result.append((String(parts[0]), String(parts[1])))
            }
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
        return Dictionary(pairs + BanglishDictionary.parseCompact(BanglishDictionary.extraEntries), uniquingKeysWith: { first, _ in first })
    }()

    // MARK: - সম্প্রসারিত অভিধান (৫০০+ নতুন শব্দ, "ইংরেজি:বাংলা")
    // একই key দুবার থাকলে আগেরটা (উপরের pairs) জেতে।

    private static let extraEntries = """
        number:নাম্বার time:টাইম date:ডেট day:ডে week:উইক problem:প্রবলেম solution:সলিউশন question:কোয়েশ্চন answer:আনসার point:পয়েন্ট
        idea:আইডিয়া plan:প্ল্যান team:টিম group:গ্রুপ friend:ফ্রেন্ড family:ফ্যামিলি party:পার্টি birthday:বার্থডে gift:গিফট surprise:সারপ্রাইজ
        tension:টেনশন life:লাইফ love:লাভ smart:স্মার্ট style:স্টাইল fashion:ফ্যাশন look:লুক cute:কিউট hot:হট cool:কুল
        fresh:ফ্রেশ fast:ফাস্ট slow:স্লো super:সুপার special:স্পেশাল normal:নরমাল simple:সিম্পল easy:ইজি hard:হার্ড free:ফ্রি
        open:ওপেন close:ক্লোজ start:স্টার্ট stop:স্টপ pause:পজ play:প্লে skip:স্কিপ next:নেক্সট back:ব্যাক home:হোম
        main:মেইন final:ফাইনাল first:ফার্স্ট last:লাস্ট new:নিউ old:ওল্ড big:বিগ small:স্মল full:ফুল half:হাফ
        double:ডাবল single:সিঙ্গেল total:টোটাল extra:এক্সট্রা minimum:মিনিমাম maximum:ম্যাক্সিমাম average:এভারেজ percent:পার্সেন্ট minute:মিনিট second:সেকেন্ড
        night:নাইট sunday:সানডে monday:মনডে tuesday:টিউসডে wednesday:ওয়েডনেসডে thursday:থার্সডে friday:ফ্রাইডে saturday:স্যাটারডে weekend:উইকএন্ড
        january:জানুয়ারি february:ফেব্রুয়ারি march:মার্চ april:এপ্রিল june:জুন july:জুলাই august:আগস্ট september:সেপ্টেম্বর october:অক্টোবর november:নভেম্বর december:ডিসেম্বর
        hobby:হবি chance:চান্স risk:রিস্ক focus:ফোকাস mood:মুড fun:ফান joke:জোক funny:ফানি mistake:মিসটেক

        database:ডেটাবেস backup:ব্যাকআপ restore:রিস্টোর reset:রিসেট restart:রিস্টার্ট reboot:রিবুট shutdown:শাটডাউন format:ফরম্যাট driver:ড্রাইভার storage:স্টোরেজ
        memory:মেমোরি processor:প্রসেসর cpu:সিপিইউ gpu:জিপিইউ disk:ডিস্ক drive:ড্রাইভ usb:ইউএসবি pendrive:পেনড্রাইভ mouse:মাউস monitor:মনিটর
        printer:প্রিন্টার scanner:স্ক্যানার webcam:ওয়েবক্যাম microphone:মাইক্রোফোন mic:মাইক earphone:ইয়ারফোন earbuds:ইয়ারবাডস powerbank:পাওয়ারব্যাংক adapter:অ্যাডাপ্টার plug:প্লাগ
        port:পোর্ট hdmi:এইচডিএমআই touch:টাচ display:ডিসপ্লে brightness:ব্রাইটনেস volume:ভলিউম silent:সাইলেন্ট vibration:ভাইব্রেশন ringtone:রিংটোন wallpaper:ওয়ালপেপার widget:উইজেট
        icon:আইকন shortcut:শর্টকাট automation:অটোমেশন script:স্ক্রিপ্ট extension:এক্সটেনশন plugin:প্লাগইন module:মডিউল library:লাইব্রেরি framework:ফ্রেমওয়ার্ক repository:রিপজিটরি
        commit:কমিট branch:ব্রাঞ্চ merge:মার্জ build:বিল্ড deploy:ডিপ্লয় release:রিলিজ debug:ডিবাগ compile:কম্পাইল terminal:টার্মিনাল command:কমান্ড
        token:টোকেন key:কী api:এপিআই url:ইউআরএল domain:ডোমেইন hosting:হোস্টিং cloud:ক্লাউড cache:ক্যাশ cookie:কুকি proxy:প্রক্সি
        firewall:ফায়ারওয়াল security:সিকিউরিটি privacy:প্রাইভেসি encryption:এনক্রিপশন antivirus:অ্যান্টিভাইরাস virus:ভাইরাস hacker:হ্যাকার hack:হ্যাক crack:ক্র্যাক mod:মড
        sideload:সাইডলোড jailbreak:জেলব্রেক tweak:টুইক

        snapchat:স্ন্যাপচ্যাট linkedin:লিংকডইন pinterest:পিনটারেস্ট reddit:রেডিট discord:ডিসকর্ড zoom:জুম skype:স্কাইপ netflix:নেটফ্লিক্স spotify:স্পটিফাই amazon:অ্যামাজন
        daraz:দারাজ uber:উবার pathao:পাঠাও foodpanda:ফুডপান্ডা rocket:রকেট paypal:পেপ্যাল microsoft:মাইক্রোসফট excel:এক্সেল powerpoint:পাওয়ারপয়েন্ট pdf:পিডিএফ
        photoshop:ফটোশপ canva:ক্যানভা capcut:ক্যাপকাট meta:মেটা chatgpt:চ্যাটজিপিটি gemini:জেমিনি claude:ক্লড linux:লিনাক্স mac:ম্যাক macbook:ম্যাকবুক
        ipad:আইপ্যাড airpods:এয়ারপডস oppo:অপো vivo:ভিভো realme:রিয়েলমি nokia:নোকিয়া huawei:হুয়াওয়ে walton:ওয়ালটন symphony:সিম্ফনি intel:ইন্টেল
        nvidia:এনভিডিয়া amd:এএমডি asus:এসুস lenovo:লেনোভো acer:এসার dell:ডেল toyota:টয়োটা honda:হন্ডা suzuki:সুজুকি yamaha:ইয়ামাহা bajaj:বাজাজ

        quantity:কোয়ান্টিটি amount:অ্যামাউন্ট budget:বাজেট income:ইনকাম expense:এক্সপেন্স cost:কস্ট rate:রেট tax:ট্যাক্স vat:ভ্যাট due:ডিউ paid:পেইড
        unpaid:আনপেইড credit:ক্রেডিট debit:ডেবিট loan:লোন interest:ইন্টারেস্ট saving:সেভিং savings:সেভিংস deposit:ডিপোজিট withdraw:উইথড্র transfer:ট্রান্সফার
        transaction:ট্রানজ্যাকশন receipt:রিসিপ্ট memo:মেমো voucher:ভাউচার coupon:কুপন offer:অফার sale:সেল brand:ব্র্যান্ড quality:কোয়ালিটি original:অরিজিনাল
        fake:ফেইক warranty:ওয়ারেন্টি guarantee:গ্যারান্টি return:রিটার্ন refund:রিফান্ড exchange:এক্সচেঞ্জ courier:কুরিয়ার parcel:পার্সেল shipping:শিপিং cod:সিওডি
        cart:কার্ট wishlist:ইউশলিস্ট category:ক্যাটাগরি collection:কালেকশন variant:ভ্যারিয়েন্ট sample:স্যাম্পল demo:ডেমো trial:ট্রায়াল subscription:সাবস্ক্রিপশন premium:প্রিমিয়াম
        pro:প্রো lite:লাইট plus:প্লাস business:বিজনেস company:কোম্পানি partner:পার্টনার owner:ওনার seller:সেলার buyer:বায়ার supplier:সাপ্লায়ার
        vendor:ভেন্ডর agent:এজেন্ট staff:স্টাফ salary:স্যালারি bonus:বোনাস commission:কমিশন contract:কন্ট্রাক্ট agreement:এগ্রিমেন্ট license:লাইসেন্স

        subject:সাবজেক্ট course:কোর্স lesson:লেসন homework:হোমওয়ার্ক assignment:অ্যাসাইনমেন্ট notes:নোটস page:পেজ chapter:চ্যাপ্টার syllabus:সিলেবাস routine:রুটিন
        schedule:শিডিউল admission:অ্যাডমিশন certificate:সার্টিফিকেট degree:ডিগ্রি diploma:ডিপ্লোমা engineer:ইঞ্জিনিয়ার engineering:ইঞ্জিনিয়ারিং technician:টেকনিশিয়ান mechanic:মেকানিক
        electrician:ইলেকট্রিশিয়ান plumber:প্লাম্বার pilot:পাইলট nurse:নার্স patient:পেশেন্ট clinic:ক্লিনিক pharmacy:ফার্মেসি capsule:ক্যাপসুল syrup:সিরাপ injection:ইনজেকশন
        gym:জিম exercise:এক্সারসাইজ diet:ডায়েট protein:প্রোটিন vitamin:ভিটামিন calorie:ক্যালরি yoga:যোগা football:ফুটবল cricket:ক্রিকেট match:ম্যাচ
        goal:গোল score:স্কোর tournament:টুর্নামেন্ট captain:ক্যাপ্টেন coach:কোচ ground:গ্রাউন্ড stadium:স্টেডিয়াম ticket:টিকেট

        restaurant:রেস্টুরেন্ট hotel:হোটেল burger:বার্গার pizza:পিজ্জা sandwich:স্যান্ডউইচ biscuit:বিস্কুট chocolate:চকলেট cake:কেক icecream:আইসক্রিম juice:জুস
        coffee:কফি soda:সোডা cola:কোলা chips:চিপস noodles:নুডলস pasta:পাস্তা chicken:চিকেন beef:বিফ mutton:মাটন kabab:কাবাব biryani:বিরিয়ানি
        sauce:সস ketchup:কেচাপ butter:বাটার cheese:চিজ lemon:লেমন packet:প্যাকেট glass:গ্লাস plate:প্লেট fridge:ফ্রিজ freezer:ফ্রিজার
        oven:ওভেন microwave:মাইক্রোওয়েভ blender:ব্লেন্ডার cooker:কুকার fan:ফ্যান light:লাইট bulb:বাল্ব tv:টিভি ac:এসি heater:হিটার geyser:গিজার
        inverter:ইনভার্টার generator:জেনারেটর voltage:ভোল্টেজ ampere:অ্যাম্পিয়ার watt:ওয়াট wire:ওয়্যার breaker:ব্রেকার fuse:ফিউজ meter:মিটার transformer:ট্রান্সফরমার multiplug:মাল্টিপ্লাগ
        sofa:সোফা mattress:ম্যাট্রেস pillow:পিলো curtain:কার্টেন carpet:কার্পেট tiles:টাইলস paint:পেইন্ট cement:সিমেন্ট rod:রড lock:লক cupboard:কাবার্ড locker:লকার
        shirt:শার্ট tshirt:টিশার্ট pant:প্যান্ট jeans:জিন্স jacket:জ্যাকেট hoodie:হুডি jogger:জগার polo:পোলো sneaker:স্নিকার sandal:স্যান্ডেল socks:সক্স
        cap:ক্যাপ mask:মাস্ক sunglass:সানগ্লাস watch:ওয়াচ belt:বেল্ট wallet:ওয়ালেট bag:ব্যাগ umbrella:আমব্রেলা shampoo:শ্যাম্পু lotion:লোশন cream:ক্রিম powder:পাউডার spray:স্প্রে

        motorcycle:মোটরসাইকেল scooter:স্কুটার cycle:সাইকেল truck:ট্রাক van:ভ্যান taxi:ট্যাক্সি cng:সিএনজি ambulance:অ্যাম্বুলেন্স pickup:পিকআপ tractor:ট্রাক্টর lorry:লরি
        launch:লঞ্চ ship:শিপ plane:প্লেন flight:ফ্লাইট airport:এয়ারপোর্ট station:স্টেশন stand:স্ট্যান্ড signal:সিগন্যাল traffic:ট্রাফিক petrol:পেট্রোল diesel:ডিজেল
        octane:অকটেন fuel:ফুয়েল gear:গিয়ার clutch:ক্লাচ tank:ট্যাংক tyre:টায়ার horn:হর্ন mirror:মিরর indicator:ইন্ডিকেটর speed:স্পিড mileage:মাইলেজ
        parking:পার্কিং garage:গ্যারাজ workshop:ওয়ার্কশপ spare:স্পেয়ার parts:পার্টস accessories:অ্যাক্সেসরিজ exhaust:এক্সহস্ট silencer:সাইলেন্সার spring:স্প্রিং bearing:বিয়ারিং piston:পিস্টন
        filter:ফিল্টার sensor:সেন্সর abs:এবিএস disc:ডিস্ক tubeless:টিউবলেস sprocket:স্প্রকেট pump:পাম্প motor:মোটর washer:ওয়াশার nozzle:নজল pressure:প্রেশার

        layout:লেআউট sketch:স্কেচ drawing:ড্রয়িং model:মডেল render:রেন্ডার vector:ভেক্টর raster:রাস্টার layer:লেয়ার scale:স্কেল dimension:ডাইমেনশন
        tolerance:টলারেন্স thickness:থিকনেস width:উইডথ height:হাইট length:লেংথ depth:ডেপথ radius:রেডিয়াস diameter:ডায়ামিটার angle:অ্যাঙ্গেল inch:ইঞ্চি
        feet:ফিট centimeter:সেন্টিমিটার millimeter:মিলিমিটার kilogram:কিলোগ্রাম gram:গ্রাম liter:লিটার kilometer:কিলোমিটার mm:মিমি cm:সেমি kg:কেজি km:কিমি
        toolpath:টুলপাথ gcode:জিকোড dxf:ডিএক্সএফ svg:এসভিজি png:পিএনজি jpg:জেপিজি mp4:এমপি৪ mp3:এমপি৩ plywood:প্লাইউড mdf:এমডিএফ
        veneer:ভেনিয়ার polish:পলিশ laminate:ল্যামিনেট bit:বিট spindle:স্পিন্ডল vacuum:ভ্যাকুয়াম laser:লেজার

        chat:চ্যাট inbox:ইনবক্স mention:মেনশন tag:ট্যাগ hashtag:হ্যাশট্যাগ trending:ট্রেন্ডিং viral:ভাইরাল reel:রিল reels:রিলস shorts:শর্টস channel:চ্যানেল
        followers:ফলোয়ার্স moderator:মডারেটর member:মেম্বার request:রিকোয়েস্ট invite:ইনভাইট join:জয়েন leave:লিভ create:ক্রিয়েট add:অ্যাড remove:রিমুভ
        restrict:রিস্ট্রিক্ট verify:ভেরিফাই verified:ভেরিফাইড otp:ওটিপি pin:পিন scan:স্ক্যান qr:কিউআর barcode:বারকোড selfie:সেলফি effect:ইফেক্ট caption:ক্যাপশন
        thumbnail:থাম্বনেইল subtitle:সাবটাইটেল trailer:ট্রেলার episode:এপিসোড season:সিজন streaming:স্ট্রিমিং torrent:টরেন্ট magnet:ম্যাগনেট playlist:প্লেলিস্ট podcast:পডকাস্ট
        album:অ্যালবাম radio:রেডিও news:নিউজ breaking:ব্রেকিং

        accept:অ্যাকসেপ্ট reject:রিজেক্ট approve:অ্যাপ্রুভ pending:পেন্ডিং failed:ফেইলড success:সাকসেস warning:ওয়ার্নিং alert:অ্যালার্ট info:ইনফো help:হেল্প
        support:সাপোর্ট feedback:ফিডব্যাক review:রিভিউ rating:রেটিং star:স্টার refresh:রিফ্রেশ reload:রিলোড sync:সিংক connect:কানেক্ট disconnect:ডিসকানেক্ট
        connected:কানেক্টেড available:অ্যাভেইলেবল enable:এনাবল disable:ডিজেবল enabled:এনাবলড disabled:ডিজেবলড select:সিলেক্ট selected:সিলেক্টেড drag:ড্র্যাগ drop:ড্রপ
        swipe:সোয়াইপ scroll:স্ক্রল click:ক্লিক tap:ট্যাপ press:প্রেস hold:হোল্ড type:টাইপ typing:টাইপিং enter:এন্টার space:স্পেস shift:শিফট
        tab:ট্যাব escape:এসকেপ backspace:ব্যাকস্পেস caps:ক্যাপস unlock:আনলক fingerprint:ফিঙ্গারপ্রিন্ট face:ফেস pattern:প্যাটার্ন passcode:পাসকোড

        sir:স্যার madam:ম্যাডাম boss:বস bro:ব্রো guys:গাইজ boy:বয় girl:গার্ল baby:বেবি sweet:সুইট dear:ডিয়ার darling:ডার্লিং miss:মিস mr:মিস্টার mrs:মিসেস
        congratulations:কনগ্র্যাচুলেশনস congrats:কনগ্র্যাটস sure:শিওর fine:ফাইন great:গ্রেট good:গুড best:বেস্ট nice:নাইস awesome:অসাম wow:ওয়াও oops:ওপস
        perfect:পারফেক্ট correct:কারেক্ট wrong:রং right:রাইট left:লেফট true:ট্রু false:ফলস morning:মর্নিং afternoon:আফটারনুন evening:ইভনিং
        holiday:হলিডে vacation:ভ্যাকেশন tour:ট্যুর trip:ট্রিপ travel:ট্রাভেল booking:বুকিং room:রুম resort:রিসোর্ট beach:বিচ picnic:পিকনিক camping:ক্যাম্পিং
        photography:ফটোগ্রাফি photographer:ফটোগ্রাফার studio:স্টুডিও event:ইভেন্ট wedding:ওয়েডিং stage:স্টেজ decoration:ডেকোরেশন catering:ক্যাটারিং invitation:ইনভিটেশন sound:সাউন্ড dj:ডিজে
        """
}
