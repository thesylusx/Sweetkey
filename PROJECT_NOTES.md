# Sweetkey — PROJECT_NOTES (পরের চ্যাটের জন্য একমাত্র সত্যের উৎস)

শেষ আপডেট: ১ ডিসেম্বর ২০২৬ — পরের সেশন শুরুর আগে এই ফাইল পড়ে নিন। কোড লিখতে হলে আগে repo-র বর্তমান ফাইল পড়ুন, স্মৃতির ওপর ভরসা নয়।

## কাজের নিয়ম (ইউজারের নির্দেশ)

- উত্তর সবসময় **বাংলায়** (প্রযুক্তিগত শব্দ ইংরেজি)। চ্যাটে কোড ছাপাবেন না; সরাসরি GitHub-এ `main` ব্র্যাঞ্চে commit করুন, অনুমোদন চাইবেন না।
- ছোট ছোট batch-এ কাজ করুন, শেষে শুধু বাংলায় সারসংক্ষেপ দিন।
- Sandbox-এ Swift compiler নেই → কোড compile করে দেখা যায় না। আসল পরীক্ষা GitHub Actions build (লাল হলে ইউজার error log দেবেন)। বড় ফাইল push-এর পর raw URL থেকে নামিয়ে বন্ধনী মিল দেখুন।
- GitHub push মাঝে "authentication/permission" ত্রুটিতে আটকায় (সাময়িক)। আবার চেষ্টা করুন; বড় push ভাঙা ছোট ছোট করে দিন। প্রতিবার push-এর পর `main`-এ build চলে।

## স্থাপত্য

| ফোল্ডার | target | কাজ |
|---|---|---|
| `App/` | Host App (SwiftUI) | Settings UI, Sticker Maker, Voice Input |
| `CustomKeyboardExt/` | Keyboard Extension (UIKit) | কিবোর্ড, Avro ইঞ্জিন, প্যানেল |
| `Shared/` | দুটোরই | থিম, সেটিংস, AI, Avro কনভার্টার, অভিধান |

- XcodeGen (`project.yml`) দিয়ে project বানায়; নতুন ফাইল ফোল্ডারে রাখলেই অটো যোগ হয়।
- Build: `.github/workflows/build_ipa.yml` → **unsigned IPA** (CODE_SIGNING_ALLOWED=NO)। ইউজার নিজে LCsign/Ryuksign/ESign দিয়ে শেয়ার্ড সার্টিফিকেটে সাইন করেন।
- deployment target iOS 16.0, Swift 5.9, শুধু iPhone। Extension-এ `APPLICATION_EXTENSION_API_ONLY=YES` (কোডে `UIApplication.shared` ব্যবহার নিষিদ্ধ)।

## ইউজারের গুরুত্বপূর্ণ পরিস্থিতি (সবার আগে পড়ুন)

- **ইউজারের নিজস্ব Apple Developer অ্যাকাউন্ট নেই।** শেয়ার্ড (অন্যের) সার্টিফিকেট/প্রোফাইল ব্যবহার করেন। তাই **App Group কাজ করে না** (শেয়ার্ড প্রোফাইলে `group.com.sweet.customkeyboard` নেই)। **App Group ঠিক করার চেষ্টা করবেন না।**
- ফলে Host App ও Keyboard আলাদা স্টোরেজ দেখে — অ্যাপের সেটিংস কিবোর্ডে পৌঁছায় না। তাই **সেটিংস কিবোর্ডের ভেতরেই থাকতে হবে** (Task B)।
- `Shared/KeyboardSettings.swift` (প্রথমে তৈরি হয়েছিল App Group ভেবে): রানটাইমে গ্রুপ খোঁজে; না পেলে **`UserDefaults.standard`-এ ফল-ব্যাক** করে, ক্র্যাশ করে না। সব ম্যানেজার (`ClipboardManager`, `LearnedWordsManager`) এখন `KeyboardSettings.defaults` দিয়ে যায়। কিবোর্ডের ভেতরে সেটিংস লিখলে `KeyboardSettings.xxx = ...` দিলেই লোকাল standard-এ সেভ হবে — নতুন স্টোরেজ লাগবে না।
- গুরুত্বপূর্ণ সিদ্ধান্ত: কিবোর্ডের ও অ্যাপের মধ্যে ডেটা ডায়রেক্ট শেয়ার হবে না; যা দরকার সেটা কিবোর্ডের ভেতরে বা Pasteboard-এর মাধ্যমে যাবে (Full Access লাগবে)।

