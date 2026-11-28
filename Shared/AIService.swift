import Foundation

final class AIService {
    private let apiKey = "YOUR_GEMINI_API_KEY_HERE" // এখানে আপনার কী দিন
    private let baseURL = "https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent"

    enum AIError: LocalizedError {
        case missingAPIKey, invalidURL, networkError(String), decodingError, emptyResponse
        var errorDescription: String? {
            switch self {
            case .missingAPIKey: return "Gemini API key সেট করা হয়নি।"
            case .invalidURL: return "API URL সঠিক নয়।"
            case .networkError(let msg): return "নেটওয়ার্ক সমস্যা: \(msg)"
            case .decodingError: return "AI response ডিকোড করা যায়নি।"
            case .emptyResponse: return "AI কোনো উত্তর দেয়নি।"
            }
        }
    }

    func rewrite(text: String, completion: @escaping (Result<String, Error>) -> Void) {
        guard !apiKey.isEmpty, apiKey != "YOUR_GEMINI_API_KEY_HERE" else {
            completion(.failure(AIError.missingAPIKey)); return
        }
        guard let url = URL(string: "\(baseURL)?key=\(apiKey)") else {
            completion(.failure(AIError.invalidURL)); return
        }
        let prompt = "Fix spelling and grammar. Return only the corrected text: \(text)"
        let body: [String: Any] = ["contents": [["parts": [["text": prompt]]]]]
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(AIError.networkError(error.localizedDescription))); return
            }
            guard let data = data else { completion(.failure(AIError.emptyResponse)); return }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let candidates = json["candidates"] as? [[String: Any]],
               let content = candidates.first?["content"] as? [String: Any],
               let parts = content["parts"] as? [[String: Any]],
               let textPart = parts.first?["text"] as? String {
                completion(.success(textPart.trimmingCharacters(in: .whitespacesAndNewlines)))
            } else {
                completion(.failure(AIError.decodingError))
            }
        }.resume()
    }
}