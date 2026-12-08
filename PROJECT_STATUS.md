# Sweetkey — PROJECT_STATUS (পরের সেশনে সবার আগে এই ছোট ফাইল পড়ুন)

শেষ আপডেট: ৮ ডিসেম্বর ২০২৬। পুরোনো ইতিহাস: `PROJECT_NOTES.md` (২২ নং এন্ট্রি পর্যন্ত, বড়, পুরোটা পড়া যায় না) ও `CHANGELOG.md` (৪ ডিসেম্বর পর্যন্ত) — দরকার হলে পড়ুন। **ফাইলের সাথে কোড না মিললে কোডই সত্য।**

## ⭐ নতুন দিক (ইউজারের নির্দেশ, ৮ ডিসেম্বর ২০২৬) — নতুন চ্যাটে আগে এটা পড়ুন

- ইউজার শব্দ ধরে ধরে ফিক্স চান না ("সারা জীবন লেগে যাবে")। লক্ষ্য: **Gboard / iPhone-এর ডিফল্ট কিবোর্ডের মতো** বাংলা টাইপ, বানান, সাজেশন, অটো-কারেক্ট — **যে শব্দই লিখুন**, একটা নির্দিষ্ট শব্দ নয়।
- **ভুল/এলোমেলো Banglish বানানেও সঠিক শব্দ আসতে হবে:** `karekt`, `karkt`, `kartekt` → কারেক্ট। বড়-ছোট হাতের (case-sensitive `T`) সঠিক বানান লিখতে হবে না।
- নীতি: নিজে যুক্তি না বানিয়ে **তৈরি ওপেন-সোর্স/অনলাইন রিসোর্স কপি-ডাউনলোড করে মার্জ**। দরকার হলে Avro ফোনেটিক ইঞ্জিন বাদ/অবনমিত করা যাবে (ইউজারের অনুমতি আছে)। সবকিছু সহজে, প্রায় কপি-পেস্ট ফাইলে।
- ৮ ডিসেম্বরের ডিভাইস টেস্ট: `tyap`→ট্যাপ, `karekT`→কারেক্ট, `kibord`→কিবোর্ড সঠিক (Dakshina ডেটা বসার পর)। **বাকি আসল সমস্যা = ভুল বানানে সহনশীলতা (fuzzy/noisy input) ও সামগ্রিক অটো-কারেক্ট মান।**
- **সিদ্ধান্ত (৮ ডিসেম্বর ২০২৬):** পদ্ধতি = SymSpell-ধাঁচের edit-distance, "ধ্বনি-কঙ্কাল" (স্বরবর্ণ বাদ + সমধ্বনি এক) কী-এর ওপর, `banglish_dict.txt` (Dakshina) ও frequency সহ। বাদ: OpenBangla `riti` (Avro-ভিত্তিক, Rust, ভুল বানান সমাধান করে না); AI4Bharat IndicXlit (~৪৫MB, এক্সটেনশন মেমোরি ~৬০MB সীমায় ঢোকে না, iOS runtime নেই) — ভবিষ্যতে অনলাইন/Gemini fallback হিসেবে ভাবা যায়।

## কাজের নিয়ম (ইউজারের নির্দেশ)

