import SwiftUI
import PhotosUI

struct StickerMakerView: View {
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var showSaveAlert = false
    @State private var errorMessage: String?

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
        .alert("সেভ করা যায়নি", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func saveSticker() {
        guard let image = selectedImage else { return }

        guard let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: KeyboardSettings.suiteName) else {
            errorMessage = "App Group (group.com.sweet.customkeyboard) পাওয়া যায়নি। Settings > ডায়াগনস্টিক অংশ দেখুন।"
            return
        }
        guard let data = resized(image, maxSide: 512).pngData() else {
            errorMessage = "ছবিটি PNG-তে রূপান্তর করা যায়নি।"
            return
        }

        let fileURL = containerURL.appendingPathComponent("sticker_\(UUID().uuidString).png")
        do {
            try data.write(to: fileURL)
            showSaveAlert = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// কিবোর্ড এক্সটেনশনের মেমরি সীমিত, তাই স্টিকার সর্বোচ্চ ৫১২px করে সেভ হয়।
    private func resized(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let longest = max(image.size.width, image.size.height)
        guard longest > maxSide else { return image }
        let scale = maxSide / longest
        let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
