import Foundation

enum SourceMode: String, CaseIterable, Identifiable {
    case sample = "Static JSON", server = "Local server", ai = "Gemini API"
    var id: String { rawValue }
    var icon: String { switch self { case .sample: "doc.text"; case .server: "server.rack"; case .ai: "sparkles" } }
    var caption: String { switch self { case .sample: "A ready-to-render example"; case .server: "Local server via SSE"; case .ai: "Generate using Gemini" } }
}

// A chat message is app-owned. The optional surface is produced from A2UI messages.
struct ChatMessage: Identifiable {
    let id = UUID()
    var text: String
    let isUser: Bool
    var surface: A2UISurfaceStore?
    var options: [String] = []
}