- উত্তর বাংলায় (প্রযুক্তি-শব্দ ইংরেজি); চ্যাটে পুরো ফাইল/লম্বা কোড নয়, শুধু diff।
- **Auto-approval (বর্তমান নিয়ম, ৬ ডিসেম্বর ২০২৬):** diff নিরাপদ ও লক্ষ্য পূরণ করছে নিশ্চিত হলে "হ্যাঁ"-র অপেক্ষা না করে সরাসরি `main`-এ commit; অনিশ্চিত বা বিধ্বংসী হলে আগে জিজ্ঞেস। শুধু নোটস বদলালে commit message-এ `[skip ci]`।
- **Batch Build & Device Testing (স্থায়ী নিয়ম, ৮ ডিসেম্বর ২০২৬):** প্রতিটি ছোট/নিরাপদ commit-এর পর ইউজার নতুন `.ipa` ডাউনলোড-সাইন-ইনস্টল করবেন না। ২–৩টি ছোট/নিরাপদ পরিবর্তন (ছোট ফিক্স, অভিধান/কনফিগ আপডেট, পরপর কম-ঝুঁকির ধাপ) জমিয়ে সর্বশেষ build-এ একসাথে টেস্ট। ডিভাইসে যাচাই হয়নি এমন প্রতিটি commit এই ফাইলে `[pending device test]` চিহ্নিত থাকবে। প্রতি ছোট commit-এর পর ডিভাইস-টেস্টের তাগাদা নয়; শুধু ২–৩টি নিরাপদ পরিবর্তন জমলে, বা বড়/ঝুঁকিপূর্ণ পরিবর্তনে, **সংক্ষিপ্ত টেস্ট চেকলিস্ট** দেওয়া। (GitHub Actions build সবুজ হওয়া দেখা আলাদা; সেটা ইউজার জানাবেন।)
- **CI মিনিট বাঁচানোর নিয়ম (স্থায়ী নিয়ম, ৮ ডিসেম্বর ২০২৬):** `build_ipa.yml` এখন শুধু `workflow_dispatch` (ম্যানুয়াল) — `push`-এ অটো-বিল্ড নেই, তাই commit করলেই ফ্রি macOS মিনিট খরচ হয় না। বিল্ড চালাতে ইউজার নিজে GitHub → Actions → "Build Unsigned IPA" → Run workflow চাপবেন; **ইউজার নিজে বলেছেন: Claude যখন "টেস্ট করুন" বলবে (২–৩টি পরিবর্তন জমলে বা বড় পরিবর্তনে), তখনই বিল্ড চালিয়ে ইনস্টল করবেন।** প্রতি রানে `CURRENT_PROJECT_VERSION` (`CFBundleVersion`) = `github.run_number` (অটো-ইনক্রিমেন্ট), `MARKETING_VERSION` `project.yml`-এর মতোই (`1.0.0`) থাকে — LCSign-এ প্রতি বিল্ড আলাদা চেনা যায়। Claude commit করার পর বিল্ড আপনা-আপনি চলবে ধরে নেবে না; ইউজার ট্রিগার না করলে নতুন IPA নেই।
- ইউজার ফাইলের নাম দিলে শুধু সেগুলো পড়া; নাম না দিলে ন্যূনতম ফাইল; পুরো repo স্ক্যান নয়। Claude = Senior iOS Developer (ইউজার ডেভেলপার নন, সিদ্ধান্ত Claude-র)।
- **"Super Combo":** ব্যক্তিগত ব্যবহারের কিবোর্ড; ভারী লজিক নিজে না লিখে তৈরি ওপেন-সোর্স রিসোর্স/অবিধান/অ্যালগরিদম জোড়া; ভালো রিসোর্স জানলে Claude নিজে প্রস্তাব করবে।
- Sandbox-এ Swift compiler নেই; যাচাই = GitHub Actions build + ডিভাইস টেস্ট (লাল হলে ইউজার error log দেবেন)। `.github/workflows/*` GitHub tool দিয়ে লেখা **যায়** (৮ ডিসেম্বরে যাচাই হয়েছে)। `get_file_contents` ~৩৬ KB-তে কাটে; বড় ফাইল বদলাতে `create_or_update_file` (সাধারণ string, বাংলা সরাসরি) পুরো ফাইল লেখে — `push_files`-এর `files` JSON-এ বাংলা `\u` escape লাগে, তাই বাংলা-ভারী ফাইলে এড়ান।

## ইউজারের পরিস্থিতি

- নিজস্ব Apple Developer অ্যাকাউন্ট নেই (শেয়ার্ড সার্টিফিকেট, নিজে সাইন)। **App Group কাজ করে না** — চেষ্টা করবেন না।
- সব সেটিংস `KeyboardSettings` দিয়ে `UserDefaults.standard`-এ; **Host App ও কিবোর্ড আলাদা স্টোরেজ** — সব টগল কিবোর্ডের ভেতরের ⚙️ `SettingsPanel`-এ।
- GIF/স্টিকার/নেটওয়ার্কে Full Access লাগে। কিবোর্ড এক্সটেনশনের মেমোরি সীমা ~৬০MB।
- ইউজার ল্যাপটপ (Windows 11) থেকে Python স্ক্রিপ্ট চালিয়ে ডেটা বানিয়ে repo-তে আপলোড করতে পারেন (Dakshina লেক্সিকন এভাবেই এসেছে); ২GB+ ডাউনলোডও শেষমেশ সম্ভব হয়েছে।

