import SwiftUI

struct ContentView: View {

    // MARK: - থিম ও ফিডব্যাক
    @AppStorage(KeyboardSettings.Key.selectedTheme.rawValue, store: KeyboardSettings.defaults)
    private var selectedTheme: String = KeyboardSettings.Default.theme
    @AppStorage(KeyboardSettings.Key.haptics.rawValue, store: KeyboardSettings.defaults)
    private var haptics: Bool = KeyboardSettings.Default.haptics
    @AppStorage(KeyboardSettings.Key.sound.rawValue, store: KeyboardSettings.defaults)
    private var sound: Bool = KeyboardSettings.Default.sound

    // MARK: - লেআউট
    @AppStorage(KeyboardSettings.Key.heightScale.rawValue, store: KeyboardSettings.defaults)
    private var heightScale: Double = KeyboardSettings.Default.heightScale
    @AppStorage(KeyboardSettings.Key.showNumberRow.rawValue, store: KeyboardSettings.defaults)
    private var showNumberRow: Bool = KeyboardSettings.Default.showNumberRow
    @AppStorage(KeyboardSettings.Key.hideEmojiButton.rawValue, store: KeyboardSettings.defaults)
    private var hideEmojiButton: Bool = KeyboardSettings.Default.hideEmojiButton

    // MARK: - টাইপিং
    @AppStorage(KeyboardSettings.Key.autoCapitalization.rawValue, store: KeyboardSettings.defaults)
    private var autoCapitalization: Bool = KeyboardSettings.Default.autoCapitalization
    @AppStorage(KeyboardSettings.Key.quickBackspace.rawValue, store: KeyboardSettings.defaults)
    private var quickBackspace: Bool = KeyboardSettings.Default.quickBackspace
    @AppStorage(KeyboardSettings.Key.longPressDelay.rawValue, store: KeyboardSettings.defaults)
    private var longPressDelay: Double = KeyboardSettings.Default.longPressDelay
    @AppStorage(KeyboardSettings.Key.showKeyPreview.rawValue, store: KeyboardSettings.defaults)
    private var showKeyPreview: Bool = KeyboardSettings.Default.showKeyPreview
    @AppStorage(KeyboardSettings.Key.hidePopupKeys.rawValue, store: KeyboardSettings.defaults)
    private var hidePopupKeys: Bool = KeyboardSettings.Default.hidePopupKeys

    // MARK: - AI ও GIF
    @AppStorage(KeyboardSettings.Key.geminiAPIKey.rawValue, store: KeyboardSettings.defaults)
    private var geminiKey: String = ""
    @AppStorage(KeyboardSettings.Key.geminiModel.rawValue, store: KeyboardSettings.defaults)
    private var geminiModel: String = KeyboardSettings.Default.geminiModel
    @AppStorage(KeyboardSettings.Key.giphyAPIKey.rawValue, store: KeyboardSettings.defaults)
    private var giphyKey: String = ""

    // MARK: - অবস্থা
    @State private var showResetConfirm = false
    @State private var showVoice = false
    @State private var groupAvailable = KeyboardSettings.appGroupAvailable
    @State private var lastKeyboardSeen: Date? = KeyboardSettings.lastHeartbeat
    @State private var learnedCount = 0
    @State private var pinnedCount = 0

    var body: some View {
        NavigationStack {
            Form {
                setupSection
                appearanceSection
                layoutSection
                typingSection
                feedbackSection
                dictionarySection
                aiSection
                toolsSection
                diagnosticsSection
                resetSection
            }
            .navigationTitle("Sweetkey Settings")
            .onAppear { refreshStatus() }
            .sheet(isPresented: $showVoice) { VoiceInputView() }
            .confirmationDialog("সব সেটিংস ডিফল্টে ফেরাবেন?", isPresented: $showResetConfirm, titleVisibility: .visible) {
                Button("ডিফল্টে ফেরান", role: .destructive) {
                    KeyboardSettings.resetToDefaults()
                }
                Button("বাতিল", role: .cancel) { }
            } message: {
                Text("থিম, উচ্চতা, টগল ও ফিডব্যাক ডিফল্ট হবে। API key, পিন করা টেক্সট ও শেখা শব্দ থাকবে।")
            }
        }
    }

