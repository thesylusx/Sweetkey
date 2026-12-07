# Sweetkey — PROJECT_STATUS (পরের সেশনে সবার আগে এই ছোট ফাইল পড়ুন)

শেষ আপডেট: ৭ ডিসেম্বর ২০২৬। পুরোনো ইতিহাস: `PROJECT_NOTES.md` (২২ নং এন্ট্রি পর্যন্ত, বড়, পুরোটা পড়া যায় না) ও `CHANGELOG.md` (৪ ডিসেম্বর পর্যন্ত) — দরকার হলে পড়ুন। **ফাইলের সাথে কোড না মিললে কোডই সত্য।**

## কাজের নিয়ম (ইউজারের নির্দেশ)

- উত্তর বাংলায় (প্রযুক্তি-শব্দ ইংরেজি); চ্যাটে পুরো ফাইল/লম্বা কোড নয়, শুধু diff।
- **Auto-approval (বর্তমান নিয়ম, ৬ ডিসেম্বর ২০২৬):** diff নিরাপদ ও লক্ষ্য পূরণ করছে নিশ্চিত হলে "হ্যাঁ"-র অপেক্ষা না করে সরাসরি `main`-এ commit; অনিশ্চিত বা বিধ্বংসী হলে আগে জিজ্ঞেস। শুধু নোটস বদলালে commit message-এ `[skip ci]`।
- ইউজার ফাইলের নাম দিলে শুধু সেগুলো পড়া; নাম না দিলে ন্যূনতম ফাইল; পুরো repo স্ক্যান নয়। Claude = Senior iOS Developer (ইউজার ডেভেলপার নন, সিদ্ধান্ত Claude-র)।
- **"Super Combo":** ব্যক্তিগত ব্যবহারের কিবোর্ড; ভারী লজিক নিজে না লিখে তৈরি ওপেন-সোর্স রিসোর্স/অবিধান/অ্যালগরিদম জোড়া; ভালো রিসোর্স জানলে Claude নিজে প্রস্তাব করবে।
- Sandbox-এ Swift compiler নেই; যাচাই = GitHub Actions build + ডিভাইস টেস্ট (লাল হলে ইউজার error log দেবেন)। `.github/workflows/*` লেখা যায় না। `get_file_contents` ~৩৬ KB-তে কাটে; বড় ফাইল বদলাতে `create_or_update_file` (সাধারণ string, বাংলা সরাসরি) পুরো ফাইল লেখে — `push_files`-এর `files` JSON-এ বাংলা `\u` escape লাগে, তাই বাংলা-ভারী ফাইলে এড়ান।

## ইউজারের পরিস্থিতি

- নিজস্ব Apple Developer অ্যাকাউন্ট নেই (শেয়ার্ড সার্টিফিকেট, নিজে সাইন)। **App Group কাজ করে না** — চেষ্টা করবেন না।
- সব সেটিংস `KeyboardSettings` দিয়ে `UserDefaults.standard`-এ; **Host App ও কিবোর্ড আলাদা স্টোরেজ** — সব টগল কিবোর্ডের ভেতরের ⚙️ `SettingsPanel`-এ।
- GIF/স্টিকার/নেটওয়ার্কে Full Access লাগে। কিবোর্ড এক্সটেনশনের মেমোরি সীমা ~৬০MB।
- ইউজার ল্যাপটপ (Windows 11) থেকে বড় ডেটাসেট ডাউনলোড করতে পারেন, কিন্তু Google Dakshina (>২GB) এখন নামাতে পারছেন না (৭ ডিসেম্বর)।

## স্থাপত্য

- `App/` Host App (SwiftUI)। `CustomKeyboardExt/` কিবোর্ড (UIKit; `BanglaPhoneticEngine.swift` ~২৭ KB, `SettingsPanel`, `ThemeChipPicker`, `BanglaDigits`, `KeyStyleControls`, `LearnedWordsManager`, `EnglishAssist`, `AIActions`)। `Shared/` দুটোরই (`KeyboardTheme`, `ThemeManager`, `KeyboardSettings`, `AvroConverter` (+`LearnedBanglishStore`), `BanglishDictionary`, `DictionaryLoader`, `BanglaFuzzyMatcher`, `BigramPredictor`, `AIService`, `bangla_words.txt` (~২MB), `banglish_dict.txt` (**মাত্র ~৬০KB**), `bn_bigrams.txt`)। XcodeGen `project.yml` — `Shared/`-এ রাখা ফাইল (সহ `.txt`) দুই target-এ অটো bundle। iOS 16, Swift 5.9।
- কিবোর্ড VC চার ফাইলে: `KeyboardViewController` (স্টেট/lifecycle), `KeyboardLayoutExt` (কী-সারি), `KeyboardTypingExt` (টাইপিং/বাফার/`commitSuggestion`), `KeyboardPanelExt` (সাজেশন/প্যানেল/delegate)। নতুন লজিক আলাদা extension ফাইলে (`EnglishAssist.swift`, `AIActions.swift`) — stored property মূল ফাইলে।

