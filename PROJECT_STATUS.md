# Sweetkey — PROJECT_STATUS (পরের সেশনে সবার আগে এই ছোট ফাইল পড়ুন)

শেষ আপডেট: ৭ ডিসেম্বর ২০২৬। পুরোনো ইতিহাস: `PROJECT_NOTES.md` (২২ নং এন্ট্রি পর্যন্ত, বড়, পুরোটা পড়া যায় না) ও `CHANGELOG.md` (৪ ডিসেম্বর পর্যন্ত) — দরকার হলে পড়ুন। **ফাইলের সাথে কোড না মিললে কোডই সত্য।**

## কাজের নিয়ম (ইউজারের নির্দেশ)

- উত্তর বাংলায় (প্রযুক্তি-শব্দ ইংরেজি); চ্যাটে পুরো ফাইল/লম্বা কোড নয়, শুধু diff।
- **Auto-approval (বর্তমান নিয়ম, ৬ ডিসেম্বর ২০২৬):** diff নিরাপদ ও লক্ষ্য পূরণ করছে নিশ্চিত হলে "হ্যাঁ"-র অপেক্ষা না করে সরাসরি `main`-এ commit; অনিশ্চিত বা বিধ্বংসী হলে আগে জিজ্ঞেস। শুধু নোটস বদলালে commit message-এ `[skip ci]`।
- ইউজার ফাইলের নাম দিলে শুধু সেগুলো পড়া; নাম না দিলে ন্যূনতম ফাইল; পুরো repo স্ক্যান নয়। Claude = Senior iOS Developer (ইউজার ডেভেলপার নন, সিদ্ধান্ত Claude-র)।
- **"Super Combo":** ব্যক্তিগত ব্যবহারের কিবোর্ড; ভারী লজিক নিজে না লিখে তৈরি ওপেন-সোর্স রিসোর্স/অবিধান/অ্যালগরিদম জোড়া; ভালো রিসোর্স জানলে Claude নিজে প্রস্তাব করবে।
- Sandbox-এ Swift compiler নেই; যাচাই = GitHub Actions build + ডিভাইস টেস্ট (লাল হলে ইউজার error log দেবেন)। `.github/workflows/*` লেখা যায় না। `get_file_contents` ~৩৬ KB-তে কাটে; `push_files` পুরো ফাইল লেখে — ফাইল ছোট রাখুন।

## ইউজারের পরিস্থিতি

- নিজস্ব Apple Developer অ্যাকাউন্ট নেই (শেয়ার্ড সার্টিফিকেট, নিজে সাইন)। **App Group কাজ করে না** — চেষ্টা করবেন না।
- সব সেটিংস `KeyboardSettings` দিয়ে `UserDefaults.standard`-এ; **Host App ও কিবোর্ড আলাদা স্টোরেজ** — সব টগল কিবোর্ডের ভেতরের ⚙️ `SettingsPanel`-এ।
- GIF/স্টিকার/নেটওয়ার্কে Full Access লাগে। কিবোর্ড এক্সটেনশনের মেমোরি সীমা ~৬০MB।

## স্থাপত্য

- `App/` Host App (SwiftUI)। `CustomKeyboardExt/` কিবোর্ড (UIKit; `BanglaPhoneticEngine.swift` ~২৭ KB, `SettingsPanel`, `ThemeChipPicker`, `BanglaDigits`, `KeyStyleControls`, `LearnedWordsManager`)। `Shared/` দুটোরই (`KeyboardTheme`, `ThemeManager`, `KeyboardSettings`, `AvroConverter` (+`LearnedBanglishStore`), `BanglishDictionary`, `DictionaryLoader`, `BigramPredictor`, `bangla_words.txt`, `banglish_dict.txt`, `bn_bigrams.txt`)। XcodeGen `project.yml` — `Shared/`-এ রাখা ফাইল (সহ `.txt`) দুই target-এ অটো bundle। iOS 16, Swift 5.9।
- কিবোর্ড VC চার ফাইলে: `KeyboardViewController` (স্টেট/lifecycle), `KeyboardLayoutExt` (কী-সারি), `KeyboardTypingExt` (টাইপিং/বাফার/`commitSuggestion`), `KeyboardPanelExt` (সাজেশন/প্যানেল/delegate)।

