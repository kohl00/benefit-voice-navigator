import BenefitVoiceNavigatorCore
import AVFoundation
import Darwin
import Foundation

@main
struct BenefitVoiceNavigatorRealtimeCheck {
    static func main() async {
        do {
            if CommandLine.arguments.contains("--probe-barge-in") {
                guard let audioFile = audioFileArgument() else {
                    writeLine("Realtime barge-in probe requires --audio-file.", to: .standardError)
                    exit(2)
                }
                try await runBargeInProbe(audioFile: audioFile)
                return
            }

            if CommandLine.arguments.contains("--probe-response-instructions") {
                try await runResponseInstructionsProbe()
                return
            }

            if let audioFile = audioFileArgument() {
                try await runAudioCheck(audioFile: audioFile)
                return
            }

            writeLine("Resolving OPENAI_API_KEY...", to: .standardOutput)
            let resolution = OpenAIAPIKeyValidator.resolve(
                stored: nil,
                environment: ProcessInfo.processInfo.environment["OPENAI_API_KEY"]
            )

            guard let apiKey = resolution.key, !apiKey.isEmpty else {
                let hasStoredKey = (try? OpenAIAPIKeyStore.savedKeyExists()) ?? false
                if hasStoredKey {
                    writeLine(
                        "Realtime check skipped: a saved Keychain key exists for the packaged app, but the CLI check requires OPENAI_API_KEY to avoid a hidden macOS Keychain prompt.",
                        to: .standardError
                    )
                } else {
                    writeLine("Realtime check skipped: no OpenAI API key is configured.", to: .standardError)
                }
                exit(2)
            }

            writeLine("Using \(resolution.source.title). Connecting to \(RealtimeSessionFactory.modelID)...", to: .standardOutput)
            let client = OpenAIRealtimeWebSocketClient()
            try await client.connect(apiKey: apiKey, safetyIdentifier: "benefit-demo-realtime-check")

            writeLine("Waiting for session.created...", to: .standardOutput)
            let createdEvent = try await client.receiveText(timeoutSeconds: 10)
            try validateNoRealtimeError(createdEvent)
            let createdType = RealtimeEventParser.eventType(from: createdEvent) ?? "unknown"

            writeLine("Sending session.update...", to: .standardOutput)
            try await client.send(RealtimeSessionFactory.sessionUpdateEvent(voice: .marin))

            writeLine("Waiting for session.updated...", to: .standardOutput)
            let updatedEvent = try await client.receiveText(timeoutSeconds: 10)
            try validateNoRealtimeError(updatedEvent)
            let updatedType = RealtimeEventParser.eventType(from: updatedEvent) ?? "unknown"

            await client.disconnect()

            guard createdType == "session.created", updatedType == "session.updated" else {
                writeLine(
                    "Realtime check failed: expected session.created -> session.updated, got \(createdType) -> \(updatedType).",
                    to: .standardError
                )
                exit(1)
            }

            writeLine(
                "Realtime connection check passed: \(createdType) -> \(updatedType) using \(RealtimeSessionFactory.modelID) (\(resolution.source.title)).",
                to: .standardOutput
            )
        } catch {
            writeLine("Realtime connection check failed: \(error.localizedDescription)", to: .standardError)
            exit(1)
        }
    }

