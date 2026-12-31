# Sweetkey — বর্তমান অবস্থার অডিট (Audit)

তারিখ: ২৬ ডিসেম্বর ২০২৬ (রিপো clone অবস্থা)
উৎস: `PROJECT_STATUS.md`, `PROJECT_NOTES.md`, `git log` (single commit `c7f63fd`)

## ১. প্রজেক্টের সংক্ষিপ্ত পরিচয়
- iOS কাস্টম কিবোর্ড (SwiftUI Host App + UIKit Keyboard Extension)।
- লক্ষ্য: বাংলা টাইপ সহজ করা — Gboard/iPhone ডিফল্টের মতো ফোনেটিক টাইপিং, সাজেশন, অটো-কারেক্ট।
- প্ল্যাটফর্ম: iOS 16, Swift 5.9, XcodeGen (`project.yml`)।
- বিল্ড: GitHub Actions `build_ipa.yml` (শুধু `workflow_dispatch`, push-এ অটো-বিল্ড নেই)।

## ২. স্থাপত্য (Architecture)
- `App/` — Host App (SwiftUI)।
- `CustomKeyboardExt/` — কিবোর্ড (UIKit): `KeyboardViewController`, `KeyboardLayoutExt`, `KeyboardTypingExt`, `KeyboardPanelExt`, `BanglaPhoneticEngine`, `BanglaScriptLayout`, `EnglishAssist`, `AIActions`, `LearnedWordsManager`, `SettingsPanel`, `ThemeChipPicker`, `BanglaDigits`, `KeyStyleControls` ইত্যাদি।
- `Shared/` — দুই target-ই ব্যবহার করে: `AvroConverter`, `BanglishDictionary`, `BanglishSkeletonIndex`, `DictionaryLoader`, `BanglaFuzzyMatcher`, `BigramPredictor`, `AIService`, `KeyboardTheme`, `ThemeManager`, `KeyboardSettings`, `KeyStyleSettings`, `LearnedWordsStore`, `SharedVoiceStore`, `bangla_words.txt` (~2MB), `banglish_dict.txt` (~3.8MB, Google Dakshina), `bn_bigrams.txt`।
- App Group কাজ করে না → সব সেটিংস `UserDefaults.standard`-এ, টগল কিবোর্ডের ⚙️ `SettingsPanel`-এ।
- এক্সটেনশন মেমোরি সীমা ~60MB; AI4Bharat IndicXlit (~45MB) ঢোকে না।

## ৩. বর্তমান কার্যক্ষমতা (কী আছে)
- ভাষা টগল (English/Bangla), শেষ ভাষা মনে রাখা।
- ফোনেটিক (Banglish → Bangla) কনভার্জন: `AvroConverter.convert` ক্রম — শেখা ম্যাপিং → Tumi-অগ্রাধিকার → `BanglishDictionary.lookup` (হাতে-লেখা table + Dakshina) → loanExtras → Avro ইঞ্জিন + যুক্তাক্ষর।
- সাজেশন বার (Bangla): কনভার্ট ফল + `dictionarySuggestions` (Banglish প্রিফিক্স, TightFuzzy, `DictionaryLoader.phoneticSuggestions`, completions) + শেখা শব্দ; ট্যাপে `commitSuggestion` ম্যাপিং শেখে।
- `BanglishSkeletonIndex` (Step 2.1): mmap-ভিত্তিক কঙ্কাল-hash ইন্ডেক্স, প্রার্থী = কঙ্কাল-দূরত্ব ≤ 1, র‍্যাংক = ওজনযুক্ত দূরত্ব − 0.3·log10(1+freq)।
- স্কেলেটন সাজেশন (Step 2.2): ব্যাকগ্রাউন্ডে `ranked`, ফল ফিরলে ২য় স্লটে ওঠে, বাফার বদলে বাতিল।
- অটো-কারেক্ট টগল (Step 2.3/2.4): Avro-ফলের পর `autoCorrected` → `skeletonCorrected` (শর্তসাপেক্ষ: ≥4 ইংরেজি অক্ষর, মাঝখানে ইচ্ছাকৃত বড় হাতের নেই, চেনা শব্দ নয়, স্কোর < 0.45 ও ≥0.3 এগিয়ে)।
- সাজেশন ১ম স্লটে অটো-কারেক্ট ফল (Step 2.4)।
- English সাজেশন/অটো-কারেক্ট (Step 3): `UITextChecker` en_US, undo সমর্থন।
- AI (Step 4): Gemini দিয়ে "English অনুবাদ"/"Polish" চিপ।
- বাংলা অঙ্ক টগল, ১০ প্রিসেট থিম + custom, KeyStyle স্লাইডার।
- শিফট: বাংলায় অটো-শিফট নেই, হাতে Shift (ট ঠ ড ঢ ণ ষ)।
- বাংলা ভয়েস (`convertText`) — autoCorrect false, অপরিবর্তিত।

