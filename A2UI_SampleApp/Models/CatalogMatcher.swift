import Foundation

/// Scores the shared catalogue index; exact names and phrases outrank individual words.
enum CatalogMatcher {
    private struct Entry: Decodable {
        let id: String
        let title: String
        let keywords: [String]
    }

    private static let ignored: Set<String> = ["show", "me", "the", "a", "an", "for", "please", "create", "make", "draw", "design", "example", "ui", "screen", "with", "of", "and", "simple", "sample"]

    static func match(_ prompt: String, bundle: Bundle = .main) -> CatalogExample? {
        guard let url = bundle.url(forResource: "catalog-index", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let entries = try? JSONDecoder().decode([Entry].self, from: data) else { return nil }
        let examples = CatalogExample.loadAll(bundle: bundle)
        let query = words(prompt)
        var scored: [(id: String, score: Int)] = []
        for entry in entries {
            let phrases = [entry.title, entry.id.replacingOccurrences(of: "-", with: " ")] + entry.keywords
            var score = 0
            for phrase in phrases {
                let tokens = words(phrase)
                guard !tokens.isEmpty else { continue }
                if tokens.count > 1 && containsPhrase(query, tokens) { score += 8 + tokens.count }
                score += tokens.filter { query.contains($0) }.count
            }
            if entry.id == "product-card" && query == ["card"] { score += 4 }
            if score > 0 { scored.append((id: entry.id, score: score)) }
        }
        scored.sort { left, right in
            if left.score == right.score { return left.id < right.id }
            return left.score > right.score
        }
        guard let id = scored.first?.id else { return nil }
        return examples.first { $0.id == id }
    }

    private static func words(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty && !ignored.contains($0) }
    }

    private static func containsPhrase(_ query: [String], _ phrase: [String]) -> Bool {
        guard phrase.count <= query.count else { return false }
        return (0...(query.count - phrase.count)).contains { Array(query[$0..<($0 + phrase.count)]) == phrase }
    }
}