## স্থাপত্য

- `App/` Host App (SwiftUI)। `CustomKeyboardExt/` কিবোর্ড (UIKit; `BanglaPhoneticEngine.swift` ~২৭ KB, `SettingsPanel`, `ThemeChipPicker`, `BanglaDigits`, `KeyStyleControls`, `LearnedWordsManager`, `EnglishAssist`, `AIActions`)। `Shared/` দুটোরই (`KeyboardTheme`, `ThemeManager`, `KeyboardSettings`, `AvroConverter` (+`LearnedBanglishStore`), `BanglishDictionary`, `BanglishSkeletonIndex` (নতুন, Step 2.1), `DictionaryLoader`, `BanglaFuzzyMatcher`, `BigramPredictor`, `AIService`, `bangla_words.txt` (~২MB), `banglish_dict.txt` (**~৩.৮MB**, Google Dakshina বাংলা লেক্সিকন), `bn_bigrams.txt`)। XcodeGen `project.yml` — `Shared/`-এ রাখা ফাইল (সহ `.txt`) দুই target-এ অটো bundle। iOS 16, Swift 5.9।
- কিবোর্ড VC চার ফাইলে: `KeyboardViewController` (স্টেট/lifecycle), `KeyboardLayoutExt` (কী-সারি), `KeyboardTypingExt` (টাইপিং/বাফার/`commitSuggestion`), `KeyboardPanelExt` (সাজেশন/প্যানেল/delegate)। নতুন লজিক আলাদা extension ফাইলে (`EnglishAssist.swift`, `AIActions.swift`) — stored property মূল ফাইলে।

## বর্তমান আচরণ (সত্যের উৎস)

