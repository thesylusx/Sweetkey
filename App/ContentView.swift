import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Setup") {
                    Text("Settings > General > Keyboard > Keyboards > Add New Keyboard > Sweetkey")
                    Text("Enable 'Allow Full Access'")
                }
                Section("Voice Input") {
                    Button("Open Voice Input") {
                        if let url = URL(string: "sweetkey://voice") {
                            UIApplication.shared.open(url)
                        }
                    }
                }
                Section("Stickers") {
                    NavigationLink("Create Custom Sticker", destination: StickerMakerView())
                }
                Section("AI Keys") {
                    Text("Configure API key in Shared/AIService.swift")
                }
            }
            .navigationTitle("Sweetkey Settings")
        }
    }
}