import SwiftUI

struct ContentView: View {

    @Environment(\.scenePhase) private var scenePhase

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
    @State private var learnedCount = 0
    @State private var pinnedCount = 0
    @State private var testText = ""

    private let purple = Color(red: 0.58, green: 0.31, blue: 0.96)
    private let pink = Color(red: 1.0, green: 0.36, blue: 0.55)
    private let blue = Color(red: 0.24, green: 0.46, blue: 1.0)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    heroHeader
                    infoBanner
                    setupCard
                    testCard
                    appearanceCard
                    layoutCard
                    typingCard
                    feedbackCard
                    dictionaryCard
                    aiCard
                    toolsCard
                    resetButton
                    footerNote
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Sweetkey")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                refreshStatus()
                KeyboardSettings.publishSyncIfChanged()
            }
            .onChange(of: KeyboardSettings.settingsSignature) { _ in
                KeyboardSettings.publishSyncIfChanged()
            }
            .onChange(of: scenePhase) { _ in
                if scenePhase != .active { KeyboardSettings.publishSyncIfChanged() }
            }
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
        .tint(purple)
    }

    // MARK: - হিরো হেডার

    private var heroHeader: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [pink, purple, blue], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle()
                .fill(Color.white.opacity(0.14))
                .frame(width: 190, height: 190)
                .offset(x: 200, y: -70)
            Circle()
                .fill(Color.white.opacity(0.10))
                .frame(width: 120, height: 120)
                .offset(x: -40, y: 120)
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    Image(systemName: "keyboard.fill")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(purple)
                        .frame(width: 60, height: 60)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sweetkey")
                            .font(.system(size: 30, weight: .heavy, design: .rounded))
                            .foregroundColor(Color.white)
                        Text("স্মার্ট বাংলা ফোনেটিক কিবোর্ড")
                            .font(.subheadline)
                            .foregroundColor(Color.white.opacity(0.92))
                    }
                }
                HStack(spacing: 8) {
                    heroChip("Avro Phonetic", icon: "textformat.abc")
                    heroChip("AI", icon: "sparkles")
                    heroChip("GIF", icon: "photo.on.rectangle")
                }
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: purple.opacity(0.35), radius: 14, x: 0, y: 8)
    }

    private func heroChip(_ text: String, icon: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.caption2)
            Text(text).font(.caption.weight(.semibold))
        }
        .foregroundColor(Color.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.22))
        .clipShape(Capsule())
    }

    // MARK: - তথ্য ব্যানার

    private var infoBanner: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "info.circle.fill")
                .font(.title3)
                .foregroundColor(Color.orange)
            Text("এই অ্যাপে সেটিংস বদলালে কিবোর্ড পরেরবার খোলার সময় (Full Access চালু থাকলে) নিজে থেকেই তা নিয়ে নেয়। শুধু বদলানো সেটিংসই যায়; API key যায় না। Full Access বন্ধ থাকলে কিবোর্ডের ভেতরের ⚙️ বাটন ব্যবহার করুন।")
                .font(.footnote)
                .foregroundColor(Color.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.14))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - সেটআপ

    private var setupCard: some View {
        SectionCard(title: "কিবোর্ড সেটআপ", footer: "Full Access ছাড়া হ্যাপটিক, AI, GIF, ক্লিপবোর্ড ও স্টিকার কপি কাজ করে না।") {
            StepRow(number: 1, color: blue, title: "Keyboard যোগ করুন", detail: "Settings > General > Keyboard > Keyboards > Add New Keyboard > Sweetkey")
            Divider()
            StepRow(number: 2, color: pink, title: "Full Access চালু করুন", detail: "Settings > General > Keyboard > Keyboards > Sweetkey > Allow Full Access")
            Button {
                openSystemSettings()
            } label: {
                Label("Settings খুলুন", systemImage: "gearshape.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .foregroundColor(Color.white)
                    .background(LinearGradient(colors: [purple, blue], startPoint: .leading, endPoint: .trailing))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - লাইভ টেস্ট

    private var testCard: some View {
        SectionCard(title: "কিবোর্ড পরীক্ষা", footer: "কিবোর্ড যোগ করার পর 🌐 চেপে Sweetkey বেছে এখানে টাইপ করে দেখুন।") {
            HStack(alignment: .top, spacing: 12) {
                IconBadge(systemName: "pencil.and.outline", color: Color.teal)
                TextField("এখানে চেপে টাইপ করুন…", text: $testText, axis: .vertical)
                    .lineLimit(2...5)
            }
            .padding(12)
            .background(Color(.tertiarySystemFill))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    // MARK: - থিম

    private var appearanceCard: some View {
        SectionCard(title: "থিম") {
            NavigationLink {
                ThemePickerView()
            } label: {
                HStack(spacing: 12) {
                    IconBadge(systemName: "paintpalette.fill", color: pink)
                    Text("থিম নির্বাচন করুন")
                        .foregroundColor(Color.primary)
                    Spacer()
                    Text(KeyboardTheme.theme(forID: selectedTheme).displayName)
                        .foregroundColor(Color.secondary)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(Color(.tertiaryLabel))
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - লেআউট

    private var layoutCard: some View {
        SectionCard(title: "লেআউট", footer: "পরিবর্তন কিবোর্ড পরেরবার খুললে (বা অ্যাপ বদলালে) প্রয়োগ হয়।") {
            SliderRow(icon: "arrow.up.and.down.square.fill", color: blue, title: "কিবোর্ডের উচ্চতা",
                      valueText: "\(Int((heightScale * 100).rounded()))%",
                      value: $heightScale, range: 0.8...1.2, step: 0.01)
            HStack {
                Text("80%")
                Spacer()
                Button("১০০%") { heightScale = 1.0 }
                    .buttonStyle(.borderless)
                Spacer()
                Text("120%")
            }
            .font(.caption)
            .foregroundColor(Color.secondary)
            Divider()
            ToggleRow(icon: "number.square.fill", color: Color.indigo, title: "নাম্বার রো দেখান (১-০)", isOn: $showNumberRow)
            Divider()
            ToggleRow(icon: "face.smiling.fill", color: Color.yellow, title: "ইমোজি বাটন লুকান", isOn: $hideEmojiButton)
        }
    }

    // MARK: - টাইপিং

    private var typingCard: some View {
        SectionCard(title: "টাইপিং", footer: "কুইক ব্যাকস্পেস: ⌫ চেপে ধরলে এক শব্দ করে মোছে (বন্ধ থাকলে এক অক্ষর করে)। লং-প্রেস: কী চেপে ধরলে তার ছোট হিন্ট-অক্ষর (যেমন q চেপে ধরলে ১) বসে। \"পপআপ কী লুকান\" চালু থাকলে কী প্রিভিউ ও হিন্ট-অক্ষর কিছুই দেখায় না।") {
            ToggleRow(icon: "textformat.size", color: Color.green, title: "অটো ক্যাপিটালাইজেশন (English)", isOn: $autoCapitalization)
            Divider()
            ToggleRow(icon: "delete.left.fill", color: Color.red, title: "কুইক ব্যাকস্পেস", isOn: $quickBackspace)
            Divider()
            SliderRow(icon: "hand.tap.fill", color: Color.orange, title: "কী লং-প্রেস ডিলে",
                      valueText: String(format: "%.2f সে.", longPressDelay),
                      value: $longPressDelay, range: 0.15...1.0, step: 0.05)
            Divider()
            ToggleRow(icon: "eye.fill", color: Color.cyan, title: "কী প্রিভিউ দেখান", isOn: $showKeyPreview)
            Divider()
            ToggleRow(icon: "eye.slash.fill", color: Color.gray, title: "পপআপ কী লুকান", isOn: $hidePopupKeys)
        }
    }

    // MARK: - ফিডব্যাক

    private var feedbackCard: some View {
        SectionCard(title: "ফিডব্যাক") {
            ToggleRow(icon: "waveform", color: pink, title: "হ্যাপটিক ফিডব্যাক চালু", isOn: $haptics)
            Divider()
            ToggleRow(icon: "speaker.wave.2.fill", color: purple, title: "কিপ্রেস সাউন্ড", isOn: $sound)
        }
    }

    // MARK: - ডিকশনারি

    private var dictionaryCard: some View {
        SectionCard(title: "ডিকশনারি") {
            NavigationLink {
                DictionaryManagerView()
            } label: {
                HStack(spacing: 12) {
                    IconBadge(systemName: "book.closed.fill", color: Color.brown)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("শেখা শব্দ ও পিন করা টেক্সট")
                            .foregroundColor(Color.primary)
                        Text("\(learnedCount) শব্দ · \(pinnedCount) পিন")
                            .font(.caption)
                            .foregroundColor(Color.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(Color(.tertiaryLabel))
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - AI ও GIF

    private var aiCard: some View {
        SectionCard(title: "AI ও GIF কী", footer: "মডেলের ডিফল্ট gemini-flash-latest (সবসময় সর্বশেষ Flash)। Google Tenor API ৩০ জুন ২০২৬-এ বন্ধ হয়ে গেছে, তাই GIF এখন GIPHY দিয়ে চলে। এই অ্যাপের key Voice Input-এর AI ঠিক করায় ব্যবহার হয়; কিবোর্ডের ভেতরের AI/GIF-এর key কিবোর্ডের ⚙️ প্যানেলে আলাদা দিতে হবে।") {
            KeyFieldRow(icon: "sparkles", color: purple, placeholder: "Gemini API Key", isSecure: true, text: $geminiKey)
            KeyFieldRow(icon: "cpu.fill", color: blue, placeholder: "Gemini মডেল", isSecure: false, text: $geminiModel)
            Link(destination: URL(string: "https://aistudio.google.com/apikey")!) {
                LinkLabel(text: "Gemini API Key নিন (Google AI Studio)")
            }
            Divider()
            KeyFieldRow(icon: "photo.stack.fill", color: pink, placeholder: "GIPHY API Key", isSecure: true, text: $giphyKey)
            Link(destination: URL(string: "https://developers.giphy.com/")!) {
                LinkLabel(text: "GIPHY API Key নিন (developers.giphy.com)")
            }
        }
    }

    // MARK: - টুলস

    private var toolsCard: some View {
        SectionCard(title: "অ্যাডভান্সড টুলস") {
            NavigationLink {
                StickerMakerView()
            } label: {
                HStack(spacing: 12) {
                    IconBadge(systemName: "face.dashed.fill", color: Color.orange)
                    Text("Sticker Maker")
                        .foregroundColor(Color.primary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(Color(.tertiaryLabel))
                }
            }
            .buttonStyle(.plain)
            Divider()
            Button {
                showVoice = true
            } label: {
                HStack(spacing: 12) {
                    IconBadge(systemName: "mic.fill", color: Color.red)
                    Text("Voice Input")
                        .foregroundColor(Color.primary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(Color(.tertiaryLabel))
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - রিসেট ও ফুটার

    private var resetButton: some View {
        Button {
            showResetConfirm = true
        } label: {
            Label("সব সেটিংস ডিফল্টে ফেরান", systemImage: "arrow.counterclockwise")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundColor(Color.red)
                .background(Color.red.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var footerNote: some View {
        Text("Sweetkey · Made with ❤️")
            .font(.caption)
            .foregroundColor(Color.secondary)
    }

    // MARK: - সহায়ক

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func refreshStatus() {
        let stored = LearnedWordsStore.load()
        learnedCount = stored.bangla.count + stored.english.count
        pinnedCount = KeyboardSettings.pinnedTexts.count
    }
}

// MARK: - পুনর্ব্যবহারযোগ্য UI কম্পোনেন্ট

private struct IconBadge: View {
    let systemName: String
    let color: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(Color.white)
            .frame(width: 30, height: 30)
            .background(LinearGradient(colors: [color.opacity(0.8), color], startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct SectionCard<Content: View>: View {
    let title: String
    let footer: String?
    let content: Content

    init(title: String, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundColor(Color.secondary)
                .padding(.horizontal, 6)
            VStack(alignment: .leading, spacing: 14) {
                content
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            if let footer = footer {
                Text(footer)
                    .font(.caption)
                    .foregroundColor(Color.secondary)
                    .padding(.horizontal, 6)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct ToggleRow: View {
    let icon: String
    let color: Color
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(systemName: icon, color: color)
            Text(title)
            Spacer(minLength: 8)
            Toggle("", isOn: $isOn)
                .labelsHidden()
        }
    }
}

private struct SliderRow: View {
    let icon: String
    let color: Color
    let title: String
    let valueText: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                IconBadge(systemName: icon, color: color)
                Text(title)
                Spacer()
                Text(valueText)
                    .font(.subheadline.monospacedDigit())
                    .foregroundColor(Color.secondary)
            }
            Slider(value: $value, in: range, step: step)
                .tint(color)
        }
    }
}

private struct StepRow: View {
    let number: Int
    let color: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.subheadline.weight(.bold))
                .foregroundColor(Color.white)
                .frame(width: 28, height: 28)
                .background(color)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundColor(Color.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct KeyFieldRow: View {
    let icon: String
    let color: Color
    let placeholder: String
    let isSecure: Bool
    @Binding var text: String

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(systemName: icon, color: color)
            Group {
                if isSecure {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(.tertiarySystemFill))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct LinkLabel: View {
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.up.right.square")
            Text(text)
        }
        .font(.footnote.weight(.medium))
    }
}