- **শব্দ রূপান্তর (`AvroConverter.convert`) ক্রম:** শেখা ম্যাপিং (`LearnedBanglishStore`, tyap→ট্যাপ) → `Tumi`-ধরনের অগ্রাধিকার → `BanglishDictionary.lookup` (হাতে-লেখা `table`, তারপর `banglish_dict.txt`) → `loanExtras` → Avro ইঞ্জিন + যুক্তাক্ষর নিয়ম। স্পেসে অটো-কারেক্ট বন্ধ (প্যানেলে টগল)। **২.৩ (`2047ef3`, `[pending device test]`):** অটো-কারেক্ট টগল চালু + standard context হলে Avro-র ফলের পর প্রথমে আগের `autoCorrected` (DictionaryLoader), না মিললে নতুন `skeletonCorrected` → `BanglishSkeletonIndex.ranked(limit 2)`; শর্ত: ≥৪ ইংরেজি অক্ষর, মাঝখানে ইচ্ছাকৃত বড় হাতের অক্ষর নেই, Avro-ফল ইঞ্জিন/শব্দতালিকা/learned-এর চেনা শব্দ নয়, সেরার স্কোর < ০.৪৫ এবং দ্বিতীয়ের চেয়ে ≥ ০.৩ এগিয়ে। ভয়েস (`convertText`) অপরিবর্তিত (autoCorrect false)।
- **সাজেশন বার (বাংলা):** প্রথম = কনভার্ট ফল (`convertWord`, standard-context ছাড়া); তারপর `dictionarySuggestions` (Banglish প্রিফিক্স, `TightFuzzy`, `DictionaryLoader.phoneticSuggestions` (সমধ্বনি-ক্লাসে কম খরচ; **ক্রম: frequency আগে, তারপর খরচ**), `completions`) + শেখা শব্দ। সাজেশনে ট্যাপ: `commitSuggestion` ম্যাপিং শেখে ও বসায়। বাফার খালি হলে পরের-শব্দ পূর্বাভাস (`bn_bigrams.txt`)। **২.২ (`1cddb73`, `[pending device test]`):** `KeyboardPanelExt.refreshSkeletonSuggestions` ব্যাকগ্রাউন্ডে `BanglishSkeletonIndex.ranked` ডাকে (বাফার ≥২ অক্ষর, কীবোর্ড প্যানেল খোলা); ফল ফিরলে সেরা (স্কোর < ০.৫) ২য় জায়গায় ওঠে, বাকি কঙ্কাল-ফল Banglish-প্রিফিক্স সাজেশনের পরে; প্রথমে বার আগের মতোই দেখায়, ফল এলে আবার সাজে। বাফার বদলে গেলে বাতিল। `preload()` `refreshSuggestions`-এর প্রথম ডাকে। **২.৪ (`dcac824`, `[pending device test]`):** ওই ফল-ফেরার ব্লকে (main thread), অটো-কারেক্ট চালু + `context == .standard` হলে `converter.convertWord(foldCase(raw), isStandardContext: true)`-এর ফল (= স্পেসে যা বসবে) **প্রথম স্লটে** যায়, আগের কনভার্ট ফল ২য় স্লটে নামে (`unique` দুটোই রাখে, সমান হলে একটাই); অটো-কারেক্ট বন্ধ/অন্য context-এ আচরণ আগের মতো। প্রথম স্লট ট্যাপ = `commitSuggestion` (ম্যাপিং শেখে)।
- **`BanglishSkeletonIndex` (Step 2.1, commit `7b904fe`, build সবুজ):** `ranked(for:limit:)` / `suggestions(for:limit:)` / `preload()`। `banglish_dict.txt` mmap করে প্রতি লাইনের (কঙ্কাল-hash, অফসেট, freq) ১৬ বাইট জোড়া + delete-index (hash→গ্রুপ); প্রার্থী = কঙ্কাল-দূরত্ব ≤ ১; র‍্যাংক = স্বরসহ ওজনযুক্ত দূরত্ব − ০.৩·log10(১+freq); বাংলা শব্দ আসে `BanglishDictionary.lookup` দিয়ে। কঙ্কাল ≥২ অক্ষর দরকার। মেমোরি আনুমানিক ৫–৬MB (ডিভাইসে মাপা বাকি)।
- **সাজেশন বার (English, Step 3):** টাইপ করা শব্দ + `EnglishAssist` (iOS `UITextChecker`, `en_US`: completions/guesses) + শেখা English শব্দ; শুধু `context == .standard`-এ। `textDidChange`-এও রিফ্রেশ হয়।
- **English অটো-কারেক্ট:** `finishEnglishWord(autoCorrect:)` → `autoCorrectEnglishWord()`; চালু শুধু ⚙️ অটো-কারেক্ট টগল (`AvroConverter.autoCorrectEnabled`, বাংলার সাথে একই টগল, ডিফল্ট বন্ধ) + সাধারণ ফিল্ডে। ছোঁয় না: <৩ অক্ষর, `' - @ / _` চিহ্নের আগে, নাম/সব-বড়-হাতের, English শেখা শব্দ (গণনা ≥২)। ঠিক পরে ব্যাকস্পেস = আগের বানান ফেরে + শেখা (`undoEnglishAutoCorrect`)।
- **AI (Step 4):** AI বাটন → সাজেশন বারে দুই চিপ "🌐 English অনুবাদ" / "✨ Polish / গ্রামার ঠিক" (`AIActions.swift`); ট্যাপে Gemini (`AIService.process(text:mode:)`) → ফল সাজেশন হিসেবে; ট্যাপ করলে কার্সারে বসে, **কিছু মোছে না**। উৎস = কার্সারের আগের বর্তমান লাইন (শেষ ৬০০ অক্ষর) + বাফারের বাংলা রূপ। API key ও মডেল `KeyboardSettings.geminiAPIKey/geminiModel`।
- **`banglish_dict.txt`:** ফরম্যাট `banglish,bangla[,freq]` (CSV); Dakshina bn.translit.sampled train/dev/test মিলিয়ে পরিষ্কার করা; loader-এর সীমা ১–১.৫ লাখ এন্ট্রি।
- **বাংলা অঙ্ক (`BanglaDigits`):** বাংলা মোডে নাম্বার রো/১২৩ পেজে ০–৯; ডায়াল-প্যাড সবসময় ইংরেজি। প্যানেলে টগল।
- **থিম:** `KeyboardTheme.all` = ১০টি প্রিসেট + `custom()`; `ThemeChipPicker`; `KeyStyle` স্লাইডার `KeyStyleControls`-এ।
- **শিফট:** বাংলায় অটো-শিফট নয়, caps-lock বন্ধ; হাতে একবার চাপা Shift (ট ঠ ড ঢ ণ ষ)। গ্লাস ব্যাকগ্রাউন্ড (`blurView`)।
- **ভাষা মনে রাখা:** `isBanglaMode`-এর `didSet` `KeyboardSettings.defaults`-এ কী `sweetkey.lastLanguageIsBangla` লেখে; `viewDidLoad`-এ ফেরে। ইমেইল/URL-এ জোর করা ইংরেজি সেভ হয় না।
- **⚙️ সেটিংস ডায়াগনস্টিক (`SettingsPanel.updateDiagnostics`, `2de9b87`, `[pending device test]`):** নিচের লেখায় এখন তিন লাইন — শব্দতালিকা অবস্থা, বাকি মেমোরি, **"ভার্সন X (build N)"** (`Bundle.main.infoDictionary`-এর `CFBundleShortVersionString`/`CFBundleVersion`)। ইনস্টল করা IPA কোন CI রানের, সেটা ফোনে দেখে মেলানো যায়।

