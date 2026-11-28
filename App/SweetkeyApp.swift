import SwiftUI

@main
struct SweetkeyApp: App {
    @State private var showVoiceInput = false

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    if url.scheme == "sweetkey" && url.host == "voice" {
                        showVoiceInput = true
                    }
                }
                .sheet(isPresented: $showVoiceInput) {
                    VoiceInputView()
                }
        }
    }
}