# Sweetkey — PROJECT_NOTES (পরের চ্যাটের জন্য একমাত্র সত্যের উৎস)

শেষ আপডেট: ২ ডিসেম্বর ২০২৬ — পরের সেশন শুরুর আগে এই ফাইল পড়ে নিন। কোড লিখতে হলে আগে repo-র বর্তমান ফাইল পড়ুন, স্মৃতির ওপর ভরসা নয়।

## কাজের নিয়ম (ইউজারের নির্দেশ)

- উত্তর সবসময় **বাংলায়** (প্রযুক্তিগত শব্দ ইংরেজি)। চ্যাটে কোড ছাপাবেন না; সরাসরি GitHub-এ `main` ব্রাঞ্চে commit করুন, অনুমোদন চাইবেন না।
- **টোকেন বাঁচাতে একবারে একটি ছোট টাস্ক।** ইউজার যে ফাইলগুলো পড়তে বলেন শুধু সেগুলোই পড়ুন (জরুরি না হলে বাড়তি ফাইল নয়, পড়লে জানান)। কিন্তু যে ফাইল compile-এর জন্য দরকার (যেমন `KeyboardSettings`-এর প্রপার্টির নাম) সেটা না পড়ে অনুমান করা যাবে না।
- ছোট ছোট batch-এ কাজ করুন, শেষে শুধু বাংলায় সারসংক্ষেপ দিন।
- Sandbox-এ Swift compiler নেই → কোড compile করে দেখা যায় না। আসল পরীক্ষা GitHub Actions build (লাল হলে ইউজার error log দেবেন)। বড় ফাইল push-এর পর raw URL থেকে নামিয়ে বন্ধনী মিল দেখুন।
- GitHub push মাঝে "authentication/permission" ত্রুটিতে আটকায়। দুটি কারণ নিশ্চিত (২ ডিসেম্বর ২০২৬): (ক) **`.github/workflows/*` ফাইলে লেখা যায় না** — connector-এ workflow পারমিশন নেই; সেই ফাইল push-এর সাথে বাকি সবও ব্যর্থ হয়, তাই workflow বদলাতে হলে ইউজারকে নিজে করতে বলুন (বা বিকল্প পথ খুঁজুন, যেমন project.yml-এর `preGenCommand`); (খ) অন্য ক্ষেত্রে সাময়িক — আবার চেষ্টা করুন, বড় push ভাঙা ছোট ছোট করে দিন। প্রতিবার push-এর পর `main`-এ build চলে (শুধু নোটস বদলালে commit message-এ `[skip ci]` দিন)।

## স্থাপত্য

| ফোল্ডার | target | কাজ |
|---|---|---|
| `App/` | Host App (SwiftUI) | Settings UI, Sticker Maker, Voice Input |
| `CustomKeyboardExt/` | Keyboard Extension (UIKit) | কিবোর্ড, Avro ইঞ্জিন, প্যানেল |
| `Shared/` | দুটোরই | থিম, সেটিংস, AI, Avro কনভার্টার, অভিধান |
| `Scripts/` | build-সহায়ক | `prepare_icon.sh` (xcodegen `preGenCommand` দিয়ে চলে) |

- XcodeGen (`project.yml`) দিয়ে project বানায়; নতুন ফাইল ফোল্ডারে রাখলেই অটো যোগ হয়।
- Build: `.github/workflows/build_ipa.yml` → **unsigned IPA** (CODE_SIGNING_ALLOWED=NO)। ইউজার নিজে LCsign/Ryuksign/ESign দিয়ে শেয়ার্ড সার্টিফিকেটে সাইন করেন।
- deployment target iOS 16.0, Swift 5.9, শুধু iPhone। Extension-এ `APPLICATION_EXTENSION_API_ONLY=YES` (কোডে `UIApplication.shared` ব্যবহার নিষিদ্ধ; Host App-এ ব্যবহার বৈধ)।

## ইউজারের গুরুত্বপূর্ণ পরিস্থিতি (সবার আগে পড়ুন)

