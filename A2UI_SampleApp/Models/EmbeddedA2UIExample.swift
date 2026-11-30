import Foundation

/// Unmodified examples from the A2UI project's v1.0 Basic Catalog gallery.
/// Each JSON file contains the component tree and an updateDataModel message.
enum EmbeddedA2UIExample: String, CaseIterable, Identifiable {
    case accountBalance = "account-balance"
    case productCard = "product-card"
    case coffeeOrder = "coffee-order"
    case loginForm = "login-form"

    var id: String { rawValue }
    var title: String {
        switch self {
        case .accountBalance: "Account balance"
        case .productCard: "Product card"
        case .coffeeOrder: "Coffee order"
        case .loginForm: "Login form"
        }
    }
    var icon: String {
        switch self {
        case .accountBalance: "creditcard"
        case .productCard: "bag"
        case .coffeeOrder: "cup.and.saucer"
        case .loginForm: "person.crop.rectangle"
        }
    }

    /// Static mode uses simple keyword matching; it is not an AI classifier.
    static func matching(_ prompt: String) -> Self? {
        let text = prompt.lowercased()
        if ["coffee", "cafe", "café", "drink"].contains(where: text.contains) { return .coffeeOrder }
        if ["login", "log in", "sign in", "signin", "password"].contains(where: text.contains) { return .loginForm }
        if ["account", "balance", "bank", "payment", "finance", "credit card"].contains(where: text.contains) { return .accountBalance }
        if ["card", "product", "retail", "shop", "item", "buy"].contains(where: text.contains) { return .productCard }
        return nil
    }

    func messages(bundle: Bundle = .main) throws -> String {
        guard let url = bundle.url(forResource: rawValue, withExtension: "json")
            ?? bundle.url(forResource: rawValue, withExtension: "json", subdirectory: "SampleJSON") else {
            throw AppError.message("The bundled \(title) example could not be found.")
        }
        let data = try Data(contentsOf: url)
        guard let example = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let messages = example["messages"] as? [[String: Any]], !messages.isEmpty else {
            throw AppError.message("The \(title) example does not contain A2UI messages.")
        }
        return String(decoding: try JSONSerialization.data(withJSONObject: messages), as: UTF8.self)
    }
}
