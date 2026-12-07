import Foundation

/// Gemini REST API ক্লায়েন্ট। API key ও মডেলের নাম এখন Settings থেকে আসে (কোডে হার্ডকোড নেই)।
final class AIService {

    enum AIError: LocalizedError {
        case missingAPIKey
        case invalidURL
        case networkError(String)
        case decodingError
        case emptyResponse
        case blocked
        case serverError(Int, String)

        var errorDescription: String? {
            switch self {
            case .missingAPIKey: return "Gemini API key দেওয়া হয়নি। Sweetkey অ্যাপের Settings > AI ও GIF থেকে দিন।"
            case .invalidURL: return "মডেলের নাম সঠিক নয়।"
            case .networkError(let message): return "নেটওয়ার্ক সমস্যা: \(message)"
            case .decodingError: return "AI-এর উত্তর পড়া যায়নি।"
            case .emptyResponse: return "AI কোনো উত্তর দেয়নি।"
            case .blocked: return "এই টেক্সটের উত্তর নিরাপত্তা ফিল্টার আটকে দিয়েছে।"
            case .serverError(let code, let message): return "সার্ভার এরর (\(code)): \(message)"
            }
        }
    }

    /// AI অ্যাকশন: ইংরেজি অনুবাদ, অথবা একই ভাষায় ভাষা/ব্যাকরণ ঠিক (Polish)
    enum Mode {
        case translateToEnglish
        case polish
    }

    /// আগের API (Polish-এর সমতুল্য) — পুরোনো ডাকার জায়গার জন্য রাখা
    func rewrite(text: String, completion: @escaping (Result<String, Error>) -> Void) {
        process(text: text, mode: .polish, completion: completion)
    }

    func process(text: String, mode: Mode, completion: @escaping (Result<String, Error>) -> Void) {
        let source = String(text.suffix(4000))
        let prompt: String
        switch mode {
        case .translateToEnglish:
            prompt = """
            Translate the following text into natural, fluent English. The text may be Bangla in Bengali script, Bangla written in English letters (phonetic/Banglish), English, or a mix. Keep the meaning, tone and any names. If it is already English, just fix it lightly. Return ONLY the English text without any explanation, quotes, or markdown.

            Text: \(source)
            """
        case .polish:
            prompt = """
            Polish the following text: fix spelling, grammar and awkward phrasing while keeping the same language, meaning and tone. If it is Bangla, return clean, natural Bangla in Bengali script. If it is Bangla written in English letters (phonetic form), convert it to proper Bangla. If it is English, return corrected, natural English. Return ONLY the corrected text without any explanation, quotes, or markdown.

            Text: \(source)
            """
        }
        send(prompt: prompt, completion: completion)
    }

    private func send(prompt: String, completion: @escaping (Result<String, Error>) -> Void) {
        let apiKey = KeyboardSettings.geminiAPIKey
        guard !apiKey.isEmpty else {
            completion(.failure(AIError.missingAPIKey))
            return
        }

        let model = KeyboardSettings.geminiModel
        guard let encodedModel = model.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel):generateContent") else {
            completion(.failure(AIError.invalidURL))
            return
        }

        let body: [String: Any] = [
            "contents": [["parts": [["text": prompt]]]],
            "generationConfig": ["maxOutputTokens": 2048]
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.timeoutInterval = 30

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            completion(.failure(AIError.decodingError))
            return
        }

        let finalRequest = request

        // সার্ভার ব্যস্ত (429/500/503 — যেমন "high demand") হলে সর্বোচ্চ ৩ বার আবার চেষ্টা: ১, ২, ৩ সেকেন্ড বিরতিতে
        func attempt(_ remaining: Int) {
            URLSession.shared.dataTask(with: finalRequest) { data, response, error in
                if let error = error {
                    completion(.failure(AIError.networkError(error.localizedDescription)))
                    return
                }
                guard let httpResponse = response as? HTTPURLResponse else {
                    completion(.failure(AIError.networkError("Invalid response")))
                    return
                }
                guard let data = data else {
                    completion(.failure(AIError.emptyResponse))
                    return
                }
                guard (200...299).contains(httpResponse.statusCode) else {
                    if remaining > 0, [429, 500, 503].contains(httpResponse.statusCode) {
                        let delay = Double(4 - remaining)
                        DispatchQueue.global().asyncAfter(deadline: .now() + delay) { attempt(remaining - 1) }
                        return
                    }
                    completion(.failure(AIError.serverError(httpResponse.statusCode, AIService.errorMessage(from: data))))
                    return
                }
                completion(AIService.parse(data))
            }.resume()
        }
        attempt(3)
    }

    // MARK: - Parsing

    private static func errorMessage(from data: Data) -> String {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = json["error"] as? [String: Any],
           let message = error["message"] as? String {
            return message
        }
        return String(data: data, encoding: .utf8) ?? "Unknown"
    }

    private static func parse(_ data: Data) -> Result<String, Error> {
        guard let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return .failure(AIError.decodingError)
        }
        if let feedback = json["promptFeedback"] as? [String: Any], feedback["blockReason"] != nil {
            return .failure(AIError.blocked)
        }
        guard let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            return .failure(AIError.emptyResponse)
        }

        // "thought" অংশ (মডেলের ভেতরের চিন্তা) বাদ দিয়ে শুধু আসল টেক্সট জোড়া হয়
        var pieces: [String] = []
        for part in parts {
            if let isThought = part["thought"] as? Bool, isThought { continue }
            if let piece = part["text"] as? String { pieces.append(piece) }
        }
        let output = pieces.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        return output.isEmpty ? .failure(AIError.emptyResponse) : .success(output)
    }
}
