# Sweetkey — PROJECT_STATUS (পরের সেশনে সবার আগে এই ছোট ফাইল পড়ুন)

শেষ আপডেট: ৫ ডিসেম্বর ২০২৬ (commit `0348000` পর্যন্ত)। এই ফাইল ০৪–০৬ KB রাখা হয়, যাতে টুল পুরোটা পড়তে পারে।
পুরোনো বিস্তারিত ইতিহাস `PROJECT_NOTES.md`-এ (২২ নং এন্ট্রি পর্যন্ত, ~৪৬KB, **সম্পূর্ণ পড়া যায় না হতে পারে**) — শুধু দরকার হলে পড়ুন। **২২ নং-এর পরের সব পরিবর্তন এই ফাইল ও `CHANGELOG.md`-এ।** দুই জায়গায় মিল না পেলে এই ফাইল সত্য।

## কাজের নিয়ম (ইউজারের নির্দেশ)

- উত্তর সবসময় **বাংলায়**; চ্যাটে পুরো ফাইল/লম্বা কোড নয়, শুধু diff; ইউজারের স্পষ্ট "হ্যাঁ" পেলে তবেই `main`-এ commit (আগের "সরাসরি commit" নিয়ম বাতিল)। শুধু নোটস/changelog বদলালে commit message-এ `[skip ci]`।
- একবারে একটি ছোট টাস্ক; ইউজার যে ফাইল পড়তে বলেন সেগুলোই। compile-এর জন্য দরকারি ফাইল (প্রপার্টির নাম ইত্যাদি) না পড়ে অনুমান নয়।
- Sandbox-এ Swift compiler নেই; আসল পরীক্ষা GitHub Actions build (লাল হলে ইউজার error log দেবেন) ও ডিভাইস টেস্ট।
- `.github/workflows/*` লেখা যায় না (connector-এ পারমিশন নেই)। `get_file_contents` ~৩৬KB-তে কেটে দেয়, `push_files` পুরো ফাইল বদলায় — ফাইল <১৫KB রাখুন। প্রতিটি লেখার আগে `confirm_action`; অনুমতি হুবহু একই আর্গুমেন্টের জন্য।

## ইউজারের পরিস্থিতি

- নিজস্ব Apple Developer অ্যাকাউন্ট নেই (শেয়ার্ড সার্টিফিকেট, নিজে LCsign/Ryuksign/ESign-এ সাইন)। **App Group কাজ করে না** (প্রোফাইলে শুধু রিসেলারের গ্রুপ) — চেষ্টা করবেন না।
- সব সেটিংস `KeyboardSettings` দিয়ে `UserDefaults.standard`-এ। **Host App ও কিবোর্ড আলাদা স্টোরেজ দেখে** — অ্যাপের টগল (যেমন Number Row) কিবোর্ডে পৌঁছায় না। সব সেটিংস কিবোর্ডের ভেতরের ⚙️ `SettingsPanel`-এ থাকতে হবে।
- GIF/স্টিকার/নেটওয়ার্কে Full Access লাগে। কিবোর্ড এক্সটেনশনের মেমোরি সীমা ~৬০MB (স্থানের ওপর নির্ভরশীল)।

## স্থাপত্য

- `App/` Host App (SwiftUI: প্রিভিউ, Sticker Maker, Voice Input)। `CustomKeyboardExt/` কিবোর্ড (UIKit; `BanglaPhoneticEngine.swift` এখানেই, ~২৭KB)। `Shared/` দুটোরই (থিম, সেটিংস, AI, `AvroConverter`, `BanglaFuzzyMatcher`, `BanglishDictionary`, `DictionaryLoader`, `bangla_words.txt`)। `Scripts/` (`prepare_icon.sh`, `download_dict.sh` — দুটোই `project.yml`-এর `preGenCommand`; শব্দতালিকা আগে থেকে থাকলে ডাউনলোড বাদ)। XcodeGen (`project.yml`), নতুন ফাইল ফোল্ডারে রাখলেই যোগ। iOS 16, Swift 5.9; নির্মাণ: unsigned IPA।
- **কিবোর্ড ভিউ কন্ট্রোলার চার ফাইলে:** `KeyboardViewController.swift` (স্টেট, ভিউ, lifecycle, `setupUI`, `applyTheme`, `reloadSettings`, উচ্চতা), `KeyboardLayoutExt.swift` (কী-সারি, কী বানানো, callout, কী-টাচ, শিফট UI), `KeyboardTypingExt.swift` (টাইপিং, ডিলিট, ট্র্যাকপ্যাড, বাফার, অটো-শিফট), `KeyboardPanelExt.swift` (সাজেশন, প্যানেল, টোস্ট, ভয়েস, সব delegate)। সদস্য `private` নয়; stored property শুধু মূল ফাইলে; ফাইল ১৫KB পার হলে আবার ভাগ করুন।