## বর্তমান আচরণ (সত্যের উৎস)

- **শব্দ রূপান্তর (`AvroConverter.convert`) ক্রম:** শেখা ম্যাপিং (`LearnedBanglishStore`, tyap→ট্যাপ) → `Tumi`-ধরনের অগ্রাধিকার → `BanglishDictionary.lookup` (হাতে-লেখা `table`, তারপর `banglish_dict.txt`) → `loanExtras` → Avro ইঞ্জিন + যুক্তাক্ষর নিয়ম। স্পেসে অটো-কারেক্ট বন্ধ (প্যানেলে টগল)।
- **সাজেশন বার:** প্রথম = কনভার্ট ফল; তারপর `dictionarySuggestions` (বড় অভিধানের প্রিফিক্স — frequency-ক্রমে, binary search — তারপর `table`, ইঞ্জিন, `TightFuzzy`) + শেখা শব্দ। সাজেশনে ট্যাপ: বাফারে Banglish আর সাজেশন র-থেকে আলাদা হলে `commitSuggestion` ম্যাপিং শেখে ও বসায়। বাফার খালি হলে পরের-শব্দ পূর্বাভাস (`bn_bigrams.txt`)।
- **`banglish_dict.txt`:** `ben2bn.csv` থেকে; ফরম্যাট `banglish,bangla[,freq]` (CSV) অথবা স্পেস/tab; `#` মন্তব্য; header লাইন থাকলে মুছুন। mmap-এ লাইন ধরে পড়া, key-ক্রমে sorted array, হুবহু ও প্রিফিক্স দুটোই binary search; ব্যাকগ্রাউন্ডে preload; সীমা ১–১.৫ লাখ এন্ট্রি (মেমোরি)।
- **বাংলা অঙ্ক (`BanglaDigits`):** বাংলা মোডে নাম্বার রো/১২৩ পেজে ০–৯ (লং-প্রেসে 1–0); নাম্বার রো বন্ধ থাকলে q–p লং-প্রেসও বাংলা অঙ্ক; ডায়াল-প্যাড সবসময় ইংরেজি। প্যানেলে টগল (ডিফল্ট চালু)।
- **থিম:** `KeyboardTheme.all` = ১০টি প্রিসেট (Dark, Light, Neon Glow, Neon Cyan, Midnight Blue, AMOLED, Pink, Material Blue, Forest, Sunset) + `custom()`; প্যানেলে `ThemeChipPicker` (আড়াআড়ি স্ক্রল চিপ, সব ১০টি)। `KeyStyle` (বর্ডার/গ্লো/গ্লাস) স্লাইডার `KeyStyleControls`-এ।
- **শিফট:** বাংলায় অটো-শিফট নয়, caps-lock বন্ধ; হাতে একবার চাপা Shift (ট ঠ ড ঢ ণ ষ)। গ্লাস ব্যাকগ্রাউন্ড (`blurView`)।
- **ভাষা মনে রাখা:** `isBanglaMode`-এর `didSet` কিবোর্ড-লোকাল `KeyboardSettings.defaults`-এ কী `sweetkey.lastLanguageIsBangla` লেখে; `viewDidLoad`-এ ফেরত আসে। ইমেইল/URL-এ জোর করা ইংরেজি সেভ হয় না (`persistLanguage = false`); সাধারণ ফিল্ডে ফিরলে সেভ করা ভাষা ফেরে।

## সম্পন্ন Step (সংক্ষিপ্ত)

সব থিম/সেটিংস/প্যানেল/ইমোজি/GIF/স্টিকার/ভয়েস; Avro + যুক্তাক্ষর; বড় শব্দতালিকা; গ্লাস; **Step 6** পরের-শব্দ পূর্বাভাস (verified); **Step 9** শেখা ম্যাপিং (`tyap`→ট্যাপ; `LearnedBanglishStore` UserDefaults কী `sweetkey.learnedBanglish`; ডিভাইসে verified)।