## ৪. সম্পন্ন / পেন্ডিং অবস্থা
- Build সবুজ (Step 2.1 `7b904fe`)।
- ডিভাইস টেস্ট পেন্ডিং (PROJECT_STATUS-এ `[pending device test]`):
  - 2.2 `1cddb73` (স্কেলেটন সাজেশন)
  - 2.3 `2047ef3` (অটো-কারেক্ট টগল)
  - 2.4 `dcac824` (১ম স্লটে অটো-কারেক্ট ফল)
  - CI ম্যানুয়াল-ট্রিগার + অটো বিল্ড নম্বর `3af1cbc`, `b8f20b3`
- ৮ ডিসেম্বরের ডিভাইস টেস্টে নিশ্চিত: `tyap`→ট্যাপ, `karekT`→কারেক্ট, `kibord`→কিবোর্ড সঠিক (Dakshina বসার পর)।

## ৫. মূল সমস্যা (ইউজারের অভিযোগ)
- "সহজ তো দূরের কথা, টাইপিং আরও কঠিন হয়ে গেছে।"
- একদম সঠিক বানান না লিখলে বাংলা আসে না; বানান ভুল হয়; নানান সমস্যা।
- আসল সমস্যা = **ভুল/এলোমেলো Banglish বানানে সহনশীলতা (fuzzy/noisy input)** ও সামগ্রিক অটো-কারেক্ট মান।
- লক্ষ্য: `karekt`, `karkt`, `kartekt` → কারেক্ট; case-insensitive; যে শব্দই লিখুন, একটা নির্দিষ্ট শব্দ নয়।

## ৬. নির্বাচিত পদ্ধতি (সিদ্ধান্ত, ৮ ডিসেম্বর ২০২৬)
- SymSpell-ধাঁচের edit-distance, "ধ্বনি-কঙ্কাল" (স্বরবর্ণ বাদ + সমধ্বনি এক) কী-এর ওপর, `banglish_dict.txt` (Dakshina) + frequency।
- বাদ: OpenBangla `riti` (Avro-ভিত্তিক, Rust, ভুল বানান সমাধান করে না); AI4Bharat IndicXlit (~45MB, মেমোরি সীমায় ঢোকে না, iOS runtime নেই) — ভবিষ্যতে অনলাইন/Gemini fallback।
- নীতি: নিজে লজিক না বানিয়ে তৈরি ওপেন-সোর্স/অনলাইন রিসোর্স কপি-ডাউনলোড করে মার্জ; Avro ইঞ্জিন বাদ/অবনমিত করা যাবে।

## ৭. পরবর্তী পদক্ষেপ (প্রস্তাবিত)
1. পেন্ডিং ২.২/২.3/২.4 ডিভাইস টেস্ট করে ফলাফল নোট করা (একসাথে ২–৩টি পরিবর্তন টেস্ট)।
2. Fuzzy/noisy input সহনশীলতা বাড়ানো: SymSpell-ধাঁচের edit-distance ইন্ডেক্স (`BanglishSkeletonIndex`-এর ওপর) + frequency র‍্যাংক; কঙ্কাল-দূরত্ব ≤ 1 থেকে ≤ 2 বা ওজনযুক্ত দূরত্ব বাড়ানো পরীক্ষা।
3. Case-insensitive বানান (karekT → কারেক্ট) নিশ্চিত করা — ইনপুট নরমালাইজ।
4. ডেটা সম্প্রসারণ: Dakshina লেক্সিকন থেকে আরও এন্ট্রি; frequency কলাম যাচাই।
5. মেমোরি/পারফরম্যান্স মাপা (ইন্ডেক্স ~5–6MB আনুমানিক)।
6. ভয়েস/অটো-কারেক্ট ইন্টারঅ্যাকশন যাচাই।

## ৮. কাজের নিয়ম (মনে রাখতে হবে)
- উত্তর বাংলায় (প্রযুক্তি-শব্দ ইংরেজি); চ্যাটে পুরো ফাইল/লম্বা কোড নয়, শুধু diff।
- Auto-approval: diff নিরাপদ ও লক্ষ্য পূরণ করলে সরাসরি `main`-এ commit; অনিশ্চিত হলে আগে জিজ্ঞেস।
- Batch build: ২–৩টি ছোট/নিরাপদ পরিবর্তন জমিয়ে একসাথে টেস্ট; প্রতি commit-এ ডিভাইস-টেস্টের তাগাদা নয়।
- CI ম্যানুয়াল-ট্রিগার (`workflow_dispatch`); commit করলেই বিল্ড চলে না, ইউজার ট্রিগার করবেন।
- Sandbox-এ Swift compiler নেই; যাচাই = GitHub Actions build + ডিভাইস টেস্ট।

## ৯. সীমাবদ্ধতা / ঝুঁকি
- এক্সটেনশন মেমোরি ~60MB — ভারী মডেল ঢোকে না।
- App Group কাজ করে না — হোস্ট অ্যাপ ও কিবোর্ড আলাদা স্টোরেজ।
- কোডে এখনো বেশিরভাগ অটো-কারেক্ট ডিফল্ট বন্ধ — ইউজার অভিজ্ঞতা এখনো পুরোপুরি যাচাই হয়নি।
- ডিভাইস টেস্ট পেন্ডিং থাকায় বাস্তব পারফরম্যান্স/মেমোরি অজানা।
