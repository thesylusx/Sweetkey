import Foundation

final class DictionaryLoader {
    static let shared = DictionaryLoader()
    
    private(set) var words: Set<String> = []
    
    private init() {}
    
    func load() {
        // Look for the file in the main bundle
        guard let url = Bundle.main.url(forResource: "bangla_words", withExtension: "txt") else {
            print("⚠️ Dictionary file not found. Make sure it's added to the target.")
            return
        }
        
        do {
            let content = try String(contentsOf: url, encoding: .utf8)
            let lines = content.components(separatedBy: .newlines)
            
            var loadedWords = Set<String>()
            for line in lines {
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    loadedWords.insert(trimmed)
                }
            }
            self.words = loadedWords
            print("✅ Loaded \(words.count) words from dictionary.")
        } catch {
            print("❌ Failed to load dictionary: \(error.localizedDescription)")
        }
    }
}