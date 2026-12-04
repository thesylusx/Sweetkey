# Sweetkey — CHANGELOG

প্রতিটি এন্ট্রিতে তারিখ, ফাইল ও কী বদলেছে লেখা থাকে। **বর্তমান অবস্থা `PROJECT_STATUS.md`-এ**; পুরোনো ইতিহাস `PROJECT_NOTES.md`-এ। নতুন এন্ট্রি ওপরে।

## ৪ ডিসেম্বর ২০২৬ (সকাল ৬টার পর) — commit `4940c83`

### বাগ ফিক্স: অটো-কারেক্ট ও সাজেশন
- **সমস্যা:** বড় শব্দতালিকা যোগ হওয়ার পর স্পেসে অটো-কারেক্ট সঠিক ফোনেটিক ফল বদলে ফেলছিল (`parini` → পাণিনি, কারণ পারিনি তালিকায় নেই, পাণিনি দূরত্ব ১); সাজেশনের আলগা ফাজি মিলে `mitar` → মিথ্যা, `likhle` → লাইক আসছিল।
- `Shared/AvroConverter.swift`: `autoCorrectEnabled` ডিফল্ট `false` — স্পেসে Avro-র ফল যেমন আছে তেমনই বসে। চালু করলেও আর শব্দতালিকার "নিকটতম শব্দ" দিয়ে বদলায় না (শুধু কড়া ধ্বনি-মিল)। শব্দ বদলাতে চাইলে সাজেশন বারের শব্দে ট্যাপ। `KeyboardViewController` বদলাতে হয়নি।
- **নতুন `TightFuzzy` (private, সাজেশন বারের জন্য):** `BanglaFuzzyMatcher.normalize/distance` ব্যবহার করে, কিন্তু সমান দৈর্ঘ্য শর্ত (৭+ অক্ষরে ১ তফাত), ৩ বা কম অক্ষরে শুধু হুবহু, ৪–৬ অক্ষরে দূরত্ব ≤ ০.৫, ৭+ অক্ষরে ≤ ১.০। `BanglaFuzzyMatcher.swift` বদলানো হয়নি।
- `dictionarySuggestions`: শব্দতালিকার "নিকটতম শব্দ" ফলব্যাক বাদ; `Tumi`-র মতো শব্দে ফোনেটিক বিকল্প (টুমি) সাজেশনে যোগ।
- **Tumi:** অভিধান-অগ্রাধিকার এখন `convert()`-এর সবার আগে (Banglish অভিধানেরও আগে) — `Tumi` = তুমি।

### সেটিংস প্যানেল (`CustomKeyboardExt/SettingsPanel.swift`)
- নতুন টগল: **Sound**, **Number Row**, **Hide Emoji Button**, **Key Preview**; নতুন **Gemini API Key** ফিল্ড (+ Paste)। GIPHY ফিল্ড আগের মতো। লেআউট-টগল (নাম্বার রো, ইমোজি বাটন, কী প্রিভিউ) সেভ করে `settingsPanelDidChangeLayout()` ডাকে → কিবোর্ড সাথে সাথে রিলোড।
- মান লেখার জন্য `KeyboardSettings.defaults.set(_, forKey: Key.*.rawValue)` (`KeyboardSettings.swift` বদলানো হয়নি; ওই সদস্যগুলো get-only)।
- **Number Row বাগের আসল কারণ:** ইউজার অ্যাপের টগল চালু করেছিলেন; অ্যাপ ও কিবোর্ডের স্টোরেজ আলাদা, তাই কিবোর্ডে পৌঁছায়নি। লেআউট কোডে ভুল ছিল না।

### যাচাই বাকি
- কিছুই compile করা হয়নি (`BanglishDictionary.allPairs()`, `BanglaFuzzyMatcher.normalize/distance` প্রবেশাধিকার ধরে নেওয়া)। ডিভাইসে পরীক্ষা: parini, larini, likhle, mitar, Tumi, Number Row টগল।

## ৪ ডিসেম্বর ২০২৬ (সকাল ৫টার পর) — বড় শব্দতালিকা (`bangla_words.txt`)

