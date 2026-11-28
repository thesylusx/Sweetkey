import UIKit

final class ClipboardManager {
    private let suiteName = "group.com.sweet.customkeyboard"
    private let storageKey = "clipboardHistory"
    private let maxItems = 25
    
    var items: [String] {
        get { UserDefaults(suiteName: suiteName)?.stringArray(forKey: storageKey) ?? [] }
        set { UserDefaults(suiteName: suiteName)?.set(newValue, forKey: storageKey) }
    }
    
    func refreshFromPasteboard() {
        guard let text = UIPasteboard.general.string, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        
        var currentItems = items
        currentItems.removeAll { $0 == text } // ডুপ্লিকেট সরানো
        currentItems.insert(text, at: 0) // সবার উপরে যোগ করা
        
        if currentItems.count > maxItems {
            currentItems = Array(currentItems.prefix(maxItems))
        }
        items = currentItems
    }
    
    func clear() {
        items = []
    }
}