## বর্তমান আচরণ (সত্যের উৎস)

- **শব্দ রূপান্তর (`AvroConverter.convertWord`):** (০) শুধু প্রথম অক্ষর বড় হাতের হলে অভিধান-অগ্রাধিকার (`Tumi` = তুমি; `priorityWords`) → (১) Banglish অভিধান + `loanExtras` (auto → অটো, mobile → মোবাইল) → (২) Avro ইঞ্জিন + `BanglaConjunctRules.fix`। **স্পেসে আর কিছু বদলানো হয় না** (`AvroConverter.autoCorrectEnabled = false`, পারিনি → পাণিনি বাগের পর)। চালু করলে শুধু কড়া ধ্বনি-মিল (`TightFuzzy`) কাজ করে, শব্দতালিকার "নিকটতম শব্দ" দিয়ে নয়।
- **সাজেশন বার:** প্রথম শব্দ = Avro ফল; তারপর `dictionarySuggestions` (Banglish/ইঞ্জিন প্রিফিক্স + `TightFuzzy`: সমান দৈর্ঘ্য, ৪–৬ অক্ষরে দূরত্ব ≤ ০.৫, ৩ বা কমে হুবহু + `Tumi` হলে ফোনেটিক বিকল্প টুমি) + শেখা শব্দ। শব্দতালিকার নিকটতম-শব্দ সাজেশনে আসে না। সাজেশনে ট্যাপ করলেই শব্দ বসে (`suggestionBarDidSelect`)।
- **`DictionaryLoader`:** `bangla_words.txt` (~১.৯৬MB) ব্যাকগ্রাউন্ডে লোড, NFC, `[UInt16]` স্ক্যালার, দৈর্ঘ্য-বাকেট; `contains`, `nearestWord` (দূরত্ব ১ দ্রুত পথ, একই প্রথম অক্ষর), `wordCount`।
- **শিফট:** বাংলা মোডে অটো-শিফট কখনো নয়, caps-lock বন্ধ; হাতে একবার চাপা Shift কাজ করে (ট ঠ ড ঢ ণ ষ)। `toggleLanguage()` বাংলায় ঢুকলে `.off`।
- **গ্লাস:** `view`/`inputView` স্বচ্ছ, সবার পেছনে `blurView` (`.systemThinMaterial`) + থিম রং ৪৫% tint; Toolbar/SuggestionBar-এর নিজস্ব ব্লার।
- **⚙️ প্যানেল (`SettingsPanel`):** থিম (Dark/Light/Neon), টগল: হ্যাপটিক, Sound, Number Row, Hide Emoji Button, Key Preview (লেআউট-টগলে সাথে সাথে রিলোড); Keyboard Height/Font Size স্লাইডার; GIPHY ও Gemini API Key (প্রতিটির Paste বাটন)। কিবোর্ডের ভেতরের টেক্সট ফিল্ডে সরাসরি টাইপ কাজ করে কি না যাচাই হয়নি — Paste ব্যবহার করুন।

## সম্পন্ন (সংক্ষিপ্ত, বিস্তারিত `PROJECT_NOTES.md`/`CHANGELOG.md`-এ)

সব থিম/সেটিংস/প্যানেল/ইমোজি/GIF/স্টিকার/ভয়েস ইনপুট; Avro কনভার্টার + যুক্তাক্ষর নিয়ম; বড় শব্দতালিকা; গ্লাস; বাংলায় শিফট নিয়ম; `KeyboardViewController` ভাগ; অটো-কারেক্ট বন্ধ + কড়া সাজেশন + Tumi + প্যানেলের নতুন টগল/Gemini ফিল্ড (৪ ডিসেম্বর ২০২৬); **Step 6 — পরবর্তী-শব্দ পূর্বাভাস** (৫ ডিসেম্বর ২০২৬, build ও ডিভাইসে যাচাইকৃত)।

## সর্বশেষ Step: ৬ — Next-word prediction (সম্পূর্ণ ও verified)