### `Shared/DictionaryLoader.swift`
- ইউজার `Shared/bangla_words.txt` (~১.৯৬MB) আপলোড করেছেন। লোডার এটাই পড়ে (`Bundle.main` ও `Bundle(for:)`-এ খোঁজে)।
- **পার্সিং:** লাইনের প্রথম টোকেন (ফাঁকা/ট্যাব/কমা পর্যন্ত); বাংলা হরফ নেই এমন লাইন বাদ; BOM বাদ; সব শব্দ NFC-তে সাধারণীকৃত (`য়` ইত্যাদি ক্যোয়ারির সাথে একইভাবে মেলে)।
- **মেমোরি:** শব্দের স্ক্যালার `[UInt16]` (সব বাংলা হরফ BMP-তে); দৈর্ঘ্য-ভিত্তিক বাকেট।
- **`nearestWord(to:maxDistance:requireSameFirstLetter:)`:** দূরত্ব ১-এ ডিপি ছাড়া O(n) দ্রুত পথ (কোনো অ্যারে বরাদ্দ নেই), তাই কিবোর্ডের সাজেশন (মেইন থ্রেড) আটকায় না। `requireSameFirstLetter` ডিফল্ট `true` — নাম/নতুন শব্দকে ভুল শব্দে বদলানো কমায়। দূরত্ব ≥২-এর জন্য আগের Levenshtein।
- নতুন `wordCount`। পুরোনো `words`, `load()`, `contains(_:)`, `isLoaded` আগের মতো।
- `project.yml`-এর `preGenCommand` `Scripts/download_dict.sh` চালায় — ফাইল আগে থেকে থাকলে ডাউনলোড বাদ। তাই আপলোড করা ফাইলই ব্যবহার হবে।

### যাচাই বাকি
- কিবোর্ড এক্সটেনশনের মেমোরি সীমা (~৫০–৬০MB): ~১ লাখ শব্দে ১০–২০MB ধরা হয়েছে। ফাইলটি IPA-র কিবোর্ড অংশে আছে কি না। লোডে কত সময় লাগে।

## ৪ ডিসেম্বর ২০২৬ (পরে) — commit `f79bfec`

### `CustomKeyboardExt/KeyboardViewController.swift` চার ফাইলে ভাগ
- `KeyboardViewController.swift` (১০.৯KB), `KeyboardLayoutExt.swift` (১২.৬KB), `KeyboardTypingExt.swift` (১১.৯KB), `KeyboardPanelExt.swift` (১৩.৬KB, সব delegate)। লজিক অপরিবর্তিত; শুধু `private` সরানো। কারণ: টুলের ফাইল-আকারের সীমা।

### গ্লাস ইফেক্ট
- `viewDidLoad` ও `applyTheme()` দুটোতেই `view.backgroundColor = .clear`; সবার পেছনে `UIVisualEffectView` (`blurView`, `.systemThinMaterial`); থিমের `background` ৪৫% alpha tint।

### বাংলা মোডে শিফট
- `updateAutoShift()`: বাংলায় অটো-শিফট নয়; ৩s-এর বেশি পুরোনো `.once` ও `.caps` সাফ। `handleShiftTap()`: বাংলায় caps-lock বন্ধ, হাতে একবার চাপা Shift কাজ করে। `toggleLanguage()`: বাংলায় `.off`।

## ৪ ডিসেম্বর ২০২৬ — commit `655d988`

- `Shared/DictionaryLoader.swift` (commit `9f6c470`): থ্রেড-সেফ, ব্যাকগ্রাউন্ড লোড, `contains`, `nearestWord`।
- `Shared/AvroConverter.swift`: `Tumi` বাগ (অভিধান-অগ্রাধিকার), `auto`→অটো, `mobile`→মোবাইল, স্পেসে অটো-কারেক্ট (পরে বন্ধ করা হয়েছে — উপরের ৪ ডিসেম্বর ৬টার পরের এন্ট্রি দেখুন), `dictionarySuggestions`, `autoCorrectEnabled`, `AvroConverter.init()` লোড শুরু। `BanglaPhoneticEngine.swift` বদলানো হয়নি।
