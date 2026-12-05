# Sweetkey — PROJECT_NOTES (একমাত্র সত্যের উৎস)

শেষ আপডেট: ৫ ডিসেম্বর ২০২৬। কোড বদলানোর আগে repo-র বর্তমান ফাইল পড়ুন, স্মৃতির ওপর ভরসা নয়।
পুরোনো ইতিহাস: `docs/NOTES_ARCHIVE.md`

## ১. প্রজেক্ট ও কাজের নিয়ম

- ইউজার ডেভেলপার নন। Claude Senior iOS Developer হিসেবে architecture ও Swift implementation নিজে ঠিক করে (সবচেয়ে নিরাপদ, পরিষ্কার, idiomatic)।
- উত্তর বাংলায় (প্রযুক্তিগত শব্দ ইংরেজি), সংক্ষিপ্ত।
- **ফাইল পড়া:** ইউজার নাম দিলে শুধু সেগুলো। নাম না দিলে পুরো repo scan নয়, শুধু দরকারি ন্যূনতম ফাইল। বদলানো না হলে কোনো ফাইল দ্বিতীয়বার পড়া নয়।
- **চ্যাটে পুরো ফাইল বা লম্বা কোড নয়, শুধু diff।** ইউজারের স্পষ্ট "হ্যাঁ" ছাড়া commit নয়। (আগের "সরাসরি main-এ commit" নিয়ম বাতিল।)
- **`PROJECT_STATUS.md`** শুধু একটি Step পুরোপুরি শেষ ও verified হলে update হয়: current step, শেষ হওয়া কাজ, বদলানো ফাইল, পরের micro-step। নতুন চ্যাটে আগে শুধু ওই ফাইল পড়ে সেখান থেকে চালিয়ে যেতে হয়।
- কাজ ছোট atomic sub-step-এ; edit-এর আগে logic যাচাই।
- Sandbox-এ Swift compiler নেই। আসল পরীক্ষা GitHub Actions build (লাল হলে ইউজার error log দেবেন)।
- **টুলের সীমা:** `get_file_contents` বড় ফাইল ~৩৬ KB-তে কাটে; `push_files` পুরো ফাইল বদলায় (আংশিক এডিট নেই), তাই ফাইল ১৫ KB-এর নিচে রাখুন। `.github/workflows/*` লেখা যায় না (ইউজারকে নিজে করতে হয়)। শুধু নোটস বদলালে commit message-এ `[skip ci]`।

## ২. বর্তমান Architecture

| ফোল্ডার | কাজ |
|---|---|
| `App/` | Host App (SwiftUI): Settings UI, Voice Input, Sticker Maker |
| `CustomKeyboardExt/` | Keyboard Extension (UIKit): কিবোর্ড, `BanglaPhoneticEngine.swift`, প্যানেল |
| `Shared/` | থিম, `KeyboardSettings`, AI, `AvroConverter`, `DictionaryLoader`, `BigramPredictor`, `BanglaFuzzyMatcher`, `BanglishDictionary` |

XcodeGen (`project.yml`) দিয়ে project তৈরি; unsigned IPA, ইউজার নিজে sign করেন। iOS 16.0+, Swift 5.9।

**KeyboardViewController চার ফাইলে ভাগ** (সদস্য `private` নয়; stored property শুধু মূল ফাইলে; প্রতি ফাইল <১৫KB):
- `KeyboardViewController.swift`: services (`converter`, `learnedWords`, `aiService`, `clipboard`), state (`context`, `isBanglaMode`, `currentBuffer`), lifecycle, `setupUI`, `reloadSettings`, `syncContext`
- `KeyboardLayoutExt.swift`: কী-র সারি, callout, শিফট UI
- `KeyboardTypingExt.swift`: টাইপিং, ডিলিট, ট্র্যাকপ্যাড, `commitBuffer()`, অটো-শিফট, `lastBanglaWordBeforeSpace()`
- `KeyboardPanelExt.swift`: সাজেশন (`refreshSuggestions`, `showNextWordPredictions`), প্যানেল, টোস্ট, সব delegate

