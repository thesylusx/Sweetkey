import Foundation

enum SharedVoiceStore {
    static let suiteName = "group.com.sweet.customkeyboard"
    private static let pendingTextKey = "sweetkey.pendingVoiceText"

    static func savePendingVoiceText(_ text: String) {
        UserDefaults(suiteName: suiteName)?.set(text, forKey: pendingTextKey)
    }

    static func peekPendingVoiceText() -> String? {
        return UserDefaults(suiteName: suiteName)?.string(forKey: pendingTextKey)
    }

    static func clearPending() {
        UserDefaults(suiteName: suiteName)?.removeObject(forKey: pendingTextKey)
    }
}