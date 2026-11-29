# Sweetkey — প্রজেক্ট নোট (কতদূর কাজ হয়েছে)

শেষ আপডেট: ২৯ নভেম্বর ২০২৬

## স্থাপত্য (তিনটি অংশ)

| ফোল্ডার | কোন target-এ যায় | কাজ |
|---|---|---|
| `App/` | Host App (SwiftUI) | Settings UI, Sticker Maker, Voice Input |
| `CustomKeyboardExt/` | Keyboard Extension (UIKit) | কিবোর্ড, Avro ইঞ্জিন, প্যানেল |
| `Shared/` | দুটোরই | থিম, সেটিংস, AI, Voice স্টোর |

সব শেয়ার্ড ডেটা App Group `group.com.sweet.customkeyboard`-এ থাকে। **সেটিংসের একমাত্র উৎস: `Shared/KeyboardSettings.swift`** (নতুন key লিখতে হলে প্রথমে এখানে `Key` ও `Default` যোগ করুন)।

## ধাপের অগ্রগতি

- [x] **ধাপ ১:** Avro ফোনেটিক ইঞ্জিন (`BanglaPhoneticEngine.swift`) — স্বর/ব্যঞ্জন/যুক্তাক্ষর/হসন্ত/রেফ + অভিধান
- [x] **অ্যাডভান্সড Settings মেনু (Host App):** থিম পিকার (৮টি), উচ্চতা স্লাইডার (৮০–১২০%), টগল, ডিকশনারি/পিন, API key, ডায়াগনস্টিক
- [x] **সেটিংস → কিবোর্ড সংযোগ:** সব সেটিং `KeyboardViewController`-এ প্রয়োগ হয় (নিচে তালিকা)
- [x] **বাগ ফিক্স:** ThemeManager `.amoled` নেই, `SharedVoiceStore.swift`-এ AIService-এর কপি ছিল, SuggestionBar-এর অনুপস্থিত `suggestionBackground`, ক্লিপবোর্ডে ছাঁটা টেক্সট insert, সাউন্ড হ্যাপটিকের অধীনে, Sticker/GIF প্যানেলে FlowLayout delegate নেই, সেটিংসের key মিল নেই
- [ ] আরও ধাপ: সবার আগে ইউজার নতুন ধাপ দিলে এখানে যোগ হবে (বাকি ধাপগুলো এখনো জানা নেই)

## সেটিংস → কিবোর্ড ম্যাপ

| সেটিং (key) | কোথায় প্রয়োগ হয় |
|---|---|
| `selectedTheme` | `reloadSettings()` → `applyTheme()` |
| `kb.heightScale` | `rowHeight` → `updateHeight()` (view.heightAnchor, priority 999) |
| `kb.showNumberRow` | `letterRows()`-এ ১–০ সারি যোগ |
| `kb.hideEmojiButton` | টুলবারের 😀 + সারি ৪-এর emoji কী লুকায় |
| `kb.quickBackspace` | `deleteDown()` → ধরে রাখলে `deleteWordBackward()` |
| `kb.longPressDelay` | `startLongPress()` টাইমার |
| `kb.showKeyPreview` / `kb.hidePopupKeys` | `showCallout()` ও কীর ছোট হিন্ট-অক্ষর |
| `kb.autoCapitalization` | `updateAutoShift()` (শুধু English মোড) |
| `haptics` / `sound` | `HapticManager` (এখন স্বাধীনভাবে) |
| `ai.geminiAPIKey` / `ai.geminiModel` | `AIService` |
| `gif.giphyAPIKey` | `GIFPanel` |
| `pinnedTexts` | ক্লিপবোর্ড বারে সবার আগে (📌) |

## জানা সীমাবদ্ধতা / অপরীক্ষিত অংশ

- কোড লেখার সময় Swift compiler ছিল না; প্রথম বিল্ডের GitHub Actions লগ দেখে তুল ঠিক করতে হবে।
- কিবোর্ড থেকে হোস্ট অ্যাপ খোলা (⚙️ / 🎙️) iOS ভার্সনের ওপর নির্ভরশীল, না খুললে অ্যাপ নিজে খুলতে হবে।
- সাইডলোড (ESign/Feather) করা IPA-তে App Group বাদ পড়লে সেটিংস কিবোর্ডে পৌঁছাবে না; Settings > ডায়াগনস্টিক অংশে দেখা যায়।
- Tenor API বন্ধ (৩০ জুন ২০২৬), তাই GIF এখন GIPHY; GIF/স্টিকার কপি-পেস্ট পদ্ধতিতে যায় (Full Access লাগবে)।
- Quick Backspace বাংলা অক্ষরে কখনো কখনো একটু কম/বেশি মুছতে পারে (iOS কোন ক্লাস্টার একসাথে মোছে তার ওপর নির্ভর)।
- বাংলায় টাইপ করা শব্দ স্পেস/সাজেশন চাপার আগ পর্যন্ত সাজেশন বারে থাকে (বাফার পদ্ধতি), টেক্সট বক্সে নয়।