## সম্পন্ন Step (সংক্ষিপ্ত)

সব থিম/সেটিংস/প্যানেল/ইমোজি/GIF/স্টিকার/ভয়েস; Avro + যুক্তাক্ষর; বড় শব্দতালিকা; গ্লাস; পরের-শব্দ পূর্বাভাস; শেখা ম্যাপিং; বড় Banglish অভিধান (Dakshina)।

**রোডম্যাপ (৭ ধাপ; ৭ ডিসেম্বর ২০২৬ থেকে):**
- ✅ **Step 1 — ভাষা persistence** (`aeb4123`)।
- 🔄 **Step 2 — Bangla accuracy (কঙ্কাল-ইনডেক্স পথ):**
  - ✅ **2.1** `Shared/BanglishSkeletonIndex.swift` (`7b904fe`), build সবুজ।
  - ✅ **2.2/2.3 build:** ইউজার জানিয়েছেন আগের বিল্ড সবুজ ছিল (৮ ডিসেম্বর)। ডিভাইস টেস্ট এখনও বাকি।
  - 🔄 **2.2** সাজেশন বারে সংযোগ (`1cddb73`, `CustomKeyboardExt/KeyboardPanelExt.swift`) — **[pending device test]**।
  - 🔄 **2.3** অটো-কারেক্টে কঙ্কাল-সংশোধন (`2047ef3`, `Shared/AvroConverter.swift`) — **[pending device test]**; **এটা ঝুঁকিপূর্ণ — ইউজারকে সংক্ষিপ্ত টেস্ট চেকলিস্ট দেওয়া হয়েছে (২.২ + ২.৩ একসাথে)**।
  - 🔄 **2.4** সাজেশন বারের প্রথম স্লটে স্পেস-কমিটের (সংশোধিত) শব্দ (`dcac824`, `CustomKeyboardExt/KeyboardPanelExt.swift`) — **[pending device test]**; কম-ঝুঁকির ছোট পরিবর্তন।
  - ⏭ **পরের (ডিভাইস টেস্টের ফল দেখে):** (ক) অটো-কারেক্ট ডিফল্ট চালু করা হবে কি না (ইউজারের সিদ্ধান্ত, ঝুঁকি দেখে প্রস্তাব); (খ) থ্রেশহোল্ড (০.৪৫ / ০.৩) টিউন; (গ) ভুল সংশোধনের পর ব্যাকস্পেসে মূল Avro-ফল ফেরানো (English-এর মতো undo)। **২.২ + ২.৩ + ২.৪ + ভার্সন লেবেল + CI পরিবর্তন জমেছে → ইউজার এখন একসাথে বিল্ড চালিয়ে টেস্ট করবেন।**
- ✅ **Step 3 — English smart mode** (বাকি: English next-word, bigram ডেটা লাগবে)।
- ✅ **Step 4 — AI অ্যাকশন** (ডিভাইসে পাস, ৮ ডিসেম্বর)।

## রোডম্যাপ বাকি

5. ভয়েস টাইপিং (সম্ভবত host app + Gemini transcription; আগে বর্তমান কোড দেখে সিদ্ধান্ত; বিদ্যমান: `sweetkey://voice` + `SharedVoiceStore`)
6. Settings sync (App Group অসম্ভব → কিবোর্ডের ভেতরেই settings, বা Cloudflare Worker)
7. UI/toolbar redesign + emoji panel + GIF/AI বাটন সক্রিয়