- **ইউজারের নিজস্ব Apple Developer অ্যাকাউন্ট নেই।** শেয়ার্ড (অন্যের) সার্টিফিকেট/প্রোফাইল ব্যবহার করেন। তাই **App Group কাজ করে না।**
- **চূড়ান্ত যাচাই (২ ডিসেম্বর ২০২৬):** ইউজার IPA Auditor দিয়ে Provisioning Profile দেখেছেন — প্রোফাইলে শুধু রিসেলারের App Group (`group.2d335...`) আছে, `group.com.sweet.customkeyboard` **নেই**। এই সার্টিফিকেটে App Group কখনো কাজ করবে না। **App Group ঠিক করার চেষ্টা করবেন না; Clipboard fallback-ই একমাত্র পথ।**
- ফলে Host App ও Keyboard আলাদা স্টোরেজ দেখে — অ্যাপের সেটিংস কিবোর্ডে পৌঁছায় না। তাই **সব সেটিংস কিবোর্ডের ভেতরেই (⚙️ `SettingsPanel`) থাকতে হবে**; Host App UI শুধু প্রিভিউ/ডকুমেন্টেশন/Voice Input-এর জন্য (অ্যাপের ভেতরে সেটা স্পষ্ট বলা আছে)।
- **`Shared/KeyboardSettings.swift` — কঠোরভাবে `UserDefaults.standard` (২ ডিসেম্বর ২০২৬, ঠিক করা হয়েছে):** App Group / suite / provisioning profile (`embedded.mobileprovision`) খোঁজার সব লজিক (`resolveStorage`, `embeddedProfileInfo`) **মুছে ফেলা হয়েছে**; রিসেলারের `group.2d335...` কোথাও পরীক্ষা বা ব্যবহার হয় না। `KeyboardSettings.defaults` এখন সরাসরি `UserDefaults.standard`। সব ম্যানেজার (`ClipboardManager`, `LearnedWordsManager`) `KeyboardSettings.defaults` দিয়ে যায়; কিবোর্ডের ভেতরে `KeyboardSettings.xxx = ...` দিলেই লোকাল স্টোরেজে সেভ হয়। **compile-সামঞ্জস্যের জন্য পুরোনো সদস্যগুলো রাখা আছে, কিন্তু সব নিষ্ক্রিয়:** `storage` (groupID সবসময় `nil`, তালিকা খালি), `appGroupAvailable` (সবসময় `false`), `sharedContainerURL` (সবসময় `nil`), `diagnosticSummary` (শুধু "UserDefaults.standard" বলে), `suiteName`/`defaultGroupID` (শুধু নাম-স্ট্রিং, কোনো suite খোলে না)। কারণ: অন্য ফাইল (`StickerMakerView`, `SharedVoiceStore` ইত্যাদি) পড়া হয়নি, তাই সেগুলো এই সদস্য ডাকে কি না জানা নেই। কেউ `UserDefaults(suiteName: KeyboardSettings.suiteName)` ডাকলে সেটা অ্যাপ-লোকাল suite হবে (শেয়ার্ড নয়) — build-এর পর `grep` করে এসব কল সরিয়ে `KeyboardSettings.defaults` দিন। আগের গ্রুপ/স্ট্যান্ডার্ড মিশ্র স্টোরেজে সেভ করা পুরোনো মান থাকলে তা `UserDefaults.standard`-এ নেই — সেটিংস একবার ডিফল্টে ফিরতে পারে (শেখা শব্দ/ক্লিপবোর্ড ইতিহাসও রিসেট হতে পারে)।
- গুরুত্বপূর্ণ সিদ্ধান্ত: কিবোর্ডের ও অ্যাপের মধ্যে ডেটা ডায়রেক্ট শেয়ার হবে না; যা দরকার সেটা কিবোর্ডের ভেতরে বা Pasteboard-এর মাধ্যমে যাবে (Full Access লাগবে)।

## সম্পন্ন (repo-তে push হয়ে গেছে)

