# Sweetkey — CHANGELOG

প্রতিটি এন্ট্রিতে তারিখ, ফাইল ও কী বদলেছে লেখা থাকে। বিস্তারিত প্রেক্ষাপট `PROJECT_NOTES.md`-এ।

## ৪ ডিসেম্বর ২০২৬

### commit `9f6c470` — `Shared/DictionaryLoader.swift`
- থ্রেড-সেফ লোডার (`NSLock`); `preloadInBackground()` দিয়ে ব্যাকগ্রাউন্ডে লোড, তাই টাইপ আটকায় না।
- `bangla_words.txt` খোঁজে `Bundle.main` ও `Bundle(for:)`-এ; ফাইল না পেলে ক্র্যাশ নয়, সব কোয়েরি খালি/nil ফেরত দেয়।
- নতুন API: `contains(_:)`, `nearestWord(to:maxDistance:)` (Levenshtein, দৈর্ঘ্য-ভিত্তিক বাকেট), `isLoaded`। পুরোনো `words` (Set) ও `load()` আগের মতোই আছে।

### পরের commit — `Shared/AvroConverter.swift`
- **Tumi বাগ ঠিক:** শুধু প্রথম অক্ষর বড় হাতের (auto-capitalize) হলে অভিধানের শব্দ ফোনেটিক নিয়মের (`T` = `ট`) আগে জেতে। `Tumi`/`tumi`/`TUMI` সবই `তুমি`। মাঝখানের বড় হাতের অক্ষর (`paTa`) আগের মতো Avro নিয়মে থাকে।
- **`auto` → `অটো`, `mobile` → `মোবাইল`:** `loanExtras` দিয়ে (ছোট বা প্রথম-অক্ষর-বড় যেকোনো লেখায়)।
- **স্পেসে অটো-কারেক্ট:** `convertWord` (স্পেস, সাজেশন কমিট, ইত্যাদি) এখন ভুল বানানে সবচেয়ে কাছের শব্দ বসায়: প্রথমে `BanglaFuzzyMatcher` (`larini` → `পারিনি`, `bool` → `ভুল`), তারপর `DictionaryLoader.nearestWord`। ইঞ্জিনের অভিধানের শব্দ বা শব্দতালিকায় থাকা শব্দ বদলায় না; ৪ অক্ষরের কম ইনপুটে চলে না। কিছু না মিললে Avro ফোনেটিক ফলই থাকে।
- `dictionarySuggestions` এ শব্দতালিকার নিকটতম শব্দ যোগ।
- `AvroConverter.autoCorrectEnabled` (ডিফল্ট `true`) দিয়ে সংশোধন বন্ধ করা যায়। ভয়েস ইনপুটে (`convertText`) সংশোধন বন্ধ।
- `AvroConverter.init()` এখন `DictionaryLoader`-এর ব্যাকগ্রাউন্ড লোড শুরু করে।
- `BanglaPhoneticEngine.swift` **বদলানো হয়নি** (ফাইল বড়); তাই ইঞ্জিনের private অভিধানের T/D/N/R-দিয়ে-শুরু শব্দগুলোর অনুলিপি `priorityWords`-এ রাখা হয়েছে।

### যা এখনো বাকি
- `Shared/bangla_words.txt` রিপোতে নেই (ইউজার আপলোড করবেন)। না থাকলে অটো-কারেক্ট শুধু `BanglaFuzzyMatcher`-এর ছোট তালিকার ওপর চলবে।
- `CustomKeyboardExt/KeyboardViewController.swift` এই কাজে বদলানো হয়নি (ফাইল ৪৫KB; টুল শেষ অংশ কেটে দেয়)। বাকি: `view.backgroundColor = .clear` + পেছনে `UIVisualEffectView` (glass), এবং বাংলা মোডে `shiftState = .off` জোর করা। দেখা গেছে `updateAutoShift()`-এ `!isBanglaMode` গার্ড আগে থেকেই আছে; কুইক ব্যাকস্পেস `settings.quickBackspace` চালু থাকলে কাজ করে; `commitBuffer()`-এ `learnedWords.record` আছে।
- কোনো কিছুই compile করে যাচাই হয়নি; GitHub Actions build লাল হলে error log দিন।
