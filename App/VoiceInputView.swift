import SwiftUI

struct VoiceInputView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var manager = VoiceInputManager()
    @State private var isFixing = false
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                TextEditor(text: $manager.transcript)
                    .frame(height: 150)
                    .border(Color.gray)
                    .padding()
                
                Button(action: {
                    if manager.isRecording { manager.stopRecording() }
                    else { Task { await manager.startRecording() } }
                }) {
                    Text(manager.isRecording ? "Stop Recording" : "Start Recording")
                        .padding().background(manager.isRecording ? Color.red : Color.blue)
                        .foregroundColor(.white).cornerRadius(10)
                }
                
                Button("Fix with AI & Send to Keyboard") {
                    isFixing = true
                    AIService().rewrite(text: manager.transcript) { result in
                        DispatchQueue.main.async {
                            isFixing = false
                            if case .success(let fixed) = result {
                                SharedVoiceStore.savePendingVoiceText(fixed)
                                dismiss()
                            }
                        }
                    }
                }
                .padding().background(Color.green).foregroundColor(.white).cornerRadius(10)
                .disabled(manager.transcript.isEmpty || isFixing)
                
                Spacer()
            }
            .navigationTitle("Voice Input")
            .toolbar { Button("Close") { dismiss() } }
        }
    }
}