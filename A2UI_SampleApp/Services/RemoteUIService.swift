import Foundation

struct RemoteUIConfiguration {
    let serverURL: String
    let apiKey: String
    let model: String
}

/// SSE events from the app's local agent transport.
enum AgentStreamEvent {
    case reply(String)
    case message(String)
    case options([String])
    case done
}

/// Reads SSE events from a POST response. A2UI messages arrive individually and in order.
struct RemoteUIService {
    let configuration: RemoteUIConfiguration

    func streamServer(_ question: String, sessionId: String, useServerGemini: Bool = false, onEvent: (AgentStreamEvent) throws -> Void) async throws {
        let address = configuration.serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: address), url.host != nil,
              ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
            throw AppError.message("Enter a valid HTTP or HTTPS server URL in settings.")
        }
        let endpoint: URL
        if useServerGemini {
            endpoint = url.deletingLastPathComponent().appendingPathComponent("gemini")
        } else {
            endpoint = url
        }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["prompt": question, "sessionId": sessionId])
        var receivedDone = false
        var receivedMessages = 0
        do {
            try await readEvents(request) { event, data in
            switch event {
            case "reply":
                guard let object = try JSONSerialization.jsonObject(with: Data(data.utf8)) as? [String: String], let text = object["text"] else { throw AppError.message("Invalid reply event.") }
                try onEvent(.reply(text))
            case "options":
                guard let object = try JSONSerialization.jsonObject(with: Data(data.utf8)) as? [String: Any], let items = object["items"] as? [String] else { throw AppError.message("Invalid options event.") }
                try onEvent(.options(items))
            case "message", "a2ui":
                receivedMessages += 1
                try onEvent(.message(data))
            case "done": receivedDone = true; try onEvent(.done)
            case "error":
                let object = (try? JSONSerialization.jsonObject(with: Data(data.utf8))) as? [String: String]
                throw AppError.message(object?["message"] ?? "The agent reported an error.")
            default: break
            }
            }
        } catch let error as URLError where [.cannotConnectToHost, .cannotFindHost, .networkConnectionLost, .timedOut, .notConnectedToInternet].contains(error.code) {
            throw AppError.message("Cannot connect to \(address). Confirm the server is running and Local server is selected. In the simulator use http://127.0.0.1:3000/chat; on a physical device use your Mac’s LAN address and set HOST=0.0.0.0 in .env.")
        }
        guard receivedDone else { throw AppError.message("The server closed the stream before the done event. Restart server/server.js and try again.") }
        if useServerGemini && receivedMessages == 0 { throw AppError.message("The server returned no A2UI messages.") }
    }

    /// Gemini streams chunks of its own JSON response as SSE. Its text is accumulated until
    /// the complete A2UI JSON array can be parsed; the provider does not stream A2UI envelopes.
    func streamGemini(_ question: String) async throws -> String {
        guard !configuration.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw AppError.message("Add your Gemini API key in settings first.") }
        let modelName = configuration.model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard modelName.range(of: "^[A-Za-z0-9._-]+$", options: .regularExpression) != nil,
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(modelName):streamGenerateContent?alt=sse") else { throw AppError.message("Enter a valid Gemini model name.") }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue(configuration.apiKey, forHTTPHeaderField: "x-goog-api-key")
        let instructions = """
        Return ONLY a JSON array of A2UI v1.0 messages. Example: [{"version":"1.0","createSurface":{"surfaceId":"main","catalogId":"https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json"}},{"version":"1.0","updateComponents":{"surfaceId":"main","components":[{"id":"root","component":"Column","children":["title","body"]},{"id":"title","component":"Text","text":"## A heading"},{"id":"body","component":"Text","text":"Useful answer"}]}}]. Use only Column, Row, Text, Divider and Card. Column and Row use children arrays of component IDs. Card uses a child ID. Every component has an id and component. Root must have id root. Text variant can only be body or caption. Respond to: \(question)
        """
        request.httpBody = try JSONSerialization.data(withJSONObject: ["contents": [["parts": [["text": instructions]]]], "generationConfig": ["responseMimeType": "application/json"]])
        var output = ""
        try await readEvents(request) { _, data in
            guard data != "[DONE]" else { return }
            guard let response = try JSONSerialization.jsonObject(with: Data(data.utf8)) as? [String: Any],
                  let candidates = response["candidates"] as? [[String: Any]] else { return }
            for candidate in candidates.prefix(1) {
                let content = candidate["content"] as? [String: Any]
                let parts = content?["parts"] as? [[String: Any]] ?? []
                output += parts.compactMap { $0["text"] as? String }.joined()
            }
        }
        guard !output.isEmpty else { throw AppError.message("Gemini returned no text. Check the model and try again.") }
        return output
    }

    private func readEvents(_ request: URLRequest, receive: (String, String) throws -> Void) async throws {
        // Each chat turn has a finite HTTP response. Buffer the completed response before
        // parsing SSE frames; this avoids waiting on AsyncBytes delivery in the simulator.
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw AppError.message("Request failed (HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0)). Check your connection and settings.")
        }
        guard http.value(forHTTPHeaderField: "Content-Type")?.lowercased().hasPrefix("text/event-stream") == true else {
            throw AppError.message("Expected a text/event-stream response from the server.")
        }
        var event = "message"
        var dataLines: [String] = []
        guard let body = String(data: data, encoding: .utf8) else {
            throw AppError.message("The server response was not valid UTF-8.")
        }
        for rawLine in body.components(separatedBy: "\n") {
            let line = rawLine.hasSuffix("\r") ? String(rawLine.dropLast()) : rawLine
            if line.isEmpty {
                if !dataLines.isEmpty {
                    try receive(event, dataLines.joined(separator: "\n"))
                    // The application-level done event completes a turn even if HTTP remains open.
                    if event == "done" { return }
                }
                event = "message"
                dataLines.removeAll()
            } else if line.hasPrefix("event:") {
                event = String(line.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("data:") {
                var value = String(line.dropFirst(5))
                if value.hasPrefix(" ") { value.removeFirst() }
                dataLines.append(value)
            }
        }
        if !dataLines.isEmpty { try receive(event, dataLines.joined(separator: "\n")) }
    }
}
