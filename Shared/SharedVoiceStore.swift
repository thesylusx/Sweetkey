import Foundation

/// Host App (Voice Input) থেকে কিবোর্ডে টেক্সট পাঠানোর জন্য App Group-ভিত্তিক অস্থায়ী সংরক্ষণ।
enum SharedVoiceStore {

    private static let key = "sweetkey.pendingVoiceText"

    static func savePendingVoiceText(_ text: String) {
        KeyboardSettings.defaults.set(text, forKey: key)
    }

    static func peekPendingVoiceText() -> String? {
        return KeyboardSettings.defaults.string(forKey: key)
    }

    static func clearPending() {
        KeyboardSettings.defaults.removeObject(forKey: key)
    }
}
