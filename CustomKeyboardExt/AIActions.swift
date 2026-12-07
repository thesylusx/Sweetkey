import UIKit

// MARK: - AI অ্যাকশন (Step 4): ⚙️-এর পাশের AI বাটন চাপলে সাজেশন বারে দুটো অপশন — English অনুবাদ / Polish

enum AIAction {
    static let translateLabel = "🌐 English অনুবাদ"
    static let polishLabel = "✨ Polish / গ্রামার ঠিক"
}

extension KeyboardViewController {

    /// AI বাটনে ট্যাপ: লেখা থাকলে সাজেশন বারে দুটো অপশন দেখায় (ট্যাপ না করা পর্যন্ত কিছু পাঠানো হয় না)।
    func showAIActions() {
        let source = aiSourceText()
        guard !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            showToast("আগে কিছু লিখুন, তারপর AI চাপুন")
            return
        }
        if panel != .keys { showPanel(.keys) }
        aiOutputs.removeAll()
        nonInsertable = [AIAction.translateLabel, AIAction.polishLabel]
        suggestionBar.update(suggestions: [AIAction.translateLabel, AIAction.polishLabel])
    }

    /// সাজেশন বারের ট্যাপ AI অপশন হলে কাজ চালায়, true ফেরত দেয় (তখন সাধারণ সাজেশন-লজিক চলে না)।
    func handleAIActionSelection(_ suggestion: String) -> Bool {
        if suggestion == AIAction.translateLabel {
            HapticManager.shared.keyTap()
            runAI(.translateToEnglish)
            return true
        }
        if suggestion == AIAction.polishLabel {
            HapticManager.shared.keyTap()
            runAI(.polish)
            return true
        }
        return false
    }

    /// AI-র উৎস টেক্সট: কার্সারের আগের বর্তমান অনুচ্ছেদ (শেষ ৬০০ অক্ষর) + বাফারে জমা থাকা Banglish শব্দের বাংলা রূপ।
    func aiSourceText() -> String {
        let before = textDocumentProxy.documentContextBeforeInput ?? ""
        let lastLine = before.components(separatedBy: "\n").last ?? before
        var text = String(lastLine.suffix(600))
        if !currentBuffer.isEmpty {
            let folded = BanglaPhoneticEngine.foldCase(currentBuffer)
            text += converter.convertWord(folded, isStandardContext: context == .standard)
        }
        return text
    }

    func runAI(_ mode: AIService.Mode) {
        let text = aiSourceText().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        nonInsertable.removeAll()
        suggestionBar.showLoading()

        aiService.process(text: text, mode: mode) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.suggestionBar.hideLoading()
                switch result {
                case .success(let output):
                    // ট্যাপ করলে কার্সারে বসে (কিছু মোছা হয় না) — suggestionBarDidSelect-এর aiOutputs শাখা
                    self.aiOutputs = [output]
                    self.suggestionBar.update(suggestions: [output])
                    HapticManager.shared.success()
                case .failure(let error):
                    let message = "⚠️ AI: \(error.localizedDescription)"
                    self.nonInsertable = [message]
                    self.suggestionBar.update(suggestions: [message])
                    HapticManager.shared.error()
                }
            }
        }
    }
}
