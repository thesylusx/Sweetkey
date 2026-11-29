import SwiftUI

struct ContentView: View {
    @AppStorage("selectedTheme", store: UserDefaults(suiteName: "group.com.sweet.customkeyboard")) private var selectedTheme = "dark"
    @AppStorage("haptics", store: UserDefaults(suiteName: "group.com.sweet.customkeyboard")) private var haptics = true
    @AppStorage("sound", store: UserDefaults(suiteName: "group.com.sweet.customkeyboard")) private var sound = true
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("কিবোর্ড সেটআপ")) {
                    Text("Settings > General > Keyboard > Keyboards > Add New Keyboard > Sweetkey")
                    Text("Settings > General > Keyboard > Keyboards > Sweetkey > Allow Full Access চালু করুন")
                        .foregroundColor(.red)
                }
                
                Section(header: Text("🎨 থিম")) {
                    Picker("থিম নির্বাচন করুন", selection: $selectedTheme) {
                        Text("Dark").tag("dark")
                        Text("Light").tag("light")
                        Text("Neon").tag("neon")
                        Text("AMOLED").tag("amoled")
                    }
                    .pickerStyle(.inline)
                }
                
                Section(header: Text("⚙️ ফিডব্যাক")) {
                    Toggle("হ্যাপটিক ভাইব্রেশন", isOn: $haptics)
                    Toggle("কিবোর্ড সাউন্ড", isOn: $sound)
                }
                
                Section(header: Text("✨ অ্যাডভান্সড টুলস")) {
                    NavigationLink("Sticker Maker 🏷️") {
                        StickerMakerView()
                    }
                    Button("Voice Input 🎙️") {
                        if let url = URL(string: "sweetkey://voice") {
                            UIApplication.shared.open(url)
                        }
                    }
                }
            }
            .navigationTitle("Sweetkey Settings")
        }
    }
}