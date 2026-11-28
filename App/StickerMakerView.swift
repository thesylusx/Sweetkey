import SwiftUI
import PhotosUI

struct StickerMakerView: View {
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var showSaveAlert = false

    var body: some View {
        VStack(spacing: 20) {
            if let img = selectedImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 250)
                    .cornerRadius(12)
                
                Button(action: saveSticker) {
                    Text("Save as Sticker")
                        .font(.headline)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
                .padding(.horizontal)
            } else {
                Text("Select a photo to create a sticker")
                    .foregroundColor(.secondary)
            }

            PhotosPicker(selection: $selectedItem, matching: .images) {
                Label("Select Photo", systemImage: "photo.on.rectangle")
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(10)
            }
            .onChange(of: selectedItem) { newItem in
                Task {
                    if let data = try? await newItem?.loadTransferable(type: Data.self),
                       let uiImg = UIImage(data: data) {
                        selectedImage = uiImg
                    }
                }
            }
            
            Spacer()
        }
        .padding()
        .navigationTitle("Sticker Maker")
        .alert("Sticker Saved!", isPresented: $showSaveAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Your sticker is now available in the keyboard.")
        }
    }

    private func saveSticker() {
        guard let image = selectedImage else { return }
        
        // App Group ফোল্ডারে সেভ করা
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.sweet.customkeyboard") {
            let fileURL = containerURL.appendingPathComponent("sticker_\(UUID().uuidString).png")
            if let data = image.pngData() {
                try? data.write(to: fileURL)
                showSaveAlert = true
            }
        }
    }
}
