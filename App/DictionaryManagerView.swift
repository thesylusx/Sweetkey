import SwiftUI

/// শেখা শব্দ (বাংলা/English) দেখা-মোছা এবং পিন করা টেক্সট (কিবোর্ডের ক্লিপবোর্ড বারে সবার আগে দেখায়) পরিচালনা।
struct DictionaryManagerView: View {

    enum Tab: String, CaseIterable, Identifiable {
        case bangla = "বাংলা"
        case english = "English"
        case pinned = "পিন করা"
        var id: String { return rawValue }
    }

    struct WordItem: Identifiable {
        let word: String
        let count: Int
        var id: String { return word }
    }

    @State private var tab: Tab = .bangla
    @State private var storage: LearnedWordsStore.Storage = LearnedWordsStore.load()
    @State private var pinned: [String] = KeyboardSettings.pinnedTexts
    @State private var newPinned = ""
    @State private var showClearConfirm = false

    private let maxPinned = 20

    var body: some View {
        List {
            Section {
                Picker("বিভাগ", selection: $tab) {
                    ForEach(Tab.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)
            }

            if tab == .pinned {
                pinnedSections
            } else {
                learnedSection
            }
        }
        .navigationTitle("ডিকশনারি ও পিন")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .onAppear {
            storage = LearnedWordsStore.load()
            pinned = KeyboardSettings.pinnedTexts
        }
        .confirmationDialog("সব শেখা শব্দ মুছে ফেলবেন?", isPresented: $showClearConfirm, titleVisibility: .visible) {
            Button("সব মুছুন", role: .destructive) {
                LearnedWordsStore.clear()
                storage = LearnedWordsStore.load()
            }
            Button("বাতিল", role: .cancel) { }
        }
    }

    // MARK: - শেখা শব্দ

    private var currentWords: [WordItem] {
        let source = (tab == .bangla) ? storage.bangla : storage.english
        let items = source.map { WordItem(word: $0.key, count: $0.value) }
        return items.sorted { first, second in
            if first.count != second.count { return first.count > second.count }
            return first.word < second.word
        }
    }

    private var learnedSection: some View {
        let words = currentWords
        return Section {
            if words.isEmpty {
                Text("এখনো কোনো শব্দ শেখা হয়নি। কিবোর্ডে টাইপ করলে এখানে জমা হবে।")
                    .foregroundColor(.secondary)
            } else {
                ForEach(words) { item in
                    HStack {
                        Text(item.word)
                        Spacer()
                        Text("\(item.count)×").foregroundColor(.secondary)
                    }
                }
                .onDelete { offsets in
                    deleteWords(at: offsets, from: words)
                }
            }
        } header: {
            Text("শেখা শব্দ (\(words.count))")
        } footer: {
            if !words.isEmpty {
                Button("সব শেখা শব্দ মুছুন", role: .destructive) {
                    showClearConfirm = true
                }
            }
        }
    }

    private func deleteWords(at offsets: IndexSet, from words: [WordItem]) {
        var updated = storage
        for index in offsets {
            guard index < words.count else { continue }
            let word = words[index].word
            if tab == .bangla {
                updated.bangla.removeValue(forKey: word)
            } else {
                updated.english.removeValue(forKey: word)
            }
        }
        storage = updated
        LearnedWordsStore.save(updated)
    }

    // MARK: - পিন করা টেক্সট

    private var pinnedSections: some View {
        Group {
            Section {
                TextField("যেমন: ঠিকানা, ইমেইল, সাধারণ উত্তর", text: $newPinned, axis: .vertical)
                    .lineLimit(1...4)
                Button("📌 পিন করুন") { addPinned() }
                    .disabled(newPinned.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || pinned.count >= maxPinned)
            } header: {
                Text("নতুন পিন")
            } footer: {
                Text("সর্বোচ্চ \(maxPinned)টি। কিবোর্ডের 📋 বাটন চাপলে পিন করা টেক্সট সবার আগে দেখাবে।")
            }

            Section {
                if pinned.isEmpty {
                    Text("কিছু পিন করা নেই।").foregroundColor(.secondary)
                } else {
                    ForEach(Array(pinned.enumerated()), id: \.offset) { _, text in
                        Text(text).lineLimit(3)
                    }
                    .onDelete { offsets in
                        pinned.remove(atOffsets: offsets)
                        KeyboardSettings.pinnedTexts = pinned
                    }
                    .onMove { source, destination in
                        pinned.move(fromOffsets: source, toOffset: destination)
                        KeyboardSettings.pinnedTexts = pinned
                    }
                }
            } header: {
                Text("পিন করা টেক্সট (\(pinned.count))")
            }
        }
    }

    private func addPinned() {
        let trimmed = newPinned.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, pinned.count < maxPinned else { return }
        let limited = String(trimmed.prefix(500))
        if !pinned.contains(limited) {
            pinned.append(limited)
            KeyboardSettings.pinnedTexts = pinned
        }
        newPinned = ""
    }
}