**টাইপিং প্রবাহ (বাংলা মোড):**
1. অক্ষর → `currentBuffer` জমা হয়
2. স্পেস বা সাজেশন কমিট → `commitBuffer()`
3. `BanglaPhoneticEngine.foldCase(raw)` → `folded`
4. `converter.convertWord(folded, isStandardContext: context == .standard)`
5. ভেতরে: অভিধান-অগ্রাধিকার → Avro ইঞ্জিন → `BanglaConjunctRules` → অটো-কারেক্ট (`DictionaryLoader.getBestAutoCorrection`)
6. ফল insert → `learnedWords.record(word:language:)`
7. বাফার খালি হলে (স্পেসের পর) `refreshSuggestions()` → `showNextWordPredictions()` (Step 6)

**অভিধান ও শেখা শব্দ:**
- `DictionaryLoader` (`Shared/`): flat `UInt16` buffer, লাইন-বাই-লাইন লোড, `bn_freq.txt` থেকে frequency। ব্যাকগ্রাউন্ডে লোড হয়, ফাইল না থাকলে ক্র্যাশ নয়।
- `LearnedWordsManager`: `KeyboardViewController`-এর `learnedWords` instance (`.shared` নেই)। শব্দ lowercase key, প্রতি ভাষায় সর্বোচ্চ ৫০০, সেভ `KeyboardSettings.defaults` (= `UserDefaults.standard`)। `didResetNotification` শুনে নিজেকে reload করে। নতুন `contains(_:)` শুধু বাংলা তালিকায় দেখে। `forget(...)` আছে, কিবোর্ড এখন ডাকে না।
- `AvroConverter` static hooks: `autoCorrectEnabled` (`reloadSettings()`-এ সেট), `isLearnedWord` (`viewDidLoad`-এ সেট, `[weak self]`)।

## ৩. Step ইতিহাস (অভিধান ও মেমোরি)

**Step 1 — Flat `UInt16` buffer (`DictionaryLoader`):** শব্দতালিকা ছোট-সংখ্যার array-তে সরিয়ে memory margin ২–১০MB থেকে ২৪–৩২MB-এ উঠেছে (wordCount ৭৮,৬৭২, ডিভাইসে যাচাই)।

**Step 2 — Line-by-line লোডিং + frequency:** পুরো ফাইল একবারে স্ট্রিং না করে লাইন ধরে লোড; `bn_freq.txt` থেকে frequency। ফল (ডিভাইসে যাচাই): প্রাথমিক ৪১MB, ব্যবহার ১৮–২৪MB, কোনো lag নেই।

**Step 3 — ১৫,০০০ নতুন শব্দ:** `bn_freq.txt`-এর সবচেয়ে বেশি ব্যবহৃত অথচ অভিধানে না-থাকা শব্দ যোগ। ৭৮,৬৭২ + ১৫,০০০ = **৯৩,৬৭২** শব্দ; memory ≈৩০MB (ডিভাইস স্ক্রিনশট)।

**Step 4 — নিরাপদ অটো-কারেক্ট:** `DictionaryLoader`-এ নতুন function `getBestAutoCorrection`। কঠোর নিয়ম: (ক) max cost ≤ 0.4, এবং (খ) সেরা candidate-এর frequency দ্বিতীয় candidate-এর অন্তত ১০ গুণ হতে হবে। দুটোর একটি না মিললে শব্দ বদলায় না। `nearestWord` অটো-কারেক্টে ব্যবহার **হয় না**।

**Step 5 — Hooks wiring (commit `0e3d083`, `main`) — build সফল, ডিভাইসে যাচাইকৃত ও কাজ করছে:**
- `KeyboardTypingExt.swift`: `convertWord(folded)` → `convertWord(folded, isStandardContext: context == .standard)`। অর্থাৎ email/URL/নাম্বার ফিল্ডে অটো-কারেক্ট চলবে না।
- `KeyboardViewController.swift` (`viewDidLoad`): `AvroConverter.isLearnedWord = { [weak self] word in self?.learnedWords.contains(word) ?? false }`। অর্থাৎ ইউজারের শেখা শব্দ আর "ভুল" ধরে বদলানো হবে না।
- `LearnedWordsManager.swift`: নতুন `contains(_:)`।