1. `Shared/AvroConverter.swift` — `BanglaConjunctRules` + `AvroConverter`: Banglish অভিধান → Avro ইঞ্জিন → অবৈধ যুক্তাক্ষর ঠিক। `ajke` → `আজকে`।
2. `Shared/BanglishDictionary.swift` — ২৫০টির মতো ইংরেজি শব্দ (default → ডিফল্ট, mobile → মোবাইল…)।
3. `App/VoiceInputManager.swift` — `bn-BD` লোক্যাল (না পেলে en-US ফল-ব্যাক + নোট), আউটপুট `AvroConverter.convertText` দিয়ে বাংলায়।
4. `project.yml` — App target-এ `CustomKeyboardExt/BanglaPhoneticEngine.swift` যোগ (ভয়েসে ব্যবহারের জন্য), `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`, `UILaunchScreen: {}`, কিবোর্ডে `IsASCIICapable: true`।
5. `Shared/KeyboardSettings.swift` — সেটিংসের একমাত্র উৎস (key/default/snapshot/`settingsSignature`/`themeSignature`, কাস্টম থিম hex রং, পিন করা টেক্সট, API key, রিসেট); স্টোরেজ কঠোরভাবে `UserDefaults.standard` (উপরে দেখুন)।
6. `Shared/KeyboardTheme.swift` — ৮টি প্রিসেট থিম (ids: `dark`, `light`, `neon`, `amoled`, `pink`, `blue`, `forest`, `sunset`) + `KeyboardTheme.custom()`।
7. `Shared/ThemeManager.swift` (`currentThemeID`/`hapticsEnabled`/`soundEnabled` — গেটার ও সেটার, সবই `KeyboardSettings` দিয়ে), `Shared/SharedVoiceStore.swift`, `Shared/AIService.swift` (Gemini), `Shared/LearnedWordsStore.swift`।
8. কিবোর্ড UI অংশ: `KeyButton`, `KeyCalloutView`, `KeyboardToolbar`, `SuggestionBar`, `ClipboardHistoryBar`, `HapticManager` (প্রতি কলে `hapticsEnabled` চেক করে), `GIFPanel` (GIPHY), `StickerPanel`।
9. `KeyboardViewController.swift`: QWERTY রো, শিফট/ক্যাপস, নাম্বার রো, কী লং-প্রেস হিন্ট, কুইক ব্যাকস্পেস, স্পেস ট্র্যাকপ্যাড, প্যানেল সুইচিং, অটো-ক্যাপিটালাইজ, ক্লিপবোর্ড বার (পিন সহ)।
10. অ্যাপ: `ContentView`, `ThemePickerView`, `DictionaryManagerView`, `StickerMakerView`, `VoiceInputView`/`VoiceInputManager` (সেটিংস কিবোর্ডে পৌঁছায় না)।
11. আগের বাগ ফিক্স: `.amoled` থিম, `SharedVoiceStore`-এ AIService কপি, `SuggestionBar` রং, ক্লিপবোর্ড ছাঁটা টেক্সট, Sticker/GIF FlowLayout।
12. **Task A — DONE (commit `6927c03`):** `KeyboardViewController` `AvroConverter` ব্যবহার করে (`converter.convertWord`, `converter.dictionarySuggestions`)। নতুন `CustomKeyboardExt/SettingsPanel.swift` (⚙️ কিবোর্ডের ভেতরে প্যানেল): থিম Dark/Light/Neon (`UISegmentedControl`) + হ্যাপটিক টগল (`UISwitch`), সেভ `ThemeManager` → `KeyboardSettings` → `UserDefaults.standard`।
13. **Task A-3 — Haptics যাচাই:** `HapticManager` সবকটি মেথডে `ThemeManager.shared.hapticsEnabled` চেক করে, কোডে ত্রুটি পাওয়া যায়নি। ক্লিক **সাউন্ড** আলাদা (`soundEnabled`, ডিফল্ট ON); প্যানেলে সাউন্ড টগল এখনো নেই।
14. **Engine বাগ ফিক্স ১ — Case Insensitivity (১ ডিসেম্বর ২০২৬, commit `4cd846c` ইঞ্জিন + `7a730db` কিবোর্ড):** `BanglaPhoneticEngine.swift`-এ `static func foldCase(_:)` ও `static let strictCaseFold = false`। নিয়ম (ডিফল্ট): (ক) শব্দের **প্রথম অক্ষর বড় হাতের** (Shift একবার) → ছোট ধরা হয়; (খ) **পুরো শব্দ বড় হাতের** (Caps, একাধিক অক্ষর) → পুরোটা ছোট। ফলে `Tumi`/`TUMI`/`tumi` একই (`তুমি`), `T` একা = `t` (ত)। **শব্দের মাঝখানের বড় হাতের অক্ষর** (যেমন `paTa` → পাটা, `bhaR` → ভাড়) Avro নিয়মেই থাকে, যাতে ট ঠ ড ঢ ণ ষ ড় ঢ় ঙ ঞ ৎ ঊ ঈ ঔ ঐ লেখা যায়। `phoneticConvert` ইঞ্জিনের ভেতরে ফোল্ড করে; `KeyboardViewController` `commitBuffer()`/`refreshSuggestions()`-এ কনভার্টারে (Banglish অভিধান সহ) পাঠানোর আগে একই `foldCase` ডাকে (সাজেশন বারে raw অপরিবর্তিত দেখায়)। **কঠিন মোড:** `strictCaseFold = true` করলে সব অক্ষর সবখানে ছোট ধরা হবে — তখন বড় হাতের অক্ষরে ট/ঠ/ড/ঢ/ণ/ষ ইত্যাদি আর লেখা যাবে না (ছোট হাতের বিকল্প বানান যোগ না করা পর্যন্ত)।
15. **Engine বাগ ফিক্স ২ — Last Word Buffer সম্পূর্ণ সরানো (commit `7a730db`):** `KeyboardViewController.swift` থেকে `LastCommit`, `lastCommit`, `isRestoringWord`, `tryRestoreLastWord`/`continueRestore`/`scheduleRestore`/`finishRestore` ও সব সংশ্লিষ্ট গার্ড/অ্যাসাইনমেন্ট মুছে ফেলা হয়েছে (এটাই লুপ বাগের কারণ ছিল)। ব্যাকস্পেস এখন শুধু সাধারণভাবে মোছে: বাফারে অক্ষর জমা থাকলে আগে বাফার থেকে, নইলে `deleteBackward()` — ইংরেজি রূপ ফেরত আসে না। `LearnedWordsManager.forget(word:language:)` ফাইলে থেকে গেছে, কিন্তু কিবোর্ড এখন আর ডাকে না।
16. **Batch B-3 (আংশিক) — DONE (২ ডিসেম্বর ২০২৬, commit `c68c197`):** `SettingsPanel` এখন `UIScrollView`-এর ভেতরে (হেডার ⚙️/ABC পিন করা)। নতুন: **Keyboard Height** স্লাইডার (৮০%–১২০%, `KeyboardSettings.heightScale` — এখন get/set), **Font Size** স্লাইডার (৮০%–১৩০%, নতুন `KeyboardSettings.fontScale`, key `kb.fontScale`, `Snapshot.fontScale` শেষে ডিফল্ট মান সহ, `resetToDefaults`/`settingsSignature`-এ যোগ), **GIPHY API Key** `UITextField` + **Paste** বাটন (প্রতি অক্ষরে `KeyboardSettings.giphyAPIKey`-এ সেভ, শেষে টোস্ট)। স্লাইডার আঙুল তুললে ৫% ধাপে স্ন্যাপ → সেভ → `settingsPanelDidChangeLayout()` → `KeyboardViewController.reloadSettings()` (উচ্চতা বদলালে `updateHeight`, ফন্ট বদলালে `rebuildKeys`)। `KeyButton` এখন সব ফন্ট/আইকন `KeyboardSettings.fontScale` দিয়ে স্কেল করে। নতুন delegate: `settingsPanelDidChangeLayout()`, `settingsPanelDidReport(_:)` (টোস্ট)। নোট: প্যানেল খোলা থাকার সময় কিবোর্ডের উচ্চতা সর্বনিম্ন ৩১০pt (`updateHeight`), তাই Height স্লাইডারের আসল ফল ABC-তে ফিরলে দেখা যাবে। এই টাস্কে পড়া অতিরিক্ত ফাইল (compile-এর জন্য দরকার ছিল): `Shared/KeyboardSettings.swift`, `CustomKeyboardExt/KeyButton.swift`।
17. **Task C — Voice Pasteboard ফল-ব্যাক, Manager পাশ DONE:** `App/VoiceInputManager.swift`-এ `@Published showPasteboardAlert`, `pasteboardAlertMessage = "Text copied. Tap to paste in keyboard."` ও `func deliverCorrectedText(_:)` (ট্রিম করে `UIPasteboard.general.string`-এ কপি + alert flag true)। `startRecording()` alert flag রিসেট করে।
18. **Task C-শেষ — VoiceInputView ওয়ায়ারিং DONE (২ ডিসেম্বর ২০২৬):** `App/VoiceInputView.swift` — `fixWithAI()`-এর Gemini সফল কলব্যাকে `fixedText = output` এর পরে `voice.deliverCorrectedText(output)` ডাকা হয়; `NavigationStack`-এ `.alert(voice.pasteboardAlertMessage, isPresented: $voice.showPasteboardAlert)` (একটি "OK" বাটন) বাইন্ড করা হয়েছে। "সংরক্ষণ ও কিবোর্ডে পাঠান" বাটন অপরিবর্তিত (`SharedVoiceStore` + Pasteboard দুটোই লেখে)। এই টাস্কে `VoiceInputManager.swift` **পড়া হয়নি** (ইউজারের নির্দেশে) — `showPasteboardAlert` `@Published Bool` এবং `pasteboardAlertMessage` `String` ধরে নেওয়া হয়েছে (notes থেকে); build লাল হলে প্রথমে এই দুটোর টাইপ মেলান।
19. **ফাইনাল পোলিশ — DONE (২ ডিসেম্বর ২০২৬):** পড়া ফাইল: `App/SweetkeyApp.swift`, `App/ContentView.swift`, `CustomKeyboardExt/EmojiPanel.swift` + (আইকনের জন্য দরকারি) `project.yml`, `.github/workflows/build_ipa.yml`, `App/Assets.xcassets/**`।
    - **App Icon:** `project.yml`-এ `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` আগে থেকেই ছিল (রাখা হয়েছে)। আসল সমস্যা ছিল `AppIcon.appiconset/Contents.json`-এ `filename` না থাকা (ছবি লিংক হচ্ছিল না) → `"filename": "1024x1024.PNG"` যোগ করা হয়েছে। সাথে `App/Assets.xcassets/Contents.json` (রুট ক্যাটালগ ফাইল) বানানো হয়েছে (আগে ছিল না)। `App` ফোল্ডার XcodeGen source হওয়ায় xcassets অটো লিংক হয়।
    - **আইকনের মাপ/alpha:** মূল PNG ১২৫৪×১২৫৪ (১০২৪ নয়), alpha থাকতে পারে। workflow বদলানো যায় না (উপরে নিয়ম দেখুন), তাই `project.yml`-এ `options.preGenCommand: sh Scripts/prepare_icon.sh` যোগ — স্ক্রিপ্ট `sips` দিয়ে CI চলার সময় (xcodegen-এর আগে) ছবিকে ১০২৪×১০২৪ করে JPEG রাউন্ড-ট্রিপে alpha ফ্ল্যাট করে PNG-তে ফেরত লেখে (শুধু বিল্ড-কপিতে, repo-র ফাইল অপরিবর্তিত)। **অযাচাই:** `preGenCommand` আসলে CI-তে চলেছে কি না ও আইকন IPA-তে দেখা যাচ্ছে কি না — Actions লগে "prepare_icon"/`sips` আউটপুট দেখুন। লাল হলে actool এরর প্রথমে দেখুন।
    - **Host App UI (`ContentView`) পুনর্লেখ:** হিরো গ্র্যাডিয়েন্ট হেডার (আইকন + চিপ), তথ্য ব্যানার (অ্যাপের সেটিংস কিবোর্ডে পৌঁছায় না), সেটআপ কার্ড (২ ধাপ + Settings খোলার বাটন), লাইভ টেস্ট `TextField`, রঙিন আইকনসহ সেকশন কার্ড (থিম, লেআউট, টাইপিং, ফিডব্যাক, ডিকশনারি, AI/GIF key, টুলস), রিসেট বাটন। পুরোনো **App Group ডায়াগনস্টিক সেকশন বাদ** (ভুল তথ্য দিচ্ছিল; `appGroupAvailable`/`lastHeartbeat` আর ডাকা হয় না)। সব `@AppStorage` key/default আগের মতোই (`KeyboardSettings.Key.*`/`Default.*`); আগের বাইন্ডিং অক্ষুণ্ণ। ছোট প্রাইভেট কম্পোনেন্টসহ (`IconBadge`, `SectionCard`, `ToggleRow`, `SliderRow`, `StepRow`, `KeyFieldRow`, `LinkLabel`) এই ফাইলেই। `SweetkeyApp`-এ শুধু `.tint(...)` যোগ। Custom Color Picker এখনো বাকি।
    - **ইমোজি প্যানেল:** ২৪টির বদলে নিশ্চিত ১১০-ও বেশি নতুন ইমোজি — মোট ৥ ১১০টির বেশি বেড়েছে (নতুন ক্যাটাগরি: **People, Animals, Food, Activities, Travel**; আগের Gestures → People-এ রূপান্তর; Faces/Hearts/Objects/Symbols-এও যোগ)। সবগুলো Emoji 13 বা তার আগের (iOS 16-এ সব দেখায়, ZWJ সিকোয়েন্স বাদ)। নতুন tuple রূপ `(id, icon, emojis)`; ট্যাবে ইমোজি-আইকন দেখায় (accessibilityLabel = id)। **বাগ ফিক্স:** আগে `categoryStack` scroll-এর frame-এর সাথে পিন করা ছিল (স্ক্রল হতো না) → এখন `contentLayoutGuide`/`frameLayoutGuide` দিয়ে আড়াআড়ি স্ক্রল; ক্যাটাগরি বদলালে তালিকা শুরুর দিকে ফেরে।

