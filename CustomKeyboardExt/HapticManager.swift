import UIKit
import AudioToolbox

final class HapticManager {
    static let shared = HapticManager()
    private let impact = UIImpactFeedbackGenerator(style: .light)
    private let selection = UISelectionFeedbackGenerator()
    private let notify = UINotificationFeedbackGenerator()

    private init() {
        impact.prepare()
        selection.prepare()
        notify.prepare()
    }

    /// সাধারণ কী ট্যাপ: হ্যাপটিক ও সাউন্ড দুটো সেটিং আলাদাভাবে মেনে চলে
    func keyTap() {
        if ThemeManager.shared.hapticsEnabled {
            impact.impactOccurred()
            impact.prepare()
        }
        playClickSound()
    }

    /// স্পেশাল কী (shift, delete, return ইত্যাদি)
    func specialTap() {
        if ThemeManager.shared.hapticsEnabled {
            let medium = UIImpactFeedbackGenerator(style: .medium)
            medium.impactOccurred()
        }
        playClickSound()
    }

    func selectionTap() {
        guard ThemeManager.shared.hapticsEnabled else { return }
        selection.selectionChanged()
        selection.prepare()
    }

    func success() {
        guard ThemeManager.shared.hapticsEnabled else { return }
        notify.notificationOccurred(.success)
    }

    func error() {
        guard ThemeManager.shared.hapticsEnabled else { return }
        notify.notificationOccurred(.error)
    }

    private func playClickSound() {
        guard ThemeManager.shared.soundEnabled else { return }
        AudioServicesPlaySystemSound(1104)
    }
}