## বর্তমান আচরণ (সত্যের উৎস)

- **শব্দ রূপান্তর (`AvroConverter.convert`) ক্রম:** শেখা ম্যাপিং (`LearnedBanglishStore`, tyap→ট্যাপ) → `Tumi`-ধরনের অগ্রাধিকার → `BanglishDictionary.lookup` (হাতে-লেখা `table`, তারপর `banglish_dict.txt`) → `loanExtras` → Avro ইঞ্জিন + যুক্তাক্ষর নিয়ম। স্পেসে অটো-কারেক্ট বন্ধ (প্যানেলে টগল)।
- **সাজেশন বার (বাংলা):** প্রথম = কনভার্ট ফল; তারপর `dictionarySuggestions` (Banglish প্রিফিক্স, `TightFuzzy`, `DictionaryLoader.phoneticSuggestions` (সমধ্বনি-ক্লাসে কম খরচ; **ক্রম: frequency আগে, তারপর খরচ** — বিরল-কিন্তু-কাছের শব্দ পিছিয়ে পড়ে), `completions`) + শেখা শব্দ। সাজেশনে ট্যাপ: `commitSuggestion` ম্যাপিং শেখে ও বসায়। বাফার খালি হলে পরের-শব্দ পূর্বাভাস (`bn_bigrams.txt`)।
- **সাজেশন বার (English, Step 3):** টাইপ করা শব্দ + `EnglishAssist` (iOS `UITextChecker`, `en_US`: completions/guesses) + শেখা English শব্দ; শুধু `context == .standard`-এ। `textDidChange`-এও রিফ্রেশ হয় (প্রক্সি হালনাগাদ হওয়ার পর)।
- **English অটো-কারেক্ট:** `finishEnglishWord(autoCorrect:)` → `autoCorrectEnglishWord()`; চালু শুধু ⚙️ অটো-কারেক্ট টগল (`AvroConverter.autoCorrectEnabled`, বাংলার সাথে একই টগল, ডিফল্ট বন্ধ) + সাধারণ ফিল্ডে। ছোঁয় না: <৩ অক্ষর, `' - @ / _` চিহ্নের আগে, নাম/সব-বড়-হাতের, English শেখা শব্দ (গণনা ≥২)। ঠিক পরে ব্যাকস্পেস = আগের বানান ফেরে + শেখা (`undoEnglishAutoCorrect`)।
- **AI (Step 4):** AI বাটন → সাজেশন বারে দুই চিপ "🌐 English অনুবাদ" / "✨ Polish / গ্রামার ঠিক" (`AIActions.swift`); ট্যাপে Gemini (`AIService.process(text:mode:)`) → ফল সাজেশন হিসেবে; ট্যাপ করলে কার্সারে বসে, **কিছু মোছে না** (বাংলায় `deleteBackward` গ্রাফিম/স্ক্যালার নিয়ে অনিশ্চয়তা তাই replace করা হয়নি)। উৎস = কার্সারের আগের বর্তমান লাইন (শেষ ৬০০ অক্ষর) + বাফারের বাংলা রূপ। API key ও মডেল `KeyboardSettings.geminiAPIKey/geminiModel`।
- **`banglish_dict.txt`:** ফরম্যাট `banglish,bangla[,freq]` (CSV) অথবা স্পেস/tab; `#` মন্তব্য; header থাকলে মুছুন। loader প্রস্তুত (১–১.৫ লাখ সীমা), **কিন্তু ফাইল মাত্র ~৬০KB — বড় ডেটাসেট এখনো বসেনি**।
- **বাংলা অঙ্ক (`BanglaDigits`):** বাংলা মোডে নাম্বার রো/১২৩ পেজে ০–৯ (লং-প্রেসে 1–0); ডায়াল-প্যাড সবসময় ইংরেজি। প্যানেলে টগল (ডিফল্ট চালু)।
- **থিম:** `KeyboardTheme.all` = ১০টি প্রিসেট + `custom()`; `ThemeChipPicker`; `KeyStyle` স্লাইডার `KeyStyleControls`-এ।
- **শিফট:** বাংলায় অটো-শিফট নয়, caps-lock বন্ধ; হাতে একবার চাপা Shift (ট ঠ ড ঢ ণ ষ)। গ্লাস ব্যাকগ্রাউন্ড (`blurView`)।
- **ভাষা মনে রাখা:** `isBanglaMode`-এর `didSet` `KeyboardSettings.defaults`-এ কী `sweetkey.lastLanguageIsBangla` লেখে; `viewDidLoad`-এ ফেরে। ইমেইল/URL-এ জোর করা ইংরেজি সেভ হয় না।