    private static func runResponseInstructionsProbe() async throws {
        writeLine("Resolving OPENAI_API_KEY...", to: .standardOutput)
        let resolution = OpenAIAPIKeyValidator.resolve(
            stored: nil,
            environment: ProcessInfo.processInfo.environment["OPENAI_API_KEY"]
        )

        guard let apiKey = resolution.key, !apiKey.isEmpty else {
            writeLine("Realtime response instructions probe skipped: OPENAI_API_KEY is required.", to: .standardError)
            exit(2)
        }

        let client = OpenAIRealtimeWebSocketClient()
        try await client.connect(apiKey: apiKey, safetyIdentifier: "benefit-demo-response-probe")

        let createdEvent = try await client.receiveText(timeoutSeconds: 10)
        try validateNoRealtimeError(createdEvent)
        try await client.send(RealtimeSessionFactory.sessionUpdateEvent(voice: .marin))
        let updatedEvent = try await client.receiveText(timeoutSeconds: 10)
        try validateNoRealtimeError(updatedEvent)

        try await client.send(.object([
            "type": .string("conversation.item.create"),
            "item": .object([
                "type": .string("message"),
                "role": .string("user"),
                "content": .array([
                    .object([
                        "type": .string("input_text"),
                        "text": .string("Say ready.")
                    ])
                ])
            ])
        ]))
        try await client.send(.object([
            "type": .string("response.create"),
            "response": .object([
                "instructions": .string("Reply with exactly one word: ready."),
                "output_modalities": .array([.string("audio")])
            ])
        ]))

        let deadline = Date().addingTimeInterval(30)
        var finalTranscript: String?
        while Date() < deadline {
            let message = try await client.receiveText(timeoutSeconds: 8)
            try validateNoRealtimeError(message)
            if let transcript = RealtimeEventParser.finalTranscript(from: message) {
                finalTranscript = transcript
                writeLine("Observed assistant transcript: \(transcript)", to: .standardOutput)
            }
            if RealtimeEventParser.isResponseDone(message) {
                break
            }
        }

        await client.disconnect()

        guard let finalTranscript,
              finalTranscript.localizedCaseInsensitiveContains("ready")
        else {
            throw RealtimeClientError.serverError("Realtime response instructions probe failed: no matching assistant transcript was observed.")
        }

        writeLine("Realtime response instructions probe passed.", to: .standardOutput)
    }

