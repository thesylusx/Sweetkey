# Sweetkey — PROJECT_NOTES (পরের চ্যাটের জন্য একমাত্র সত্যের উৎস)

শেষ আপডেট: ২৯ নভেম্বর ২০২৬ — পরের সেশন শুরুর আগে এই ফাইল পড়ে নিন। কোড লিখতে হলে আগে repo-র বর্তমান ফাইল পড়ুন, স্মৃতির ওপর ভরসা নয়।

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
6. `Shared/KeyboardTheme.swift` — ৮টি প্রিসেট থিম + `KeyboardTheme.custom()` (hex থেকে) + `UIColor(hex:)`/`luminance`/`shifted(by:)`।
7. `Shared/ThemeManager.swift`, `Shared/SharedVoiceStore.swift`, `Shared/AIService.swift` (Gemini `gemini-flash-latest`, key সেটিংস থেকে), `Shared/LearnedWordsStore.swift`।
8. কিবোর্ড UI অংশ: `KeyButton`, `KeyCalloutView` (কী প্রিভিউ), `KeyboardToolbar`, `SuggestionBar`, `ClipboardHistoryBar`, `HapticManager` (সাউন্ড এখন হ্যাপটিকের অধীনে নয়), `GIFPanel` (GIPHY; Tenor বন্ধ), `StickerPanel`।
9. `KeyboardViewController.swift` (সম্পূর্ণ পুনর্লিখিত, commit `bdef856`): QWERTY রো, শিফট/ক্যাপস, নাম্বার রো, কী লং-প্রেস হিন্ট, কুইক ব্যাকস্পেস, স্পেস ট্র্যাকপ্যাড, প্যানেল সুইচিং, অটো-ক্যাপিটালাইজ, ক্লিপবোর্ড বার (পিন সহ)। **এখনো পুরোনো `BanglaPhoneticEngine` সরাসরি ডাকে** (Task A দেখুন)।
10. অ্যাপ: একটি `ContentView` (Form-ভিত্তিক সেটিংস), `ThemePickerView`, `DictionaryManagerView`, `StickerMakerView`, `VoiceInputView`/`VoiceInputManager`। (এগুলোর সেটিংস কিবোর্ডে পৌঁছায় না — দেখুন উপরের App Group অংশ।)
11. বাগ ফিক্স (আগের সেশনে): `.amoled` থিম নেই, `SharedVoiceStore.swift`-এ AIService-এর কপি, `SuggestionBar`-এর `suggestionBackground`, ক্লিপবোর্ডে ছাঁটা টেক্সট insert, Sticker/GIF FlowLayout।

## বাকি (PENDING) — ক্রমানুসারে করুন

### Task A — কিবোর্ডে `AvroConverter` সংযোগ (সবচেয়ে গুরুত্বপূর্ণ)
- `CustomKeyboardExt/KeyboardViewController.swift`-এ `private let engine = BanglaPhoneticEngine()` বাদ দিয়ে `AvroConverter` ব্যবহার করুন: `commitBuffer()` ও `refreshSuggestions()`-এ `converter.convertWord(raw)` এবং `converter.dictionarySuggestions(for:limit:)`। তবেই কিবোর্ডে `ajke → আজকে` ও Banglish অভিধান কাজ করবে।
- সাথে **Last Word Buffer** (সম্পন্ন হয়নি; ডিজাইন ঠিক আছে): স্পেসে কমিটের সময় `LastCommit(raw, converted, trailing=" ", prefixBefore=কমিটের আগের documentContextBeforeInput)` স্টোর করুন (সাজেশন থেকে বাছাইয়েও)। কমিটের ঠিক পরে ব্যাকস্পেস চাপলে: context `converted+trailing` দিয়ে শেষ হচ্ছে পরীক্ষা করুন; হলে `deleteBackward()` ধাপে ধাপে (প্রতি ধাপের পর ~15ms async অপেক্ষা, context আপডেট না হলে অপেক্ষা, অতিরিক্ত মোছা এড়াতে) যতক্ষণ না context == `prefixBefore`; তারপর `currentBuffer = raw` বসিয়ে সাজেশন বার রিফ্রেশ, `LearnedWordsManager.forget(converted)` (ইতিমধ্যে যোগ আছে)। রিস্টোরের সময় কী ইনপুট আটকে রাখুন (flag) এবং রিস্টোর শুরু হলে হোল্ড-টু-রিপিট শুরু করবেন না।

### Task B — কিবোর্ডের ভেতরে Settings প্যানেল
- `KeyboardToolbar.swift`-এ নতুন সেটিংস (⚙️) আইকন আছে (`toolbarDidTapSettings`) — এখন শুধু অ্যাপ খোলার চেষ্টা করে; এটাকে বদলে **কিবোর্ডের ভেতরে প্যানেল** খোলান (নতুন `SettingsPanel: UIView`, `Panel` enum-এ নতুন কেস)।
- প্যানেলে: থিম বাছাই (৮টি প্রিসেট), হ্যাপটিক টগল, সাউন্ড টগল, (ইচ্ছামতো) নাম্বার রো, ইমোজি বাটন, কী প্রিভিউ। সব `KeyboardSettings` প্রপার্টি/`defaults.set` দিয়ে সেভ (নিচে `UserDefaults.standard`-এ ফল-ব্যাক আছে)। `Key`-গুলোর জন্য `KeyboardSettings.defaults.set(...)` ব্যবহার করুন (কিছু প্রপার্টি গ্যাটার-অনলি। setter নেই)।
- সেটিংস বদলালে কিবোর্ডে সাথে সাথে প্রয়োগ: `reloadSettings()` ডাকুন (`viewWillAppear`-এ ইতিমধ্যে আছে)।

