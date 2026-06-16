import Foundation

public actor OpenAIRealtimeWebSocketClient {
    private var task: URLSessionWebSocketTask?
    private let modelID: String

    public init(modelID: String = RealtimeSessionFactory.modelID) {
        self.modelID = modelID
    }

    public func connect(apiKey: String, safetyIdentifier: String?) async throws {
        let normalizedKey = OpenAIAPIKeyValidator.normalized(apiKey)
        guard !normalizedKey.isEmpty else {
            throw RealtimeClientError.missingAPIKey
        }

        var components = URLComponents(string: "wss://api.openai.com/v1/realtime")
        components?.queryItems = [URLQueryItem(name: "model", value: modelID)]
        guard let url = components?.url else {
            throw RealtimeClientError.invalidURL
        }

        var request = URLRequest(url: url)
        request.addValue("Bearer \(normalizedKey)", forHTTPHeaderField: "Authorization")
        if let safetyIdentifier, !safetyIdentifier.isEmpty {
            request.addValue(safetyIdentifier, forHTTPHeaderField: "OpenAI-Safety-Identifier")
        }

        let webSocketTask = URLSession.shared.webSocketTask(with: request)
        self.task = webSocketTask
        webSocketTask.resume()
    }

    public func send(_ event: JSONValue) async throws {
        guard let task else {
            throw RealtimeClientError.notConnected
        }
        try await task.send(.string(event.encodedString()))
    }

    public func sendFunctionOutput(callID: String, output: ToolOutput, shouldCreateResponse: Bool = true) async throws {
        let data = try JSONEncoder().encode(output)
        let outputString = String(decoding: data, as: UTF8.self)
        try await send(.object([
            "type": .string("conversation.item.create"),
            "item": .object([
                "type": .string("function_call_output"),
                "call_id": .string(callID),
                "output": .string(outputString)
            ])
        ]))
        if shouldCreateResponse {
            try await createResponse(RealtimeSessionFactory.conciseVoiceResponseCreateEvent())
        }
    }

    public func sendInputAudioPCM16(_ data: Data) async throws {
        try await send(.object([
            "type": .string("input_audio_buffer.append"),
            "audio": .string(data.base64EncodedString())
        ]))
    }

    public func clearInputAudioBuffer() async throws {
        try await send(.object(["type": .string("input_audio_buffer.clear")]))
    }

    public func commitInputAudioBuffer() async throws {
        try await send(.object(["type": .string("input_audio_buffer.commit")]))
    }

    public func createResponse(_ event: JSONValue = RealtimeSessionFactory.conciseVoiceResponseCreateEvent()) async throws {
        try await send(event)
    }

    public func cancelResponse() async throws {
        try await send(.object(["type": .string("response.cancel")]))
    }

    public func receiveText(timeoutSeconds: UInt64 = 10) async throws -> String {
        guard let task else {
            throw RealtimeClientError.notConnected
        }

        return try await withThrowingTaskGroup(of: String.self) { group in
            group.addTask {
                let message = try await task.receive()
                return Self.text(from: message)
            }
            group.addTask {
                try await Task.sleep(nanoseconds: timeoutSeconds * 1_000_000_000)
                throw RealtimeClientError.connectionTimedOut
            }

            guard let result = try await group.next() else {
                throw RealtimeClientError.connectionTimedOut
            }
            group.cancelAll()
            return result
        }
    }

    public func messages() -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let receiveTask = Task {
                do {
                    while !Task.isCancelled {
                        guard let task else {
                            continuation.finish(throwing: RealtimeClientError.notConnected)
                            return
                        }
                        let message = try await task.receive()
                        continuation.yield(Self.text(from: message))
                    }
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { @Sendable _ in
                receiveTask.cancel()
            }
        }
    }

    public func disconnect() {
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
    }

    private static func text(from message: URLSessionWebSocketTask.Message) -> String {
        switch message {
        case .string(let value):
            return value
        case .data(let data):
            return String(decoding: data, as: UTF8.self)
        @unknown default:
            return ""
        }
    }
}

public enum RealtimeClientError: LocalizedError, Equatable {
    case connectionTimedOut
    case invalidURL
    case missingAPIKey
    case notConnected
    case serverError(String)

    public var errorDescription: String? {
        switch self {
        case .connectionTimedOut: "Timed out waiting for the Realtime API to acknowledge the session."
        case .invalidURL: "Realtime WebSocket URL could not be created."
        case .missingAPIKey: "OpenAI API key is missing."
        case .notConnected: "Realtime session is not connected."
        case .serverError(let message): message
        }
    }
}