    private static func runBargeInProbe(audioFile: URL) async throws {
        writeLine("Resolving OPENAI_API_KEY...", to: .standardOutput)
        let resolution = OpenAIAPIKeyValidator.resolve(
            stored: nil,
            environment: ProcessInfo.processInfo.environment["OPENAI_API_KEY"]
        )

        guard let apiKey = resolution.key, !apiKey.isEmpty else {
            writeLine("Realtime barge-in probe skipped: OPENAI_API_KEY is required.", to: .standardError)
            exit(2)
        }

        let chunks = try loadPCM16Chunks(from: audioFile)
        writeLine("Loaded \(chunks.count) interruption chunks from \(audioFile.path).", to: .standardOutput)

        let client = OpenAIRealtimeWebSocketClient()
        try await client.connect(apiKey: apiKey, safetyIdentifier: "benefit-demo-barge-in-probe")

        let createdEvent = try await client.receiveText(timeoutSeconds: 10)
        try validateNoRealtimeError(createdEvent)
        try await client.send(RealtimeSessionFactory.sessionUpdateEvent(voice: .marin))
        let updatedEvent = try await client.receiveText(timeoutSeconds: 10)
        try validateNoRealtimeError(updatedEvent)

        try await client.send(.object([
            "type": .string("conversation.item.create"),
            "item": .object([
                "type": .string("message"),
                "role": .string("user"),
                "content": .array([
                    .object([
                        "type": .string("input_text"),
                        "text": .string("Start a long spoken count from one to forty. Keep speaking until interrupted.")
                    ])
                ])
            ])
        ]))
        try await client.send(.object([
            "type": .string("response.create"),
            "response": .object([
                "instructions": .string("Begin a long spoken count from one to forty. Keep speaking until the user interrupts."),
                "output_modalities": .array([.string("audio")])
            ])
        ]))

        var sentInterruption = false
        var sawAssistantAudio = false
        var sawSpeechStarted = false
        var sawSpeechStopped = false
        var sawCommitted = false
        var sawCancelled = false
        var transcript: String?
        var interruptionSendTask: Task<Void, Error>?
        var assistantAudioAt: Date?
        var interruptionSpeechStartedAt: Date?
        var interruptionCommittedAt: Date?
        var interruptionTranscriptAt: Date?
        var interruptionAudioFinishedAt: Date?
        let deadline = Date().addingTimeInterval(60)

        while Date() < deadline {
            let message = try await client.receiveText(timeoutSeconds: 8)
            try validateNoRealtimeError(message)

            if RealtimeEventParser.outputAudioChunk(from: message) != nil {
                sawAssistantAudio = true
                if assistantAudioAt == nil {
                    assistantAudioAt = Date()
                }
                if !sentInterruption {
                    sentInterruption = true
                    writeLine("Observed assistant audio; streaming interruption audio...", to: .standardOutput)
                    interruptionSendTask = Task {
                        for chunk in chunks {
                            try await client.sendInputAudioPCM16(chunk)
                            try await Task.sleep(nanoseconds: 20_000_000)
                        }
                        interruptionAudioFinishedAt = Date()
                        let silence = Data(repeating: 0, count: 960)
                        for _ in 0..<60 {
                            try await client.sendInputAudioPCM16(silence)
                            try await Task.sleep(nanoseconds: 20_000_000)
                        }
                    }
                }
            }

            if RealtimeEventParser.isInputSpeechStarted(message) {
                sawSpeechStarted = true
                if interruptionSpeechStartedAt == nil {
                    interruptionSpeechStartedAt = Date()
                }
                writeLine("Observed barge-in input_audio_buffer.speech_started", to: .standardOutput)
                try await client.cancelResponse()
                writeLine("Sent response.cancel after barge-in speech_started", to: .standardOutput)
            }
            if RealtimeEventParser.isInputSpeechStopped(message) {
                sawSpeechStopped = true
                writeLine("Observed barge-in input_audio_buffer.speech_stopped", to: .standardOutput)
            }
            if RealtimeEventParser.isInputAudioCommitted(message) {
                sawCommitted = true
                if interruptionCommittedAt == nil {
                    interruptionCommittedAt = Date()
                }
                writeLine("Observed barge-in input_audio_buffer.committed", to: .standardOutput)
            }
            if RealtimeEventParser.isResponseCancelled(message) {
                sawCancelled = true
                writeLine("Observed response.cancelled after barge-in", to: .standardOutput)
            }
            if let inputTranscript = RealtimeEventParser.inputAudioTranscript(from: message) {
                transcript = inputTranscript
                if interruptionTranscriptAt == nil {
                    interruptionTranscriptAt = Date()
                }
                writeLine("Observed barge-in transcript: \(inputTranscript)", to: .standardOutput)
            }

            if sawAssistantAudio,
               sawSpeechStarted,
               sawSpeechStopped,
               sawCommitted,
               transcript != nil {
                break
            }
        }

        interruptionSendTask?.cancel()
        try? await interruptionSendTask?.value
        await client.disconnect()

        guard sawAssistantAudio else {
            throw RealtimeClientError.serverError("Realtime barge-in probe failed: assistant audio never started.")
        }
        guard sawSpeechStarted else {
            throw RealtimeClientError.serverError("Realtime barge-in probe failed: no speech_started event during assistant audio.")
        }
        guard sawSpeechStopped else {
            throw RealtimeClientError.serverError("Realtime barge-in probe failed: no speech_stopped event during assistant audio.")
        }
        guard sawCommitted else {
            throw RealtimeClientError.serverError("Realtime barge-in probe failed: no committed interruption audio.")
        }
        guard let transcript, !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw RealtimeClientError.serverError("Realtime barge-in probe failed: interruption audio was not transcribed.")
        }

