# Sweetkey — CHANGELOG

প্রতিটি এন্ট্রিতে তারিখ, ফাইল ও কী বদলেছে লেখা থাকে। বিস্তারিত প্রেক্ষাপট `PROJECT_NOTES.md`-এ। নতুন এন্ট্রি ওপরে।

## ৪ ডিসেম্বর ২০২৬ (পরে) — commit `f79bfec`

### `CustomKeyboardExt/KeyboardViewController.swift` চার ফাইলে ভাগ
- `KeyboardViewController.swift` (১০.৯KB): সার্ভিস, স্টেট, ভিউ, lifecycle, `setupUI`, `applyTheme`, `reloadSettings`, `syncContext`, উচ্চতা।
- `KeyboardLayoutExt.swift` (১২.৬KB, নতুন): কী-র সারি, `rebuildKeys`/`makeKey`, callout, কী-টাচ (`keyTouchDown/End/keyTapped`), `updateShiftUI`, `updateSpaceLabel`, long-press সারণি (`static let`)।
- `KeyboardTypingExt.swift` (১১.৯KB, নতুন): long press, টাইপিং, ডিলিট/কুইক ব্যাকস্পেস, স্পেস ট্র্যাকপ্যাড, `commitBuffer`, ইংরেজি prefix, `afterTextChange`, অটো-শিফট।
- `KeyboardPanelExt.swift` (১৩.৬KB, নতুন): সাজেশন, পেজ/ভাষা/প্যানেল, টোস্ট, হোস্ট অ্যাপ/ভয়েস, সব delegate (Toolbar, SettingsPanel, SuggestionBar, Emoji, GIF, Sticker, ClipboardHistoryBar)।
- লজিক অপরিবর্তিত। শুধু সদস্যগুলোর `private` সরানো (internal), কারণ extension এখন আলাদা ফাইলে। কারণ: টুলের ফাইল-আকারের সীমা (বড় ফাইল কাটা পড়ত)।

### গ্লাস ইফেক্ট
- `viewDidLoad` ও `applyTheme()` দুটোতেই `view.backgroundColor = .clear` (এবং `inputView?.backgroundColor = .clear`)। `applyTheme()` আর সলিড `theme.background` বসায় না।
- সবার পেছনে `UIVisualEffectView` (`blurView`, `.systemThinMaterial`, টাচ বন্ধ), `setupUI()`-এ `insertSubview(_, at: 0)`।
- থিমের `background` রং ৪৫% alpha-তে ব্লারের `contentView`-এ tint হয়ে বসে।

### বাংলা মোডে শিফট
- `updateAutoShift()`: বাংলা মোডে অটো-শিফট কখনো নয়; ৩ সেকেন্ডের বেশি পুরোনো `.once` ও যেকোনো `.caps` সাফ হয়ে `.off`।
- `handleShiftTap()`: বাংলা মোডে caps-lock (ডাবল-ট্যাপ) বন্ধ। হাতে একবার চাপা Shift **কাজ করে** (ট ঠ ড ঢ ণ ষ লিখতে Avro-তে বড় হাতের অক্ষর লাগে)।
- `toggleLanguage()`: বাংলা মোডে ঢুকলে `shiftState = .off` (আগে থেকেই ছিল, মন্তব্যসহ রাখা হয়েছে)।

### যাচাই বাকি
- কিছুই compile করা হয়নি; `theme.background` `UIColor` ধরে নেওয়া হয়েছে। GitHub Actions build লাল হলে error log দিন।

## ৪ ডিসেম্বর ২০২৬ — commit `655d988`

### commit `9f6c470` — `Shared/DictionaryLoader.swift`
- থ্রেড-সেফ লোডার (`NSLock`); `preloadInBackground()` দিয়ে ব্যাকগ্রাউন্ডে লোড, তাই টাইপ আটকায় না।
- `bangla_words.txt` খোঁজে `Bundle.main` ও `Bundle(for:)`-এ; ফাইল না পেলে ক্র্যাশ নয়, সব কোয়েরি খালি/nil ফেরত দেয়।
- নতুন API: `contains(_:)`, `nearestWord(to:maxDistance:)` (Levenshtein, দৈর্ঘ্য-ভিত্তিক বাকেট), `isLoaded`। পুরোনো `words` (Set) ও `load()` আগের মতোই আছে।

### commit `655d988` — `Shared/AvroConverter.swift`
- **Tumi বাগ ঠিক:** শুধু প্রথম অক্ষর বড় হাতের (auto-capitalize) হলে অভিধানের শব্দ ফোনেটিক নিয়মের (`T` = `ট`) আগে জেতে। `Tumi`/`tumi`/`TUMI` সবই `তুমি`। মাঝখানের বড় হাতের অক্ষর (`paTa`) আগের মতো Avro নিয়মে থাকে।
- **`auto` → `অটো`, `mobile` → `মোবাইল`:** `loanExtras` দিয়ে (ছোট বা প্রথম-অক্ষর-বড় যেকোনো লেখায়)।
- **স্পেসে অটো-কারেক্ট:** `convertWord` (স্পেস, সাজেশন কমিট, ইত্যাদি) এখন ভুল বানানে সবচেয়ে কাছের শব্দ বসায়: প্রথমে `BanglaFuzzyMatcher` (`larini` → `পারিনি`, `bool` → `ভুল`), তারপর `DictionaryLoader.nearestWord`। ইঞ্জিনের অভিধানের শব্দ বা শব্দতালিকায় থাকা শব্দ বদলায় না; ৪ অক্ষরের কম ইনপুটে চলে না। কিছু না মিললে Avro ফোনেটিক ফলই থাকে।
- `dictionarySuggestions` এ শব্দতালিকার নিকটতম শব্দ যোগ।
- `AvroConverter.autoCorrectEnabled` (ডিফল্ট `true`) দিয়ে সংশোধন বন্ধ করা যায়। ভয়েস ইনপুটে (`convertText`) সংশোধন বন্ধ।
- `AvroConverter.init()` এখন `DictionaryLoader`-এর ব্যাকগ্রাউন্ড লোড শুরু করে।
- `BanglaPhoneticEngine.swift` **বদলানো হয়নি** (ফাইল বড়); তাই ইঞ্জিনের private অভিধানের T/D/N/R-দিয়ে-শুরু শব্দগুলোর অনুলিপি `priorityWords`-এ রাখা হয়েছে।

### যা এখনো বাকি
- `Shared/bangla_words.txt` রিপোতে নেই (ইউজার আপলোড করবেন)। না থাকলে অটো-কারেক্ট শুধু `BanglaFuzzyMatcher`-এর ছোট তালিকার ওপর চলবে।
- কোনো কিছুই compile করে যাচাই হয়নি; GitHub Actions build লাল হলে error log দিন।
