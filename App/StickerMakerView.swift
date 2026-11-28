import SwiftUI
import PhotosUI

struct StickerMakerView: View {
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var croppedImage: UIImage?

    var body: some View {
        VStack {
            if let img = selectedImage {
                Image(uiImage: img).resizable().scaledToFit().frame(height: 200)
                
                Button("Save as Sticker") {
                    saveSticker(img)
                }.padding().background(Color.blue).foregroundColor(.white).cornerRadius(10)
            }
            
            PhotosPicker("Select Photo", selection: $selectedItem, matching: .images)
                .onChange(of: selectedItem) { _, newItem in
                    Task {
                        if let data = try? await newItem?.loadTransferable(type: Data.self),
                           let uiImg = UIImage(data: data) {
                            selectedImage = uiImg
                        }
                    }
                }
        }
        .navigationTitle("Sticker Maker")
    }
    
    private func saveSticker(_ image: UIImage) {
        // App Group ফোল্ডারে সেভ করার লজিক
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.sweet.customkeyboard") {
            let fileURL = containerURL.appendingPathComponent("sticker_\(UUID().uuidString).png")
            if let data = image.pngData() {
                try? data.write(to: fileURL)
            }
        }
    }
}