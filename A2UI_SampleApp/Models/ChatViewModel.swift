import Foundation
import Combine

@MainActor final class ChatViewModel: ObservableObject {
    @Published var mode: SourceMode = SourceMode(rawValue: UserDefaults.standard.string(forKey: "responseSource") ?? "") ?? .server {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: "responseSource") }
    }
    @Published var messages: [ChatMessage] = []
    @Published var prompt = ""
    @Published var busy = false
    @Published var serverURL = UserDefaults.standard.string(forKey: "serverURL") ?? "http://127.0.0.1:3000/chat"
    @Published var apiKey = ""
    @Published var model = UserDefaults.standard.string(forKey: "geminiModel") ?? "gemini-2.5-flash"
    @Published var showSettings = false
    private var sessionId = UUID().uuidString

    func restartChat() {
        guard !busy else { return }
        messages.removeAll()
        sessionId = UUID().uuidString
        if mode == .server { send("Hi") }
    }

    func send(_ input: String? = nil) {
        let question = (input ?? prompt).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !busy else { return }
        if mode == .server && ["restart", "restart chat", "restart session", "start over", "reset"].contains(question.lowercased().trimmingCharacters(in: .punctuationCharacters)) {
            prompt = ""
            restartChat()
            return
        }
        prompt = ""
        messages.append(ChatMessage(text: question, isUser: true))
        busy = true
        let selectedMode = mode
        UserDefaults.standard.set(serverURL, forKey: "serverURL")
        UserDefaults.standard.set(model, forKey: "geminiModel")
        let service = RemoteUIService(configuration: RemoteUIConfiguration(serverURL: serverURL, apiKey: apiKey, model: model))

        Task {
            defer { busy = false }
            var pendingResponseID: UUID?
            do {
                switch selectedMode {
                case .sample:
                    guard let example = CatalogMatcher.match(question) else {
                        messages.append(ChatMessage(text: "No matching example found. Try a catalogue name such as weather, flight status, music player, or account balance.", isUser: false))
                        return
                    }
                    let surface = try A2UISurfaceStore(json: example.messages())
                    messages.append(ChatMessage(text: "Here is the \(example.title.lowercased()) example.", isUser: false, surface: surface))
                case .server,
                     .ai where apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:
                    let surface = A2UISurfaceStore()
                    let response = ChatMessage(text: "Creating your interface…", isUser: false, surface: surface)
                    let responseID = response.id
                    pendingResponseID = responseID
                    messages.append(response)
                    var receivedSurface = false
                    try await service.streamServer(question, sessionId: sessionId, useServerGemini: selectedMode == .ai) { event in
                        switch event {
                        case .reply(let text):
                            if let index = self.messages.firstIndex(where: { $0.id == responseID }) { self.messages[index].text = text }
                        case .options(let items):
                            if let index = self.messages.firstIndex(where: { $0.id == responseID }) { self.messages[index].options = items }
                        case .message(let json):
                            receivedSurface = true
                            try surface.apply(json)
                        case .done: break
                        }
                    }
                    if receivedSurface { try surface.ensureRenderable() }
                case .ai:
                    let json = try await service.streamGemini(question)
                    let surface = try A2UISurfaceStore(json: json)
                    messages.append(ChatMessage(text: "Here’s a layout based on your request.", isUser: false, surface: surface))
                }
            } catch {
                let errorText = "Couldn’t create the UI: \(error.localizedDescription)"
                if let id = pendingResponseID, let index = messages.firstIndex(where: { $0.id == id }) {
                    messages[index].text = errorText
                } else {
                    messages.append(ChatMessage(text: errorText, isUser: false))
                }
            }
        }
    }
}
