import UIKit

final class ClipboardManager {
    private let storageKey = "clipboardHistory"
    private let maxItems = 25

    /// সবসময় KeyboardSettings.defaults দিয়ে যায় — App Group কাজ না করলেও লোকাল মোডে ক্র্যাশ ছাড়াই চলে
    var items: [String] {
        get { return KeyboardSettings.defaults.stringArray(forKey: storageKey) ?? [] }
        set { KeyboardSettings.defaults.set(newValue, forKey: storageKey) }
    }

    func refreshFromPasteboard() {
        guard let text = UIPasteboard.general.string,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        var currentItems = items
        currentItems.removeAll { $0 == text } // ডুপ্লিকেট সরানো
        currentItems.insert(text, at: 0)      // সবার উপরে যোগ করা

        if currentItems.count > maxItems {
            currentItems = Array(currentItems.prefix(maxItems))
        }
        items = currentItems
    }

    func clear() {
        items = []
    }
}