- **অযাচাইকৃত:** Swift compiler নেই; উপরের কোড GitHub Actions build-এর আগে compile-যাচাই হয়নি। লাল হলে error log দিন।

## বাকি (PENDING) — ইউজার বললে একটি একটি করে করুন

### Batch B (ইউজারের তালিকা)
1. **Fuzzy matching (সাজেশন):** `larini` → `পারিনি`, `bool` → `ভুল`। প্রস্তাব: `AvroConverter.dictionarySuggestions`-এ ফোনেটিক-জোড় (l/p, b/bh, ই/ি ইত্যাদি) ও এডিট-ডিস্ট্যান্স মিলিয়ে সাজেশন; এছাড়া অভিধানে `parini`/`bhul` এন্ট্রি থাকা দরকার।
2. **`Shared/BanglishDictionary.swift` সম্পসারণ:** ≥৫০০ কমন ইংরেজি শব্দ (number → নাম্বার, mobile → মোবাইল, system → সিস্টেম…)।
3. **`SettingsPanel.swift` — বাকি অংশ (Control Center):** সাউন্ড টগল, বাকি ৫টি থিম (AMOLED, Pink, Blue, Forest, Sunset), Gemini key ফিল্ড, নাম্বার রো টগল, ইমোজি বাটন লুকানো, কী প্রিভিউ। (Height/Font/GIPHY শেষ।) GIPHY ফিল্ডে সরাসরি টাইপ করা কিবোর্ড এক্সটেনশনের ভেতরে কাজ করে কি না ডিভাইসে **যাচাই হয়নি**; না করলে **Paste** বাটন (ক্লিপবোর্ড থেকে) ব্যবহার করুন। `GIFPanel` সত্যিই `KeyboardSettings.giphyAPIKey` পড়ে কি না যাচাই করা বাকি (ফাইল পড়া হয়নি)। প্যানেলের ন্যূনতম উচ্চতা ৩১০pt।
4. **Host App — Custom Color Picker** (`KeyboardTheme.custom()` তৈরি আছে) — এখনো সেটিংস কিবোর্ডে পৌঁছায় না, তাই কিবোর্ডের ভেতরে দিতে হবে (অগ্রাধিকার কম)।

