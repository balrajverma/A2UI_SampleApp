import Foundation
import Combine
import A2UICore
import BasicCatalog

/// Receives catalog actions locally. No business operation is performed by this demo.
private final class SurfaceEventHandler: ActionHandling, @unchecked Sendable {
    @MainActor weak var store: A2UISurfaceStore?
    private let lock = NSLock()
    private var processingError: String?

    nonisolated func takeProcessingError() -> String? {
        lock.lock()
        defer { lock.unlock() }
        let message = processingError
        processingError = nil
        return message
    }

    nonisolated func handle(action: ResolvedAction, from surfaceID: String) {
        let name: String
        switch action.identity {
        case .event(let eventName, _, _): name = eventName
        case .function(let functionName, _): name = functionName
        }
        Task { @MainActor [weak self] in
            self?.store?.notice = "Demo action: \(name). No transaction was made."
        }
    }

    nonisolated func handle(error: RendererError, from surfaceID: String) {
        let message: String
        switch error {
        case .validationFailed(let detail): message = detail.message
        case .generic(let detail): message = detail.message
        }
        lock.lock()
        processingError = message
        lock.unlock()
        Task { @MainActor [weak self] in
            self?.store?.notice = "A2UI error: \(message)"
        }
    }
}

@MainActor final class A2UISurfaceStore: ObservableObject {
    @Published var notice: String?
    private let eventHandler: SurfaceEventHandler
    let processor: MessageProcessor

    init() {
        let handler = SurfaceEventHandler()
        self.eventHandler = handler
        self.processor = MessageProcessor(catalogs: BasicCatalog.allCatalogs, actionHandler: handler)
        handler.store = self
    }

    convenience init(json: String) throws {
        self.init()
        guard let messages = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]], !messages.isEmpty else {
            throw AppError.message("Expected an array of A2UI messages.")
        }
        for message in messages {
            let data = try JSONSerialization.data(withJSONObject: message)
            try apply(String(decoding: data, as: UTF8.self))
        }
        try ensureRenderable()
    }

    /// Apply a single SSE message to the same processor so updates are visible as they arrive.
    func apply(_ json: String) throws {
        let parsed = try MessageParser().parse(jsonString: json)
        _ = eventHandler.takeProcessingError()
        processor.process(message: parsed)
        if let message = eventHandler.takeProcessingError() {
            throw AppError.message("A2UI rejected a message: \(message)")
        }
        objectWillChange.send()
    }

    func ensureRenderable() throws {
        let surfaces = processor.surfaceGroupModel.surfacesMap.values
        guard !surfaces.isEmpty else {
            throw AppError.message("The server did not create a surface. Restart the server and check its A2UI createSurface message.")
        }
        guard surfaces.contains(where: { $0.componentsModel.components["root"] != nil }) else {
            throw AppError.message("The surface has no root component. Check that the server sent an updateComponents message with id root.")
        }
    }
}

enum AppError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let value) = self { return value }; return nil }
}