## সম্পন্ন (repo-তে push হয়ে গেছে)

1. `Shared/AvroConverter.swift` — `BanglaConjunctRules` + `AvroConverter`: Banglish অভিধান → Avro ইঞ্জিন → অবৈধ যুক্তাক্ষর ঠিক। `ajke` → `আজকে` (আগে `আজ্কে` ছিল) Python-এ পরীক্ষা করা। **`BanglaPhoneticEngine.swift` ফাইল অপরিবর্তিত** — ফিক্সটা শুধু `AvroConverter`-এর ভেতরে (ইঞ্জিনের আউটপুটের ওপর পোস্ট-প্রসেস)।
2. `Shared/BanglishDictionary.swift` — ২৫০টির মতো ইংরেজি শব্দ (default → ডিফল্ট, mobile → মোবাইল…)।
3. `App/VoiceInputManager.swift` — `bn-BD` লোক্যাল (না পেলে en-US ফল-ব্যাক + নোট), রিকগনিশনের আউটপুট `AvroConverter.convertText` দিয়ে বাংলায় রূপান্তর হয়ে `transcript`-এ আসে (Gemini-তে সেটাই যায়)।
4. `project.yml` — App target-এ `CustomKeyboardExt/BanglaPhoneticEngine.swift` যোগ (ভয়েসে ব্যবহারের জন্য), `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`, App Info-তে `UILaunchScreen: {}`, কিবোর্ডে `IsASCIICapable: true`।
5. `Shared/KeyboardSettings.swift` — সেটিংসের একমাত্র উৎস (key/default/snapshot/`settingsSignature`/`themeSignature`, কাস্টম থিম hex রং, পিন করা টেক্সট, API key, রিসেট)।
6. `Shared/KeyboardTheme.swift` — ৮টি প্রিসেট থিম (ids: `dark`, `light`, `neon`, `amoled`, `pink`, `blue`, `forest`, `sunset`) + `KeyboardTheme.custom()` (hex থেকে) + `UIColor(hex:)`/`luminance`/`shifted(by:)`।
7. `Shared/ThemeManager.swift` (`currentThemeID`/`hapticsEnabled`/`soundEnabled` — গেটার ও সেটার, সবই `KeyboardSettings` দিয়ে), `Shared/SharedVoiceStore.swift`, `Shared/AIService.swift` (Gemini `gemini-flash-latest`, key সেটিংস থেকে), `Shared/LearnedWordsStore.swift`।
8. কিবোর্ড UI অংশ: `KeyButton`, `KeyCalloutView` (কী প্রিভিউ), `KeyboardToolbar`, `SuggestionBar`, `ClipboardHistoryBar`, `HapticManager` (সাউন্ড এখন হ্যাপটিকের অধীনে নয়), `GIFPanel` (GIPHY; Tenor বন্ধ), `StickerPanel`।
9. `KeyboardViewController.swift`: QWERTY রো, শিফট/ক্যাপস, নাম্বার রো, কী লং-প্রেস হিন্ট, কুইক ব্যাকস্পেস, স্পেস ট্র্যাকপ্যাড, প্যানেল সুইচিং, অটো-ক্যাপিটালাইজ, ক্লিপবোর্ড বার (পিন সহ)।
10. অ্যাপ: একটি `ContentView` (Form-ভিত্তিক সেটিংস), `ThemePickerView`, `DictionaryManagerView`, `StickerMakerView`, `VoiceInputView`/`VoiceInputManager`। (এগুলোর সেটিংস কিবোর্ডে পৌঁছায় না — দেখুন উপরের App Group অংশ।)
11. বাগ ফিক্স (আগের সেশনে): `.amoled` থিম নেই, `SharedVoiceStore.swift`-এ AIService-এর কপি, `SuggestionBar`-এর `suggestionBackground`, ক্লিপবোর্ডে ছাঁটা টেক্সট insert, Sticker/GIF FlowLayout।
12. **Task A — DONE (commit `6927c03`):** `KeyboardViewController` এখন `AvroConverter` (`converter.convertWord`, `converter.dictionarySuggestions`) ব্যবহার করে; `ajke` → `আজকে`, `default` → `ডিফল্ট` প্রত্যাশিত। নতুন `CustomKeyboardExt/SettingsPanel.swift` (⚙️ চাপলে কিবোর্ডের ভেতরে প্যানেল): থিম Dark/Light/Neon + হ্যাপটিক টগল, সেভ `ThemeManager` → `KeyboardSettings` → (গ্রুপ না থাকলে) `UserDefaults.standard`।
13. **Task A-2 — Last Word Buffer DONE (commit `b372fe2`):** `KeyboardViewController`-এ `LastCommit(raw, converted, trailing, language)` ও `lastCommit`/`isRestoringWord` স্টেট। স্পেস বা সাজেশন ট্যাপে কমিটের পর raw সংরক্ষিত হয়। সাথে সাথে ব্যাকস্পেস চাপলে `tryRestoreLastWord()` কার্সারের আগের টেক্সট `converted + " "` দিয়ে শেষ হচ্ছে কি না যাচাই করে; হলে ~15ms ধাপে `deleteBackward()` চালিয়ে context লক্ষ্য-টেক্সটে (শব্দের আগের অংশ) না পৌঁছানো পর্যন্ত মোছে (বেশি মুছে ফেললে ঘাটতি অংশ ফেরত বসায়, আটকে গেলে নিরাপদে থামে), তারপর `currentBuffer = raw`, `learnedWords.forget(word:language:)`, সাজেশন বার রিফ্রেশ। রিস্টোরের সময় কী ইনপুট ও সাজেশন ট্যাপ আটকানো থাকে, এবং এ ক্ষেত্রে হোল্ড-টু-রিপিট শুরু হয় না। অক্ষর/চিহ্ন/রিটার্ন/ভাষা বদল/সাধারণ ডিলিট/ক্লিপবোর্ড ইনসার্টে `lastCommit` মুছে যায়। শুধু বাংলা মোডে কাজ করে।
14. **Task A-3 — Haptics টগল যাচাই (কোড পরিবর্তন লাগেনি):** `HapticManager.swift` পড়া হয়েছে — `keyTap`/`specialTap`/`selectionTap`/`success`/`error` সবকটি প্রতিবার `ThemeManager.shared.hapticsEnabled` (→ `KeyboardSettings.hapticsEnabled` → `defaults.bool`) পড়ে, অফ থাকলে কম্পন হয় না। `KeyboardSettings.defaults` App Group না পেলে `UserDefaults.standard` ব্যবহার করে, আর প্যানেলের সুইচ একই `ThemeManager` সেটার দিয়ে লেখে। **মনে রাখুন:** ক্লিক **সাউন্ড** আলাদা সেটিং (`soundEnabled`, ডিফল্ট ON) — হ্যাপটিক অফ করলেও সাউন্ড বাজে। প্যানেলে সাউন্ড টগল এখনো নেই (Task B)। অফ করার পরও কম্পন হলে সম্ভবত অন্য কারণ — ডিভাইসে পরীক্ষা করে জানাতে হবে।
- **অযাচাইকৃত:** Swift compiler নেই; Task A/A-2 কোড GitHub Actions build-এর আগে compile-যাচাই হয়নি। লাল হলে error log দিন।