- **শেষ হওয়া:** `bn_bigrams.txt` (৮০,০০০ লাইন, `শব্দ১ শব্দ২ গণনা`) stream করে পড়া (৬৪KB টুকরো, RAM-এ পুরো ফাইল নয়) + ৩২-এন্ট্রির cache (6.1, `707ae14`); বাফার খালি হলে (স্পেসের পর) সাজেশন বারে ব্যাকগ্রাউন্ডে আনা ৩টি প্রেডিকশন (6.2, `0348000`); `Scripts/download_lang_data.sh` ও `project.yml` আগে থেকেই ঠিক ছিল, বদল লাগেনি (6.3)।
- **বদলানো ফাইল:** `Shared/BigramPredictor.swift` (নতুন), `Shared/AvroConverter.swift` (`getNextWordPredictions`), `CustomKeyboardExt/KeyboardTypingExt.swift` (`lastBanglaWordBeforeSpace`), `CustomKeyboardExt/KeyboardPanelExt.swift` (`showNextWordPredictions`)।
- **ডিজাইন:** শেষ শব্দ stored property-তে নয়, `documentContextBeforeInput` থেকে প্রতিবার বের হয়; `commitBuffer()` ও অটো-কারেক্ট অপরিবর্তিত। শুধু বাংলা মোড, `context == .standard`, কীবোর্ড প্যানেল খোলা থাকলে।
- **পরের micro-step:** বাকি ৫টি থিম `SettingsPanel`-এ (AMOLED, Pink, Blue, Forest, Sunset)।

## অযাচাই (ডিভাইস/build)

- Actions build সবুজ কি না (৪ ডিসেম্বরের শেষ push `4940c83`; আগেরগুলো ইউজার build সফল জানিয়েছেন)। সম্ভাব্য লাল জায়গা: `BanglishDictionary.allPairs()`, `BanglaFuzzyMatcher.normalize/distance`-এর প্রবেশাধিকার, `theme.background` টাইপ।
- মেমোরি: বড় শব্দতালিকা ১০–২০MB ধরা হয়েছে — ক্র্যাশ হলে শব্দ কমান। `bangla_words.txt` কিবোর্ড appex-এ আছে কি না (না থাকলে `project.yml`-এ resource)।
- পরীক্ষা: `parini` → পারিনি; `larini` সাজেশনে পারিনি; `likhle` → লিখলে; `mitar` → মিটার; `Tumi` → তুমি (সাজেশনে টুমি); ⚙️থেকে Number Row চালু করলে ১–০ সারি আসে; থিম বদলালে ব্লার থাকে; সব toolbar বাটন।
- অটো-কারেক্টের সময় ভুল শব্দ কিবোর্ডের "শেখা শব্দ"-এ জমা হয়ে থাকতে পারে (পাণিনি ইত্যাদি) — সাজেশনে দেখা গেলে রিসেট পদ্ধতি দরকার।

## বাকি (PENDING)

1. শেখা শব্দ রিসেট/ম্যানেজ (ভুল শেখা শব্দ মোছা)।
2. `SettingsPanel`: বাকি ৫টি থিম (AMOLED, Pink, Blue, Forest, Sunset)।
3. `BanglaPhoneticEngine.swift` (~২৭KB) ভাগ + `knownWord(for:)` যোগ (`AvroConverter.priorityWords` অনুলিপি তুলে দেওয়ার জন্য)।
4. ফিচার ব্যাকলগ: ইউজারের বাছাইকৃত তালিকা (নিচে)।

## ফিচার ব্যাকলগ (ইউজার বাছাই করে বলবেন)

শব্দ সম্পূর্ণ (প্রিফিক্স) বড় তালিকা থেকে; শেখা শব্দ ম্যানেজ; সাজেশনে ইমোজি; অটো-কারেক্ট টগল (ডিফল্ট বন্ধ); Avro বিশেষ চিহ্ন (ঁ ঃ ৎ হসন্ত) শর্টকাট/লং-প্রেস; বাংলা সংখ্যা (০–৯); লাইভ কমপোজিং; Probhat/Jatiyo লেআউট; কাস্টম রং পিকার; স্নিপেট/টেক্সট শর্টকাট; AI মোড (ব্যাকরণ ঠিক/অনুবাদ); সেটিংস ব্যাকআপ/রিস্টোর; ডায়াগনস্টিক প্যানেল; এক-হাত মোড।