## সম্পন্ন Step (সংক্ষিপ্ত)

সব থিম/সেটিংস/প্যানেল/ইমোজি/GIF/স্টিকার/ভয়েস; Avro + যুক্তাক্ষর; বড় শব্দতালিকা; গ্লাস; Step 6 পরের-শব্দ পূর্বাভাস (verified); Step 9 শেখা ম্যাপিং (verified)।

**রোডম্যাপ (৭ ডিসেম্বর ২০২৬ থেকে):**
- ✅ **Step 1 — ভাষা persistence** (`aeb4123`, ডিভাইসে verified)।
- ⏸ **Step 2 — Bangla accuracy: স্থগিত**, বড় Banglish ডেটাসেটের অপেক্ষায় (নিচে PENDING)।
- ✅ **Step 3 — English smart mode** (`fa22b43`, `76bd6a1`, `dcd08d7`): build সবুজ, অটো-কারেক্ট ও undo ডিভাইসে পাস। সাজেশন বার প্রথমে আসেনি → ফিক্স `6d375fba` (`textDidChange` রিফ্রেশ) **অযাচাই**। বাকি: English next-word (bigram ডেটা লাগবে)।
- 🔄 **Step 4 — AI অ্যাকশন** (`23c4865`, `96494ee`, `8470e17`): কোড commit, **build/ডিভাইস অযাচাই** (AI বাটনে দুই চিপ; Translate/Polish ফল; API key না থাকলে ত্রুটি বার্তা)।

## রোডম্যাপ বাকি

5. ভয়েস টাইপিং (সম্ভবত host app + Gemini transcription; আগে বর্তমান কোড দেখে সিদ্ধান্ত; বিদ্যমান: `sweetkey://voice` + `SharedVoiceStore`)
6. Settings sync (App Group অসম্ভব → কিবোর্ডের ভেতরেই settings, বা Cloudflare Worker)
7. UI/toolbar redesign + emoji panel + GIF/AI বাটন সক্রিয়

## সর্বশেষ Step (পুরোনো, অযাচাই)

- **Step 10 — বড় Banglish অভিধান:** loader/CSV/প্রিফিক্স সার্চ কোড আছে (`a84c0d6`, `0130089`, `b912136`), ডেটা নেই (ফাইল ~৬০KB)।
- **Step 11 — বাংলা অঙ্ক + ১০ থিম চিপ:** build ও ডিভাইস যাচাই বাকি থাকতে পারে (আগের নোট)।

## বাকি (PENDING)

1. **Step 2-এর ডেটা:** বড় Banglish→বাংলা তালিকা (প্রার্থী: Google Dakshina বাংলা lexicon, AI4Bharat Aksharantar বাংলা — ফাইলের নাম/ফরম্যাট যাচাই করে নিতে হবে) `Shared/banglish_dict.txt`-এ। ইউজার ছোট ফাইল পেলে প্রথম ২০–৩০ লাইন দেখালে কনভার্ট স্ক্রিপ্ট বানানো হবে। তারপর: `phoneticSuggestions` ক্রম (খরচ-স্তর আগে), `kT`-ধরনের ধ্বনি-নিয়ম, `tyap`/`karekT` ডিভাইসে যাচাই।
2. English next-word (ছোট bigram ফাইল), AI-ফল replace-মোড (বাংলা `deleteBackward` আচরণ যাচাই করে)।
3. Custom থিমের রং বাছাইয়ের UI (`KeyboardSettings.custom*Hex` আছে)।
4. `BanglaPhoneticEngine.swift` (~২৭ KB) ভাগ + `knownWord(for:)`।
5. ব্যাকলগ (ইউজার বাছবেন): সাজেশনে ইমোজি, Avro বিশেষ চিহ্ন লং-প্রেস, লাইভ কমপোজিং, Probhat/Jatiyo লেআউট, স্নিপেট/শর্টকাট, সেটিংস ব্যাকআপ, এক-হাত মোড।