## বাকি (PENDING) — ক্রমানুসারে করুন

### Task B-বাকি — কিবোর্ডের ভেতরের Settings প্যানেল সম্পূর্ণ করা
- সম্পন্ন: কাঠামো, থিম (Dark/Light/Neon), হ্যাপটিক টগল।
- বাকি: বাকি ৫টি থিম (amoled, pink, blue, forest, sunset), **সাউন্ড টগল**, নাম্বার রো, ইমোজি বাটন লুকানো, কী প্রিভিউ — সব `KeyboardSettings.defaults.set(...)` দিয়ে (কিছু প্রপার্টি গ্যাটার-অনলি, setter নেই; key নাম `KeyboardSettings.Key`-তে)। GIPHY/Gemini API key ইনপুটও এখানে আনা বিবেচ্য। সেটিংস বদলালে `reloadSettings()`/`settings = KeyboardSettings.snapshot()` ডাকুন। প্যানেলের ন্যূনতম উচ্চতা ৩১০pt; বেশি সেটিং হলে `UIScrollView` লাগবে।

### Task C — ভয়েস ফল-ব্যাক (Pasteboard) — ভবিষ্যতের কাজ
- App Group না থাকায় `SharedVoiceStore` কাজ করে না। `VoiceInputView`-তে টেক্সট তৈরি হওয়ার পর (ও Gemini ঠিক করার পর) `UIPasteboard.general.string = টেক্সট` দিন এবং "কপি হয়েছে — কিবোর্ডে ডান পাশের 📋 দিয়ে বসান" নোট দেখান। কিবোর্ডে `ClipboardManager.refreshFromPasteboard()` ইতিমধ্যে প্যাস্টবোর্ড থেকে পড়ে (📋 বাটন চাপলে), তাই সেখান থেকেই বসবে। কিবোর্ড থেকে অ্যাপ খোলার কোড (`openHostApp`) অনিশ্চিত — না খুললে টোস্টে বলুন অ্যাপ নিজে খুলতে।

