import SwiftUI

@main
struct SweetkeyApp: App {
    @State private var showVoiceInput = false

    var body: some Scene {
        WindowGroup {
            ContentView()
                .tint(Color(red: 0.58, green: 0.31, blue: 0.96))
                .onOpenURL { url in
                    handleURL(url)
                }
                .sheet(isPresented: $showVoiceInput) {
                    VoiceInputView()
                }
        }
    }

    private func handleURL(_ url: URL) {
        guard url.scheme == "sweetkey", url.host == "voice" else { return }
        showVoiceInput = true
    }
}
