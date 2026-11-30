import Foundation

/// A Basic Catalog example bundled from the A2UI Swift package.
struct CatalogExample: Identifiable, Hashable {
    let id: String
    let title: String
    let description: String
    let url: URL

    static func loadAll(bundle: Bundle = .main) -> [CatalogExample] {
        let urls = bundle.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? []
        return urls.compactMap { resourceURL in
            let url = resourceURL as URL
            guard let data = try? Data(contentsOf: url),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  object["messages"] is [[String: Any]] else { return nil }
            let filename = url.deletingPathExtension().lastPathComponent
            return CatalogExample(
                id: filename,
                title: object["name"] as? String ?? filename.replacingOccurrences(of: "-", with: " ").capitalized,
                description: object["description"] as? String ?? "A2UI Basic Catalog example",
                url: url
            )
        }.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    func messages() throws -> String {
        let data = try Data(contentsOf: url)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let messages = object["messages"] as? [[String: Any]], !messages.isEmpty else {
            throw AppError.message("This example has no A2UI messages.")
        }
        return String(decoding: try JSONSerialization.data(withJSONObject: messages), as: UTF8.self)
    }
}