**Step 6 — Next-word prediction (commit `707ae14` + `0348000`, `main`) — build সফল, ডিভাইসে যাচাইকৃত ও কাজ করছে:**
- `Shared/BigramPredictor.swift` (নতুন): `bn_bigrams.txt` (`শব্দ১ শব্দ২ গণনা`, গণনার বড় থেকে ছোট, ৮০,০০০ লাইন) ৬৪KB টুকরোয় stream; লাইনের শুরু বাইটে prefix মিলিয়ে শীর্ষ ৮ রাখে; ৩২-এন্ট্রির cache (`NSLock`)। ফাইল না থাকলে `[]`।
- `AvroConverter.getNextWordPredictions(for:limit:)`: `BigramPredictor`-এর পাতলা wrapper।
- `KeyboardTypingExt.lastBanglaWordBeforeSpace()`: `documentContextBeforeInput` থেকে শেষ বাংলা শব্দ (তার পরে ঠিক একটি স্পেস থাকলে)। stored property নেই; `commitBuffer()` ও অটো-কারেক্ট অপরিবর্তিত।
- `KeyboardPanelExt.showNextWordPredictions()`: `refreshSuggestions()`-এ বাফার খালি হলে ডাকে; ব্যাকগ্রাউন্ডে প্রেডিকশন আনে, ফিরে অবস্থা (বাফার, শব্দ, AI আউটপুট) না বদলালে দেখায়। শুধু বাংলা মোড, `context == .standard`, কীবোর্ড প্যানেল খোলা থাকলে।
- `download_lang_data.sh` ও `project.yml` বদল লাগেনি: `Shared/`-এর `.txt` স্বয়ংক্রিয়ভাবে bundle-এ যায়।

## ৪. বর্তমান সত্যিকারের অবস্থা (ডিভাইস অনুযায়ী)

- অটো-কারেক্ট **ON**।
- অভিধান: **৯৩,৬৭২ শব্দ**, memory ≈৩০MB।
- পরবর্তী-শব্দ প্রেডিকশন **চালু ও কাজ করছে** (স্পেসের পর সাজেশন বারে ৩টি)। ডেটা সংবাদ-ধাঁচের, তাই প্রেডিকশনও সংবাদের ভাষার দিকে ঝুঁকে।
- "Reset Learned Words" বাটন **আছে**।
- `bn_freq.txt`, `bn_bigrams.txt` ও `bangla_words.txt` repo-তে commit করা নেই; build-এর আগে `Scripts/download_lang_data.sh` এগুলো `Shared/` ফোল্ডারে নামায়।
- **App Group কাজ করে না** (ইউজারের নিজস্ব Apple Developer অ্যাকাউন্ট নেই, শেয়ার্ড সার্টিফিকেটের profile-এ আমাদের group নেই)। সব সেটিংস `UserDefaults.standard`-এ, কিবোর্ডের ভেতরের ⚙️ `SettingsPanel` থেকেই বদলাতে হয়; Host App থেকে কিবোর্ডে ডেটা যায় না।
- Step 5 (hooks wiring) ও Step 6 (next-word prediction) ডিভাইসে চালিয়ে যাচাই হয়েছে, ঠিকভাবে কাজ করছে।

## ৫. ধরে রাখার ডিজাইন সিদ্ধান্ত