        if !sawCancelled {
            writeLine("No standalone response.cancelled event observed; client-side response.cancel was accepted without send error.", to: .standardOutput)
        }
        if let assistantAudioAt, let interruptionSpeechStartedAt {
            writeLine("Barge-in timing: speech_started \(formatMilliseconds(interruptionSpeechStartedAt.timeIntervalSince(assistantAudioAt))) ms after first assistant audio.", to: .standardOutput)
        }
        if let interruptionSpeechStartedAt, let interruptionCommittedAt {
            writeLine("Barge-in timing: committed \(formatMilliseconds(interruptionCommittedAt.timeIntervalSince(interruptionSpeechStartedAt))) ms after speech_started.", to: .standardOutput)
        }
        if let interruptionAudioFinishedAt, let interruptionCommittedAt {
            writeLine("Barge-in timing: committed \(formatMilliseconds(interruptionCommittedAt.timeIntervalSince(interruptionAudioFinishedAt))) ms after interruption audio file finished.", to: .standardOutput)
            writeLatencyBudget("Barge-in VAD commit", interruptionCommittedAt.timeIntervalSince(interruptionAudioFinishedAt), warningThresholdMilliseconds: 1_500)
        }
        if let interruptionSpeechStartedAt, let interruptionTranscriptAt {
            writeLine("Barge-in timing: transcript \(formatMilliseconds(interruptionTranscriptAt.timeIntervalSince(interruptionSpeechStartedAt))) ms after speech_started.", to: .standardOutput)
        }
        writeLine("Realtime barge-in probe passed using semantic VAD interruption.", to: .standardOutput)
    }

    private static func runAudioCheck(audioFile: URL) async throws {
        writeLine("Resolving OPENAI_API_KEY...", to: .standardOutput)
        let resolution = OpenAIAPIKeyValidator.resolve(
            stored: nil,
            environment: ProcessInfo.processInfo.environment["OPENAI_API_KEY"]
        )

        guard let apiKey = resolution.key, !apiKey.isEmpty else {
            writeLine("Realtime audio check skipped: OPENAI_API_KEY is required.", to: .standardError)
            exit(2)
        }

        let chunks = try loadPCM16Chunks(from: audioFile)
        writeLine("Loaded \(chunks.count) audio chunks from \(audioFile.path).", to: .standardOutput)
        writeLine("Using \(resolution.source.title). Connecting to \(RealtimeSessionFactory.modelID)...", to: .standardOutput)

        let client = OpenAIRealtimeWebSocketClient()
        try await client.connect(apiKey: apiKey, safetyIdentifier: "benefit-demo-realtime-audio-check")

        writeLine("Waiting for session.created...", to: .standardOutput)
        let createdEvent = try await client.receiveText(timeoutSeconds: 10)
        try validateNoRealtimeError(createdEvent)

        writeLine("Sending session.update with semantic VAD...", to: .standardOutput)
        try await client.send(RealtimeSessionFactory.sessionUpdateEvent(voice: .marin))

        writeLine("Waiting for session.updated...", to: .standardOutput)
        let updatedEvent = try await client.receiveText(timeoutSeconds: 10)
        try validateNoRealtimeError(updatedEvent)

        writeLine("Streaming audio chunks without manual commit/response.create...", to: .standardOutput)
        let streamStartedAt = Date()
        var audioFinishedAt: Date?
        let sendTask = Task {
            for chunk in chunks {
                try await client.sendInputAudioPCM16(chunk)
                try await Task.sleep(nanoseconds: 20_000_000)
            }
            audioFinishedAt = Date()
            let silence = Data(repeating: 0, count: 960)
            for _ in 0..<60 {
                try await client.sendInputAudioPCM16(silence)
                try await Task.sleep(nanoseconds: 20_000_000)
            }
        }

        var sawSpeechStarted = false
        var sawSpeechStopped = false
        var sawCommitted = false
        var sawResponseDone = false
        var transcript: String?
        var finalTranscript: String?
        var functionCalls: [RealtimeFunctionCall] = []
        var speechStartedAt: Date?
        var speechStoppedAt: Date?
        var committedAt: Date?
        var transcriptAt: Date?
        var firstOutputAt: Date?
        let deadline = Date().addingTimeInterval(75)

        while Date() < deadline {
            let message = try await client.receiveText(timeoutSeconds: 8)
            try validateNoRealtimeError(message)
            let eventType = RealtimeEventParser.eventType(from: message) ?? "unknown"
            if eventType == "response.done" {
                sawResponseDone = true
            }

            if RealtimeEventParser.isInputSpeechStarted(message) {
                sawSpeechStarted = true
                if speechStartedAt == nil {
                    speechStartedAt = Date()
                }
                writeLine("Observed input_audio_buffer.speech_started", to: .standardOutput)
            } else if RealtimeEventParser.isInputSpeechStopped(message) {
                sawSpeechStopped = true
                if speechStoppedAt == nil {
                    speechStoppedAt = Date()
                }
                writeLine("Observed input_audio_buffer.speech_stopped", to: .standardOutput)
            } else if RealtimeEventParser.isInputAudioCommitted(message) {
                sawCommitted = true
                if committedAt == nil {
                    committedAt = Date()
                }
                writeLine("Observed input_audio_buffer.committed", to: .standardOutput)
            } else if let inputTranscript = RealtimeEventParser.inputAudioTranscript(from: message) {
                transcript = inputTranscript
                if transcriptAt == nil {
                    transcriptAt = Date()
                }
                writeLine("Observed input transcript: \(inputTranscript)", to: .standardOutput)
            } else if let assistantTranscript = RealtimeEventParser.finalTranscript(from: message) {
                finalTranscript = assistantTranscript
                if firstOutputAt == nil {
                    firstOutputAt = Date()
                }
                writeLine("Observed assistant transcript: \(assistantTranscript)", to: .standardOutput)
            }

            let calls = RealtimeEventParser.functionCalls(from: message)
            if !calls.isEmpty {
                functionCalls.append(contentsOf: calls)
                if firstOutputAt == nil {
                    firstOutputAt = Date()
                }
                let callNames = calls.map(\.name).joined(separator: ", ")
                writeLine("Observed function call(s): \(callNames)", to: .standardOutput)
            }

            if sawResponseDone,
               sawSpeechStarted,
               sawSpeechStopped,
               sawCommitted,
               transcript != nil,
               (finalTranscript != nil || !functionCalls.isEmpty) {
                break
            }
        }

        sendTask.cancel()
        await client.disconnect()

        guard sawSpeechStarted else {
            throw RealtimeClientError.serverError("Realtime audio check failed: no speech_started event was observed.")
        }
        guard sawSpeechStopped else {
            throw RealtimeClientError.serverError("Realtime audio check failed: no speech_stopped event was observed.")
        }
        guard sawCommitted else {
            throw RealtimeClientError.serverError("Realtime audio check failed: no input_audio_buffer.committed event was observed.")
        }
        guard let transcript, !transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw RealtimeClientError.serverError("Realtime audio check failed: no input transcript was observed.")
        }
        guard finalTranscript != nil || !functionCalls.isEmpty else {
            throw RealtimeClientError.serverError("Realtime audio check failed: no assistant output or function call was observed.")
        }

        if let speechStartedAt {
            writeLine("Realtime timing: speech_started \(formatMilliseconds(speechStartedAt.timeIntervalSince(streamStartedAt))) ms after audio stream start.", to: .standardOutput)
        }
        if let audioFinishedAt, let speechStoppedAt {
            writeLine("Realtime timing: speech_stopped \(formatMilliseconds(speechStoppedAt.timeIntervalSince(audioFinishedAt))) ms after audio file stream finished.", to: .standardOutput)
        }
        if let speechStoppedAt, let committedAt {
            writeLine("Realtime timing: committed \(formatMilliseconds(committedAt.timeIntervalSince(speechStoppedAt))) ms after speech_stopped.", to: .standardOutput)
            writeLatencyBudget("Realtime VAD commit", committedAt.timeIntervalSince(speechStoppedAt), warningThresholdMilliseconds: 500)
        }
        if let committedAt, let firstOutputAt {
            writeLine("Realtime timing: first model output \(formatMilliseconds(firstOutputAt.timeIntervalSince(committedAt))) ms after commit.", to: .standardOutput)
            writeLatencyBudget("Realtime first model output", firstOutputAt.timeIntervalSince(committedAt), warningThresholdMilliseconds: 1_500)
        }
        if let speechStartedAt, let transcriptAt {
            writeLine("Realtime timing: transcript \(formatMilliseconds(transcriptAt.timeIntervalSince(speechStartedAt))) ms after speech_started.", to: .standardOutput)
        }
        writeLine("Realtime audio check passed using semantic VAD.", to: .standardOutput)
    }

    private static func audioFileArgument() -> URL? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--audio-file"),
              arguments.indices.contains(index + 1)
        else {
            return nil
        }
        return URL(fileURLWithPath: arguments[index + 1])
    }

    private static func loadPCM16Chunks(from url: URL) throws -> [Data] {
        let file = try AVAudioFile(forReading: url)
        let inputFormat = file.processingFormat
        guard let inputBuffer = AVAudioPCMBuffer(
            pcmFormat: inputFormat,
            frameCapacity: AVAudioFrameCount(file.length)
        ) else {
            throw RealtimeClientError.serverError("Could not allocate input audio buffer.")
        }
        try file.read(into: inputBuffer)

        guard let outputFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: 24_000,
            channels: 1,
            interleaved: false
        ),
              let converter = AVAudioConverter(from: inputFormat, to: outputFormat)
        else {
            throw RealtimeClientError.serverError("Could not create audio converter.")
        }

        let ratio = outputFormat.sampleRate / inputFormat.sampleRate
        let outputCapacity = max(AVAudioFrameCount(Double(inputBuffer.frameLength) * ratio) + 1, 1)
        guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: outputCapacity) else {
            throw RealtimeClientError.serverError("Could not allocate output audio buffer.")
        }

        var didProvideInput = false
        let inputBlock: AVAudioConverterInputBlock = { _, status in
            if didProvideInput {
                status.pointee = .noDataNow
                return nil
            }
            didProvideInput = true
            status.pointee = .haveData
            return inputBuffer
        }

        var conversionError: NSError?
        converter.convert(to: outputBuffer, error: &conversionError, withInputFrom: inputBlock)
        if let conversionError {
            throw conversionError
        }

        guard let channelData = outputBuffer.int16ChannelData,
              outputBuffer.frameLength > 0
        else {
            throw RealtimeClientError.serverError("Converted audio did not contain PCM16 samples.")
        }

        let byteCount = Int(outputBuffer.frameLength) * MemoryLayout<Int16>.size
        let pcm = Data(bytes: channelData[0], count: byteCount)
        let chunkSize = 960
        var chunks: [Data] = []
        var offset = 0
        while offset < pcm.count {
            let end = min(offset + chunkSize, pcm.count)
            chunks.append(pcm.subdata(in: offset..<end))
            offset = end
        }
        return chunks
    }

    private static func validateNoRealtimeError(_ event: String) throws {
        if RealtimeEventParser.errorCode(from: event) == "response_cancel_not_active" {
            writeLine("Ignoring response_cancel_not_active after interruption.", to: .standardOutput)
            return
        }
        if let errorMessage = RealtimeEventParser.errorMessage(from: event) {
            throw RealtimeClientError.serverError(errorMessage)
        }
    }

    private static func formatMilliseconds(_ interval: TimeInterval) -> String {
        String(format: "%.0f", max(interval, 0) * 1_000)
    }

    private static func writeLatencyBudget(_ label: String, _ interval: TimeInterval, warningThresholdMilliseconds: Double) {
        let milliseconds = max(interval, 0) * 1_000
        let status = milliseconds <= warningThresholdMilliseconds ? "ok" : "slow"
        writeLine(
            "\(label) latency \(status): \(String(format: "%.0f", milliseconds)) ms (warning threshold \(String(format: "%.0f", warningThresholdMilliseconds)) ms).",
            to: .standardOutput
        )
    }

    private static func writeLine(_ message: String, to handle: FileHandle) {
        handle.write(Data((message + "\n").utf8))
    }
}