## বাকি (PENDING)

00. **[pending device test] CI ম্যানুয়াল-ট্রিগার + অটো বিল্ড নম্বর (৮ ডিসেম্বর ২০২৬, commits `3af1cbc`, `b8f20b3`):** `.github/workflows/build_ipa.yml` থেকে `on: push` সরানো হয়েছে, শুধু `workflow_dispatch` আছে। `xcodebuild archive`-এ `CURRENT_PROJECT_VERSION="$BUILD_NUMBER"` (`BUILD_NUMBER = github.run_number`) পাঠানো হয়। `b8f20b3`-এ যোগ: (১) নতুন ধাপ **"Verify Version Numbers"** (Package IPA-র পর) — IPA-র ভেতর অ্যাপ ও `PlugIns/CustomKeyboardExt.appex`-এর `CFBundleShortVersionString`/`CFBundleVersion` PlistBuddy দিয়ে পড়ে, অমিল হলে বা build ≠ run_number হলে রান ব্যর্থ করে, আর Run Summary-তে Version/Build/Commit দেখায়; (২) Release-এর নাম `Latest Sweetkey IPA (build N)` ও body-তে `Build #N · commit <sha>`; tag (`latest-ipa`) ও ফাইলের নাম (`Sweetkey.ipa`) অপরিবর্তিত, তাই LCSign URL একই থাকে। `project.yml`/Info.plist বদলানো হয়নি; বাকি সব ধাপ আগের মতো। যাচাই বাকি: (ক) Run workflow বাটন আসে ও push-এ বিল্ড চলে না, (খ) রান সবুজ — **লাল হলে প্রথম সন্দেহ "Verify Version Numbers" (appex পাথ/নাম); error log দিন**, (গ) Run Summary ও Release-এ build নম্বর দেখা যায়, LCSign-এ build নম্বর পরের রানে বাড়ে, (ঘ) কিবোর্ড এক্সটেনশন ইনস্টল/সাইনে সমস্যা নেই, (ঙ) ⚙️ প্যানেলের নিচে "ভার্সন 1.0.0 (build N)" দেখা যায় ও N = ওই রানের নম্বর।
0. **[pending device test] IPA → Public রিলিজ রিপো (৮ ডিসেম্বর ২০২৬, commit `0ac6078`):** `.github/workflows/build_ipa.yml`-এর শেষ ধাপ বদলে বিল্ড হওয়া `Sweetkey.ipa` এখন `thesylusx/Sweetkey-ipa`-এর `latest-ipa` Release-এ আপলোড হয় (`softprops/action-gh-release@v2`, `token: secrets.RELEASE_REPO_TOKEN`, `overwrite_files: true`); মূল রিপো Private থাকে। বিদ্যমান build step অপরিবর্তিত। যাচাই বাকি: (ক) `Sweetkey-ipa` Public রিপোতে অন্তত একটি commit আছে কি, (খ) `RELEASE_REPO_TOKEN` secret মূল রিপোতে সেট ও Sweetkey-ipa-তে Contents: write অনুমতি আছে কি, (গ) Actions সবুজ হয়ে Release-এ `.ipa` আসে কি, (ঘ) LCSign-এ Release asset URL থেকে 404 ছাড়া নামে কি।
1. Step 2 নতুন দিক (উপরে; ২.২, ২.৩, ২.৪ ডিভাইস টেস্টের অপেক্ষায়)।
2. English next-word (ছোট bigram ফাইল), AI-ফল replace-মোড (বাংলা `deleteBackward` আচরণ যাচাই করে)।
3. Custom থিমের রং বাছাইয়ের UI (`KeyboardSettings.custom*Hex` আছে)।
4. `BanglaPhoneticEngine.swift` (~২৭ KB) ভাগ + `knownWord(for:)`।
5. ব্যাকলগ (ইউজার বাছবেন): সাজেশনে ইমোজি, Avro বিশেষ চিহ্ন লং-প্রেস, লাইভ কমপোজিং, Probhat/Jatiyo লেআউট, স্নিপেট/শর্টকাট, সেটিংস ব্যাকআপ, এক-হাত মোড।