### অন্যান্য ব্যাকলগ
- পরবর্তী শব্দ পূর্বাভাস, লাইভ ইনসার্ট (কমপোজিং অংশ টেক্সট বক্সে), ট ঠ ড ঢ ণ ষ-র জন্য ছোট হাতের বিকল্প বানান (কঠিন case-fold মোড চালু করলে লাগবে)।
- `KeyboardSettings.suiteName` / `appGroupAvailable` / `sharedContainerURL` / `diagnosticSummary` / `storage`-এর বাকি কলগুলো খুঁজে সরানো (এখন নিষ্ক্রিয় স্টাব; `ContentView` আর ডাকে না; বাকিগুলোর জন্য repo জুড়ে `grep` দরকার)।

## জানা সীমাবদ্ধতা

- `bn-BD` স্পিচ রিকগনিশন আপল সমর্থন না করলে ইংরেজি রিকগনাইজার + ফোনেটিক রূপান্তর ব্যবহার হয়।
- কিবোর্ড থেকে হোস্ট অ্যাপ খোলা (responder chain হ্যাক) iOS ভার্সনের ওপর নির্ভরশীল/অপরীক্ষিত।
- বাংলা মোডে টাইপ করা শব্দ স্পেস/সাজেশনের আগ পর্যন্ত সাজেশন বারে থাকে (বাফার পদ্ধতি)।
- Quick Backspace বাংলায় মাঝে এক অক্ষর কম/বেশি মুছতে পারে (iOS কোন ক্লাস্টার একসাথে মোছে তার ওপর নির্ভর)।
- GIF/স্টিকার: কপি-পেস্ট পদ্ধতি (Full Access লাগে); GIPHY ও Gemini key কিবোর্ডের ভেতরেই সেট করতে হয়।