### Task C — ভয়েস ফল-ব্যাক (Pasteboard)
- App Group না থাকায় `SharedVoiceStore` কাজ করে না। `VoiceInputView`-তে টেক্সট তৈরি হওয়ার পর (ও Gemini ঠিক করার পর) `UIPasteboard.general.string = টেক্সট` দিন এবং "কপি হয়েছে — কিবোর্ডে ডান পাশের 📋 দিয়ে বসান" নোট দেখান। কিবোর্ডে `ClipboardManager.refreshFromPasteboard()` ইতিমধ্যে প্যাস্টবোর্ড থেকে পড়ে (📋 বাটন চাপলে), তাই সেখান থেকেই বসবে। কিবোর্ড থেকে অ্যাপ খোলার কোড (`openHostApp`) অনিশ্চিত — না খুললে টোস্টে বলুন অ্যাপ নিজে খুলতে।

### Task D — ভবিষ্যৎ / পরে
- **Premium Settings UI (Host App):** `App/ContentView.swift` পুনর্লিখন — হিরো হেডার, লাইভ টেস্ট `TextField` একেবারে উপরে, কার্ড-স্টাইল সেকশন (Gboard/Ridmik স্টাইল)। (মনে রাখুন: App Group না থাকলে অ্যাপের সেটিংস কিবোর্ডে যাবে না; তাই অ্যাপের UI শুধু প্রিভিউ/ডকুমেন্টেশন/AI-key স্টোরেজের জন্য অর্থবহ।)
- **Custom Color Picker:** `ColorPicker` (SwiftUI) + কিবোর্ডের ভেতরেও কাস্টম রং বাছাইয়ের পথ (প্রিসেট স্যালেট/hex ইনপুট কিবোর্ড প্যানেলে)। `KeyboardTheme.custom()` ইতিমধ্যে তৈরি।
- **App Icon:** `App/Assets.xcassets/AppIcon.appiconset/` তে ইউজার `1024x1024.PNG` আপলোড করেছেন, **আসল মাপ ১২৫৪×১২৫৪** (RGB, alpha নেই) — ১০২৪ নয়। সমাধান: workflow-এ xcodegen-এর আগে `sips -z 1024 1024 "App/Assets.xcassets/AppIcon.appiconset/1024x1024.PNG"` স্টেপ যোগ করুন (এখনো যোগ হয়নি)। `Contents.json` ইউজারের আপলোড করা একটি আছে (176 বাইট) — পড়ে দেখুন `filename: "1024x1024.PNG"`, `idiom: universal`, `platform: ios`, `size: 1024x1024` আছে কিনা; না থাকলে ঠিক করুন। `project.yml`-এ `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` ইতিমধ্যে আছে।
- বাকি ব্যাকলগ: Last Word Buffer (Task A), লাইভ সেটিংস polling (কিবোর্ডে `settingsSignature` পরিবর্তন দেখে রিলোড — শুধু তখন কাজে লাগবে যখন সেটিংস কিবোর্ডের ভেতরেই বদলায়), কিবোর্ডে পরবর্তী শব্দ পূর্বাভাস, লাইভ ইনসার্ট (কমপোজিং অংশ টেক্সট বক্সে দেখানো)।

## জানা সীমাবদ্ধতা

- `bn-BD` স্পিচ রিকগনিশন আপল সমর্থন না করলে (ইউজারের Banglish আউটপুট দেখা যাওয়ার কারণ) ইংরেজি রিকগনাইজার + ফোনেটিক রূপান্তর ব্যবহার হয়।
- কিবোর্ড থেকে হোস্ট অ্যাপ খোলা (responder chain হ্যাক) iOS ভার্সনের ওপর নির্ভরশীল/অপরীক্ষিত।
- বাংলা মোডে টাইপ করা শব্দ স্পেস/সাজেশনের আগ পর্যন্ত সাজেশন বারে থাকে (বাফার পদ্ধতি)।
- Quick Backspace বাংলায় মাঝে এক অক্ষর কম/বেশি মুছতে পারে (iOS কোন ক্লাস্টার একসাথে মোছে তার ওপর নির্ভর)।
- GIF/স্টিকার: কপি-পেস্ট পদ্ধতি (Full Access লাগে); GIF খোঁজার জন্য GIPHY key কিবোর্ডেরই কোথাও সেট করতে হবে (অ্যাপের সেটিংস পৌঁছায় না — Task B-তে key ইনপুট যোগ করা বিবেচনায় রাখুন)। Gemini key-ও একই সমস্যা।
