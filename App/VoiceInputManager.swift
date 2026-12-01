import Foundation
import UIKit
import AVFoundation
import Speech

@MainActor
final class VoiceInputManager: ObservableObject {
    enum AuthStatus { case unknown, denied, authorized }

    @Published var isRecording = false
    /// ইংরেজি হরফে এলে Avro/Banglish দিয়ে বাংলায় রূপান্তরিত হয়ে এখানে আসে (Gemini-তে এটাই যায়)
    @Published var transcript = ""
    @Published var errorMessage: String?
    @Published var authStatus: AuthStatus = .unknown

    /// Pasteboard ফল-ব্যাক: কপি হওয়ার পর true হয়। View-তে `.alert(isPresented: $voice.showPasteboardAlert)` বাইন্ড করতে হবে
    @Published var showPasteboardAlert = false
    /// App Group নেই, তাই কিবোর্ডে সরাসরি পাঠানো যায় না
    let pasteboardAlertMessage = "Text copied. Tap to paste in keyboard."

    /// স্পিচ রিকগনাইজারের কাঁচা আউটপুট (রূপান্তরের আগে)
    private(set) var rawTranscript = ""

    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let speechRecognizer: SFSpeechRecognizer?
    private let usingBanglaLocale: Bool
    private let converter = AvroConverter()

    init() {
        // কেবল bn-BD ব্যবহার করা হয়। যদি এই ডিভাইসে bn-BD রিকগনিশন না থাকে, তবে ইংরেজি রিকগনাইজার চালু হয়
        // এবং তার (Banglish) আউটপুট নিচের converter দিয়ে বাংলায় যায়।
        if let bangla = SFSpeechRecognizer(locale: Locale(identifier: "bn-BD")) {
            speechRecognizer = bangla
            usingBanglaLocale = true
        } else {
            speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
            usingBanglaLocale = false
        }
    }

    func requestPermissions() async {
        let speechStatus: SFSpeechRecognizerAuthorizationStatus = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0) }
        }
        let micGranted: Bool = await withCheckedContinuation { cont in
            AVAudioSession.sharedInstance().requestRecordPermission { cont.resume(returning: $0) }
        }

        if speechStatus == .authorized && micGranted {
            authStatus = .authorized
        } else {
            authStatus = .denied
            errorMessage = "Microphone ও Speech Recognition অনুমতি প্রয়োজন। Settings → Sweetkey-এ গিয়ে চালু করুন।"
        }
    }

    func startRecording() {
        guard authStatus == .authorized else { errorMessage = "প্রথমে অনুমতি দিন।"; return }
        guard let speechRecognizer, speechRecognizer.isAvailable else {
            errorMessage = "Speech recognizer এখন উপলব্ধ নয়।"; return
        }

        transcript = ""
        rawTranscript = ""
        errorMessage = ""
        showPasteboardAlert = false
        if !usingBanglaLocale {
            errorMessage = "ℹ️ এই ডিভাইসে bn-BD রিকগনিশন পাওয়া যায়নি; ইংরেজি অক্ষরে শুনে ফোনেটিক নিয়মে বাংলায় রূপান্তর করা হচ্ছে।"
        }
        recognitionTask?.cancel(); recognitionTask = nil

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
            guard let request = recognitionRequest else { return }
            request.shouldReportPartialResults = true

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            inputNode.removeTap(onBus: 0)

            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }

            recognitionTask = speechRecognizer.recognitionTask(with: request) { [weak self] result, error in
                guard let self else { return }
                Task { @MainActor in
                    if let result {
                        let raw = result.bestTranscription.formattedString
                        self.rawTranscript = raw
                        // Gemini-তে পাঠানোর আগে: Banglish/ইংরেজি হরফ → বাংলা (Avro + অভিধান)
                        self.transcript = self.converter.convertText(raw)
                        if result.isFinal { self.stopRecording() }
                    }
                    if error != nil { self.stopRecording() }
                }
            }

            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true
        } catch {
            errorMessage = "রেকর্ডিং শুরু করা যায়নি: \(error.localizedDescription)"
            stopRecording()
        }
    }

    func stopRecording() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio(); recognitionRequest = nil
        recognitionTask?.cancel(); recognitionTask = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: - Pasteboard ফল-ব্যাক (App Group ছাড়া)

    /// Gemini টেক্সট ঠিক করার পর এটাকে ডাকুন: টেক্সট UIPasteboard.general-এ কপি হয় এবং অ্যালার্ট দেখানোর সংকেত দেয়।
    /// কিবোর্ডে ফিরে এসে ইউজার ক্লিপবোর্ড বার (📋) থেকে বসাবেন (Full Access লাগবে)।
    func deliverCorrectedText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        UIPasteboard.general.string = trimmed
        showPasteboardAlert = true
    }
}