**রোডম্যাপ Step 1 — ভাষা persistence (৭ ডিসেম্বর ২০২৬, verified ডিভাইসে):** commit `aeb4123`; ফাইল `CustomKeyboardExt/KeyboardViewController.swift` শুধু। English রেখে কিবোর্ড বন্ধ-খুললে English থাকে; ইমেইল/URL ফিল্ডের পরও ভাষা ঠিক।

## রোডম্যাপ (৭ ধাপ; একবারে একটি)

1. ✅ ভাষা persistence
2. 🔄 **Bangla accuracy (চলমান)** — সাজেশনে একাধিক ভালো candidate; `tyap`→ট্যাপ ও `karekT`→কারেক্ট ধরনের কেস; ভুল বানান অটো-ঠিক
3. English স্মার্ট মোড (`UITextChecker` + English bigram)
4. AI অ্যাকশন (Gemini): Translate to English, Polish/Fix Grammar
5. ভয়েস টাইপিং (সম্ভবত host app + Gemini transcription; আগে বর্তমান কোড দেখে সিদ্ধান্ত)
6. Settings sync (App Group অসম্ভব → কিবোর্ডের ভেতরেই settings, বা Cloudflare Worker)
7. UI/toolbar redesign + emoji panel + GIF/AI বাটন সক্রিয়

## সর্বশেষ Step

- **Step 10 — বড় Banglish অভিধান:** সম্পন্ন (commit): 10.1 loader+preload (`a84c0d6`), 10.2 CSV (`0130089`), 10.3 প্রিফিক্স সাজেশন binary search (`b912136`)। ফাইল: `Shared/BanglishDictionary.swift`, `Shared/AvroConverter.swift`। **অযাচাই:** Actions build সবুজ কি না; ডিভাইসে `kibord`→কিবোর্ড, `kib`→সাজেশনে কিবোর্ড (ডেটাসেটের key কী তার ওপর নির্ভরি), মেমোরি ক্র্যাশ নেই কি না (স্থিতিশীল: ১০–২০MB ধরা), `ben2bn.csv`-এ header লাইন নেই কি না।
- **Step 11 — UI সম্পর্কিত বাকি সমস্যা:** বাংলা অঙ্ক (`BanglaDigits.swift` নতুন, `KeyboardLayoutExt`, প্যানেল টগল) + থিম বাছাইয়ে সব ১০ থিম (`ThemeChipPicker.swift` নতুন, `SettingsPanel`)। আগে প্যানেলে শুধু ৫টি থিম সেগমেন্টে ছিল (AMOLED, Pink, Blue, Forest, Sunset পাওয়া যেত না)। **অযাচাই:** build ও ডিভাইস (বাংলা মোডে নাম্বার রো/১২৩-এ ০–৯, লং-প্রেসে 1–0; থিম চিপে সব ১০টি থিম বদলায়, বর্তমানটি হাইলাইট থাকে)।

## বাকি (PENDING)

1. Step 10/11-এর build + ডিভাইস যাচাই (উপরের তালিকা)।
2. Custom থিমের রং বাছাইয়ের UI (`KeyboardSettings.custom*Hex` আছে; `SettingsPanel`-এ দেখা যায়নি — `KeyStyleControls` পড়া হয়নি)।
3. বড় অভিধান থেকে ফাজি/`TightFuzzy` (এখন শুধু ছোট `table`; প্রতি কিস্ট্রোকে সব ঘোরালে ধীর হবে) — রোডম্যাপ Step 2-এর অংশ।
4. `BanglaPhoneticEngine.swift` (~২৭ KB) ভাগ + `knownWord(for:)`।
5. ব্যাকলগ (ইউজার বাছবেন): সাজেশনে ইমোজি, Avro বিশেষ চিহ্ন লং-প্রেস, লাইভ কমপোজিং, Probhat/Jatiyo লেআউট, স্নিপেট/শর্টকাট, AI মোড, সেটিংস ব্যাকআপ, এক-হাত মোড।