### Task D — Premium Settings UI (Host App) — ভবিষ্যতের কাজ
- `App/ContentView.swift` পুনর্লিখন — হিরো হেডার, লাইভ টেস্ট `TextField` একেবারে উপরে, কার্ড-স্টাইল সেকশন (Gboard/Ridmik স্টাইল)। (মনে রাখুন: App Group না থাকলে অ্যাপের সেটিংস কিবোর্ডে যাবে না; তাই অ্যাপের UI শুধু প্রিভিউ/ডকুমেন্টেশন/AI-key স্টোরেজের জন্য অর্থবহ।)
- সাথে **Custom Color Picker:** `ColorPicker` (SwiftUI) + কিবোর্ডের ভেতরেও কাস্টম রং বাছাইয়ের পথ (প্রিসেট স্যালেট/hex ইনপুট)। `KeyboardTheme.custom()` ইতিমধ্যে তৈরি।

### Task E — App Icon — ভবিষ্যতের কাজ
- `App/Assets.xcassets/AppIcon.appiconset/` তে ইউজার `1024x1024.PNG` আপলোড করেছেন, **আসল মাপ ১২৫৪×১২৫৪** (RGB, alpha নেই) — ১০২৪ নয়। সমাধান: workflow-এ xcodegen-এর আগে `sips -z 1024 1024 "App/Assets.xcassets/AppIcon.appiconset/1024x1024.PNG"` স্টেপ যোগ করুন (এখনো যোগ হয়নি)। `Contents.json` (176 বাইট) পড়ে দেখুন `filename: "1024x1024.PNG"`, `idiom: universal`, `platform: ios`, `size: 1024x1024` আছে কিনা; না থাকলে ঠিক করুন। `project.yml`-এ `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` ইতিমধ্যে আছে।

### অন্যান্য ব্যাকলগ
- লাইভ সেটিংস polling (কিবোর্ডে `settingsSignature` পরিবর্তন দেখে রিলোড — শুধু তখন কাজে লাগবে যখন সেটিংস কিবোর্ডের ভেতরেই বদলায়), কিবোর্ডে পরবর্তী শব্দ পূর্বাভাস, লাইভ ইনসার্ট (কমপোজিং অংশ টেক্সট বক্সে দেখানো)।

## জানা সীমাবদ্ধতা

- `bn-BD` স্পিচ রিকগনিশন আপল সমর্থন না করলে (ইউজারের Banglish আউটপুট দেখা যাওয়ার কারণ) ইংরেজি রিকগনাইজার + ফোনেটিক রূপান্তর ব্যবহার হয়।
- কিবোর্ড থেকে হোস্ট অ্যাপ খোলা (responder chain হ্যাক) iOS ভার্সনের ওপর নির্ভরশীল/অপরীক্ষিত।
- বাংলা মোডে টাইপ করা শব্দ স্পেস/সাজেশনের আগ পর্যন্ত সাজেশন বারে থাকে (বাফার পদ্ধতি)।
- Quick Backspace বাংলায় মাঝে এক অক্ষর কম/বেশি মুছতে পারে (iOS কোন ক্লাস্টার একসাথে মোছে তার ওপর নির্ভর)। Last Word Buffer এটা context-যাচাই লুপ দিয়ে সামলায়, তবে ডিভাইসে পরীক্ষা বাকি।
- GIF/স্টিকার: কপি-পেস্ট পদ্ধতি (Full Access লাগে); GIF খোঁজার জন্য GIPHY key কিবোর্ডেরই কোথাও সেট করতে হবে (অ্যাপের সেটিংস পৌঁছায় না — Task B-বাকিতে key ইনপুট যোগ করা বিবেচনায় রাখুন)। Gemini key-ও একই সমস্যা।
