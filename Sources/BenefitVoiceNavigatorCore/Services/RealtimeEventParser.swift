import Foundation

public struct RealtimeFunctionCall: Equatable, Sendable {
    public let callID: String
    public let name: String
    public let arguments: [String: JSONValue]
}

public struct RealtimeOutputAudioChunk: Equatable, Sendable {
    public let itemID: String
    public let contentIndex: Int
    public let data: Data

    public init(itemID: String, contentIndex: Int, data: Data) {
        self.itemID = itemID
        self.contentIndex = contentIndex
        self.data = data
    }

    public func durationMilliseconds(sampleRate: Double) -> Int {
        guard sampleRate > 0 else { return 0 }
        let frames = Double(data.count) / Double(MemoryLayout<Int16>.size)
        return max(Int((frames / sampleRate) * 1_000), 0)
    }
}

public struct RealtimeOutputAudioInterruption: Equatable, Sendable {
    public let itemID: String
    public let contentIndex: Int
    public let audioEndMilliseconds: Int

    public init(itemID: String, contentIndex: Int, audioEndMilliseconds: Int) {
        self.itemID = itemID
        self.contentIndex = contentIndex
        self.audioEndMilliseconds = max(audioEndMilliseconds, 0)
    }

    public func truncateEvent() -> JSONValue {
        .object([
            "type": .string("conversation.item.truncate"),
            "item_id": .string(itemID),
            "content_index": .number(Double(contentIndex)),
            "audio_end_ms": .number(Double(audioEndMilliseconds))
        ])
    }
}

public struct RealtimeOutputAudioPlaybackTracker: Equatable, Sendable {
    private let sampleRate: Double
    private var currentItemID: String?
    private var currentContentIndex: Int = 0
    private var queuedAudioMilliseconds: Int = 0
    private var playbackStartedAt: Date?

    public init(sampleRate: Double = 24_000) {
        self.sampleRate = sampleRate
    }

    public mutating func noteOutputAudioChunk(_ chunk: RealtimeOutputAudioChunk) {
        if currentItemID != chunk.itemID || currentContentIndex != chunk.contentIndex {
            currentItemID = chunk.itemID
            currentContentIndex = chunk.contentIndex
            queuedAudioMilliseconds = 0
            playbackStartedAt = nil
        }
        queuedAudioMilliseconds += chunk.durationMilliseconds(sampleRate: sampleRate)
    }

    public mutating func markPlaybackStarted(at date: Date = Date()) {
        if playbackStartedAt == nil, currentItemID != nil {
            playbackStartedAt = date
        }
    }

    public func playedAudioMilliseconds(at date: Date = Date()) -> Int {
        guard let playbackStartedAt else { return 0 }
        let elapsed = Int(max(date.timeIntervalSince(playbackStartedAt), 0) * 1_000)
        return min(elapsed, queuedAudioMilliseconds)
    }

    public func remainingAudioMilliseconds(at date: Date = Date()) -> Int {
        max(queuedAudioMilliseconds - playedAudioMilliseconds(at: date), 0)
    }

    public mutating func interruption(at date: Date = Date()) -> RealtimeOutputAudioInterruption? {
        guard let currentItemID else { return nil }
        let interruption = RealtimeOutputAudioInterruption(
            itemID: currentItemID,
            contentIndex: currentContentIndex,
            audioEndMilliseconds: playedAudioMilliseconds(at: date)
        )
        reset()
        return interruption
    }

    public mutating func reset() {
        currentItemID = nil
        currentContentIndex = 0
        queuedAudioMilliseconds = 0
        playbackStartedAt = nil
    }
}

public enum RealtimeEventParser {
    public static func eventType(from rawMessage: String) -> String? {
        JSONValue.parseObject(from: rawMessage)?["type"]?.stringValue
    }

    public static func errorMessage(from rawMessage: String) -> String? {
        guard let event = JSONValue.parseObject(from: rawMessage),
              event["type"]?.stringValue == "error"
        else {
            return nil
        }

        if let errorObject = event["error"]?.objectValue {
            let code = errorObject["code"]?.stringValue
            let message = errorObject["message"]?.stringValue ?? "Realtime API returned an error."
            if let code, !code.isEmpty {
                return "\(message) (\(code))"
            }
            return message
        }

        return event["message"]?.stringValue ?? "Realtime API returned an error."
    }