- **App Group ঠিক করার চেষ্টা নয়।** Pasteboard/Clipboard fallback-ই পথ।
- **Case-fold:** শব্দের প্রথম অক্ষর বড় হাতের হলে ছোট ধরা হয়, তবে প্রথম অক্ষর `T/D/N/R` হলে নয়। পুরো-বড়-হাতের শব্দ পুরোটা ছোট। মাঝের বড় হাতের অক্ষর (`paTa`) Avro নিয়মে থাকে (ট ঠ ড ঢ ণ ষ লেখার জন্য)। `Tumi`/`tumi`/`TUMI` সব `তুমি` (অভিধান-অগ্রাধিকার)।
- **গিবরিশ গার্ড:** অভিধান-বহির্ভূত শব্দ ২৪ অক্ষরের বেশি, ব্যঞ্জনের সারি ৩-এর বেশি, বা একই ব্যঞ্জন ৩+ বার হলে raw ইংরেজি ফেরত।
- **বাংলা মোডে অটো-শিফট বন্ধ**; হাতে একবার চাপা Shift চলে (ট/ঠ/ড/ঢ/ণ/ষ-র জন্য), caps-lock বন্ধ।
- **গ্লাস UI:** `view` স্বচ্ছ, পেছনে `blurView`, থিমের রং ৪৫% tint।
- **থিম:** ৮টি preset (`dark`, `light`, `neon`, `amoled`, `pink`, `blue`, `forest`, `sunset`) আছে; `SettingsPanel` এখন শুধু Dark/Light/Neon দেখায়।
- `BanglaPhoneticEngine.swift` (~২৭ KB) এখনো বড়; ইঞ্জিনের অভিধানের একটি অনুলিপি `AvroConverter.priorityWords`-এ আছে (ইঞ্জিনে শব্দ যোগ করলে এখানেও করুন)।
- **প্রেডিকশনে শেষ শব্দ stored property-তে নয়**, প্রতিবার `documentContextBeforeInput` থেকে বের হয় (সাজেশন ট্যাপ, ডিলিট ইত্যাদি সব পথে ঠিক থাকে)।

## ৬. বাকি (PENDING) — একটি একটি করে

1. **বাকি ৫টি থিম** `SettingsPanel`-এ যোগ: AMOLED, Pink, Blue, Forest, Sunset — **#১ অগ্রাধিকার**।
2. `BanglishDictionary` সম্প্রসারণ (≥৫০০ কমন ইংরেজি শব্দ)।
3. `SettingsPanel`-এর বাকি: সাউন্ড টগল, Gemini key ফিল্ড, নাম্বার রো টগল, ইমোজি বাটন লুকানো, কী প্রিভিউ।
4. `BanglaPhoneticEngine` ভাগ + `knownWord(for:)` যোগ (অনুলিপি তুলে দিতে)।
5. Custom Color Picker (অগ্রাধিকার কম)।
6. `KeyboardSettings`-এর নিষ্ক্রিয় stub (`suiteName`, `appGroupAvailable`…)-এর বাকি কল `grep` করে সরানো।

## ৭. জানা সীমাবদ্ধতা

- **App Group কাজ করে না এবং শেয়ার্ড সার্টিফিকেটে ঠিক করা সম্ভব নয়** (নিশ্চিত)। তাই Host App থেকে কিবোর্ডে ডেটা যায় না; সব সেটিংস কিবোর্ডের ভেতরের ⚙️ প্যানেলে।
- অটো-কারেক্ট বৈধ কিন্তু অচেনা শব্দ (যেমন নাম) বদলে ফেলতে পারে।
- বাংলা মোডে টাইপ করা শব্দ স্পেস বা সাজেশনের আগ পর্যন্ত বাফারে থাকে, টেক্সট বক্সে নয়।
- Quick Backspace বাংলায় মাঝে এক অক্ষর কম/বেশি মুছতে পারে।
- GIF/স্টিকার কপি-পেস্ট পদ্ধতি (Full Access লাগে)।
- `bn-BD` স্পিচ সমর্থিত না হলে ইংরেজি রিকগনাইজার + ফোনেটিক রূপান্তর।
- পরবর্তী-শব্দ প্রেডিকশন সংবাদ-ধাঁচের ডেটা থেকে; প্রথম ৮০,০০০ বাইগ্রাম, তাই বিরল শব্দের পরে প্রেডিকশন নাও আসতে পারে।