    // MARK: - সেকশন ১: সেটআপ

    private var setupSection: some View {
        Section {
            Text("Settings > General > Keyboard > Keyboards > Add New Keyboard > Sweetkey")
            Text("Settings > General > Keyboard > Keyboards > Sweetkey > Allow Full Access চালু করুন")
                .foregroundColor(.red)
        } header: {
            Text("কিবোর্ড সেটআপ")
        } footer: {
            Text("Full Access ছাড়া হ্যাপটিক, AI, GIF, ক্লিপবোর্ড ও স্টিকার কপি কাজ করে না।")
        }
    }

    // MARK: - সেকশন ২: থিম

    private var appearanceSection: some View {
        Section {
            NavigationLink {
                ThemePickerView()
            } label: {
                HStack {
                    Text("থিম নির্বাচন করুন")
                    Spacer()
                    Text(KeyboardTheme.theme(forID: selectedTheme).displayName)
                        .foregroundColor(.secondary)
                }
            }
        } header: {
            Text("🎨 থিম")
        }
    }

    // MARK: - সেকশন ৩: লেআউট

    private var layoutSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("কিবোর্ডের উচ্চতা")
                    Spacer()
                    Text("\(Int((heightScale * 100).rounded()))%")
                        .foregroundColor(.secondary)
                }
                Slider(value: $heightScale, in: 0.8...1.2, step: 0.01)
                HStack {
                    Text("80%")
                    Spacer()
                    Button("১০০%") { heightScale = 1.0 }
                        .buttonStyle(.borderless)
                    Spacer()
                    Text("120%")
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }
            Toggle("নাম্বার রো দেখান (১-০)", isOn: $showNumberRow)
            Toggle("ইমোজি বাটন লুকান", isOn: $hideEmojiButton)
        } header: {
            Text("📐 লেআউট")
        } footer: {
            Text("পরিবর্তন কিবোর্ড পরেরবার খুললে (বা অ্যাপ বদলালে) প্রয়োগ হয়।")
        }
    }

    // MARK: - সেকশন ৪: টাইপিং

    private var typingSection: some View {
        Section {
            Toggle("অটো ক্যাপিটালাইজেশন (English)", isOn: $autoCapitalization)
            Toggle("কুইক ব্যাকস্পেস", isOn: $quickBackspace)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("কী লং-প্রেস ডিলে")
                    Spacer()
                    Text(String(format: "%.2f সে.", longPressDelay))
                        .foregroundColor(.secondary)
                }
                Slider(value: $longPressDelay, in: 0.15...1.0, step: 0.05)
            }
            Toggle("কী প্রিভিউ দেখান", isOn: $showKeyPreview)
            Toggle("পপআপ কী লুকান", isOn: $hidePopupKeys)
        } header: {
            Text("⌨️ টাইপিং")
        } footer: {
            Text("কুইক ব্যাকস্পেস: ⌫ চেপে ধরলে এক শব্দ করে মোছে (বন্ধ থাকলে এক অক্ষর করে)। লং-প্রেস: কী চেপে ধরলে তার ছোট হিন্ট-অক্ষর (যেমন q চেপে ধরলে ১) বসে। \"পপআপ কী লুকান\" চালু থাকলে কী প্রিভিউ ও হিন্ট-অক্ষর কিছুই দেখায় না।")
        }
    }

    // MARK: - সেকশন ৫: ফিডব্যাক

    private var feedbackSection: some View {
        Section {
            Toggle("হ্যাপটিক ফিডব্যাক চালু", isOn: $haptics)
            Toggle("কিপ্রেস সাউন্ড", isOn: $sound)
        } header: {
            Text("⚙️ ফিডব্যাক")
        }
    }

    // MARK: - সেকশন ৬: ডিকশনারি ও পিন

    private var dictionarySection: some View {
        Section {
            NavigationLink {
                DictionaryManagerView()
            } label: {
                HStack {
                    Label("শেখা শব্দ ও পিন করা টেক্সট", systemImage: "book.closed")
                    Spacer()
                    Text("\(learnedCount) শব্দ · \(pinnedCount) পিন")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        } header: {
            Text("📖 ডিকশনারি")
        }
    }

    // MARK: - সেকশন ৭: AI ও GIF

    private var aiSection: some View {
        Section {
            SecureField("Gemini API Key", text: $geminiKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
            TextField("Gemini মডেল", text: $geminiModel)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
            Link("Gemini API Key নিন (Google AI Studio)", destination: URL(string: "https://aistudio.google.com/apikey")!)
            SecureField("GIPHY API Key", text: $giphyKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
            Link("GIPHY API Key নিন (developers.giphy.com)", destination: URL(string: "https://developers.giphy.com/")!)
        } header: {
            Text("✨ AI ও GIF কী")
        } footer: {
            Text("মডেলের ডিফল্ট gemini-flash-latest (সবসময় সর্বশেষ Flash)। Google Tenor API ৩০ জুন ২০২৬-এ বন্ধ হয়ে গেছে, তাই GIF এখন GIPHY দিয়ে চলে। key গুলো শুধু এই ফোনের App Group-এ থাকে, GitHub-এ যায় না।")
        }
    }

    // MARK: - সেকশন ৮: টুলস

    private var toolsSection: some View {
        Section {
            NavigationLink("Sticker Maker 🏷️") {
                StickerMakerView()
            }
            Button("Voice Input 🎙️") {
                showVoice = true
            }
        } header: {
            Text("✨ অ্যাডভান্সড টুলস")
        }
    }

    // MARK: - সেকশন ৯: ডায়াগনস্টিক

    private var diagnosticsSection: some View {
        Section {
            HStack {
                Text("App Group")
                Spacer()
                Text(groupAvailable ? "✅ সচল" : "⚠️ পাওয়া যায়নি")
                    .foregroundColor(groupAvailable ? Color.green : Color.red)
            }
            HStack {
                Text("কিবোর্ড শেষবার সংযুক্ত")
                Spacer()
                Text(lastSeenText)
                    .foregroundColor(.secondary)
            }
            Button("আবার যাচাই করুন") { refreshStatus() }
        } header: {
            Text("🩺 ডায়াগনস্টিক")
        } footer: {
            Text("\"কিবোর্ড শেষবার সংযুক্ত\" ফাঁকা থাকলে সেটিংস কিবোর্ডে পৌঁছাচ্ছে না: IPA সাইন করার সময় App Group (group.com.sweet.customkeyboard) বাদ পড়ছে কি না দেখুন। কিবোর্ড একবার খুলে এখানে ফিরে \"আবার যাচাই করুন\" চাপুন।")
        }
    }

    private var lastSeenText: String {
        guard let date = lastKeyboardSeen else { return "এখনো না" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    // MARK: - সেকশন ১০: রিসেট

    private var resetSection: some View {
        Section {
            Button("সব সেটিংস ডিফল্টে ফেরান", role: .destructive) {
                showResetConfirm = true
            }
        }
    }

    // MARK: - সহায়ক

    private func refreshStatus() {
        groupAvailable = KeyboardSettings.appGroupAvailable
        lastKeyboardSeen = KeyboardSettings.lastHeartbeat
        let stored = LearnedWordsStore.load()
        learnedCount = stored.bangla.count + stored.english.count
        pinnedCount = KeyboardSettings.pinnedTexts.count
    }
}