    public static func errorCode(from rawMessage: String) -> String? {
        guard let event = JSONValue.parseObject(from: rawMessage),
              event["type"]?.stringValue == "error"
        else {
            return nil
        }

        return event["error"]?.objectValue?["code"]?.stringValue
    }

    public static func functionCalls(from rawMessage: String) -> [RealtimeFunctionCall] {
        guard let event = JSONValue.parseObject(from: rawMessage),
              event["type"]?.stringValue == "response.done",
              let response = event["response"]?.objectValue,
              let output = response["output"]?.arrayValue
        else {
            return []
        }

        return output.compactMap { item in
            guard let object = item.objectValue,
                  object["type"]?.stringValue == "function_call",
                  let callID = object["call_id"]?.stringValue,
                  let name = object["name"]?.stringValue,
                  let argumentString = object["arguments"]?.stringValue
            else {
                return nil
            }

            return RealtimeFunctionCall(
                callID: callID,
                name: name,
                arguments: JSONValue.parseObject(from: argumentString) ?? [:]
            )
        }
    }

    public static func transcriptDelta(from rawMessage: String) -> String? {
        guard let event = JSONValue.parseObject(from: rawMessage),
              let type = event["type"]?.stringValue
        else {
            return nil
        }

        switch type {
        case "response.output_audio_transcript.delta", "response.output_text.delta":
            return event["delta"]?.stringValue
        default:
            return nil
        }
    }

    public static func outputAudioDelta(from rawMessage: String) -> Data? {
        outputAudioChunk(from: rawMessage)?.data
    }

    public static func outputAudioChunk(from rawMessage: String) -> RealtimeOutputAudioChunk? {
        guard let event = JSONValue.parseObject(from: rawMessage),
              event["type"]?.stringValue == "response.output_audio.delta",
              let itemID = event["item_id"]?.stringValue,
              let contentIndex = event["content_index"]?.intValue,
              let delta = event["delta"]?.stringValue
        else {
            return nil
        }
        guard let data = Data(base64Encoded: delta) else { return nil }
        return RealtimeOutputAudioChunk(itemID: itemID, contentIndex: contentIndex, data: data)
    }

    public static func isInputSpeechStarted(_ rawMessage: String) -> Bool {
        eventType(from: rawMessage) == "input_audio_buffer.speech_started"
    }

    public static func isInputSpeechStopped(_ rawMessage: String) -> Bool {
        eventType(from: rawMessage) == "input_audio_buffer.speech_stopped"
    }

    public static func isInputAudioCommitted(_ rawMessage: String) -> Bool {
        eventType(from: rawMessage) == "input_audio_buffer.committed"
    }

    public static func isOutputAudioDone(_ rawMessage: String) -> Bool {
        eventType(from: rawMessage) == "response.output_audio.done"
    }

    public static func inputAudioTranscript(from rawMessage: String) -> String? {
        guard let event = JSONValue.parseObject(from: rawMessage),
              event["type"]?.stringValue == "conversation.item.input_audio_transcription.completed"
        else {
            return nil
        }

        return event["transcript"]?.stringValue
    }

    public static func isResponseDone(_ rawMessage: String) -> Bool {
        eventType(from: rawMessage) == "response.done"
    }

    public static func isResponseStarted(_ rawMessage: String) -> Bool {
        eventType(from: rawMessage) == "response.created"
    }

    public static func isResponseCancelled(_ rawMessage: String) -> Bool {
        eventType(from: rawMessage) == "response.cancelled"
    }

    public static func finalTranscript(from rawMessage: String) -> String? {
        guard let event = JSONValue.parseObject(from: rawMessage),
              event["type"]?.stringValue == "response.done",
              let response = event["response"]?.objectValue,
              let output = response["output"]?.arrayValue
        else {
            return nil
        }

        var parts: [String] = []

        for item in output {
            guard let object = item.objectValue,
                  object["type"]?.stringValue == "message",
                  let content = object["content"]?.arrayValue
            else {
                continue
            }

            for contentPart in content {
                guard let contentObject = contentPart.objectValue,
                      let type = contentObject["type"]?.stringValue
                else {
                    continue
                }

                if type == "output_text", let text = contentObject["text"]?.stringValue {
                    parts.append(text)
                }
                if type == "output_audio", let transcript = contentObject["transcript"]?.stringValue {
                    parts.append(transcript)
                }
            }
        }

        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }
}
