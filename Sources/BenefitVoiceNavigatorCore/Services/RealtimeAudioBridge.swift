import AVFoundation
import Foundation

public final class RealtimeAudioSendPipeline: @unchecked Sendable {
    public let chunks: AsyncStream<Data>
    private let continuation: AsyncStream<Data>.Continuation

    public init(bufferingNewest: Int = 24) {
        var continuation: AsyncStream<Data>.Continuation?
        self.chunks = AsyncStream<Data>(bufferingPolicy: .bufferingNewest(max(bufferingNewest, 1))) {
            continuation = $0
        }
        self.continuation = continuation!
    }

    public func enqueue(_ data: Data) {
        guard !data.isEmpty else { return }
        continuation.yield(data)
    }

    public func finish() {
        continuation.finish()
    }
}

public struct RealtimeMicUplinkPolicy: Equatable, Sendable {
    public let voiceProcessingEnabled: Bool
    public let assistantOutputActive: Bool

    public init(voiceProcessingEnabled: Bool, assistantOutputActive: Bool) {
        self.voiceProcessingEnabled = voiceProcessingEnabled
        self.assistantOutputActive = assistantOutputActive
    }

    public var shouldSendMicChunk: Bool {
        voiceProcessingEnabled || !assistantOutputActive
    }
}

public final class RealtimeMicUplinkGate: @unchecked Sendable {
    private let lock = NSLock()
    private var voiceProcessingEnabled = true
    private var assistantOutputActive = false

    public init() {}

    public func setVoiceProcessingEnabled(_ enabled: Bool) {
        lock.lock()
        voiceProcessingEnabled = enabled
        lock.unlock()
    }

    public func setAssistantOutputActive(_ active: Bool) {
        lock.lock()
        assistantOutputActive = active
        lock.unlock()
    }

    public func shouldSendMicChunk() -> Bool {
        lock.lock()
        let policy = RealtimeMicUplinkPolicy(
            voiceProcessingEnabled: voiceProcessingEnabled,
            assistantOutputActive: assistantOutputActive
        )
        lock.unlock()
        return policy.shouldSendMicChunk
    }
}

public struct RealtimeMicrophoneCaptureInfo: Equatable, Sendable {
    public let inputSampleRate: Double
    public let inputChannelCount: UInt32
    public let outputSampleRate: Double
    public let voiceProcessingEnabled: Bool
    public let inputDeviceName: String?

    public var summary: String {
        let device = inputDeviceName?.isEmpty == false ? inputDeviceName! : "default input"
        let voiceProcessing = voiceProcessingEnabled ? "on" : "off"
        return "\(device), input \(Int(inputSampleRate)) Hz/\(inputChannelCount) ch -> PCM16 \(Int(outputSampleRate)) Hz mono, voice processing \(voiceProcessing)"
    }
}

public struct RealtimeMicrophoneChunkStats: Equatable, Sendable {
    public let chunkIndex: Int
    public let byteCount: Int
    public let peakLevel: Double
    public let rmsLevel: Double

    public init(chunkIndex: Int, byteCount: Int, peakLevel: Double, rmsLevel: Double) {
        self.chunkIndex = chunkIndex
        self.byteCount = byteCount
        self.peakLevel = peakLevel
        self.rmsLevel = rmsLevel
    }

    public var isLikelySpeech: Bool {
        peakLevel >= 0.03 || rmsLevel >= 0.01
    }

    public var isDigitalSilence: Bool {
        peakLevel <= 0.0001 && rmsLevel <= 0.0001
    }

    public var shouldReportForDiagnostics: Bool {
        isLikelySpeech || chunkIndex <= 10 || chunkIndex.isMultiple(of: 25)
    }

    public var summary: String {
        "chunk \(chunkIndex), \(byteCount) bytes, peak \(Self.percent(peakLevel)), rms \(Self.percent(rmsLevel))"
    }

    private static func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}

public enum RealtimeMicrophonePermissionResult: Equatable, Sendable {
    case granted
    case denied
    case timedOut
}

public final class RealtimeMicrophoneStreamer {
    private let engine: AVAudioEngine
    private let outputFormat: AVAudioFormat
    private var converter: AVAudioConverter?
    private var inputFormat: AVAudioFormat?
    private var chunkIndex = 0
    private var isTapInstalled = false

    public var onPCM16Chunk: ((Data) -> Void)?
    public var onChunkStats: ((RealtimeMicrophoneChunkStats) -> Void)?

    public init(engine: AVAudioEngine = AVAudioEngine()) {
        self.engine = engine
        self.outputFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: 24_000,
            channels: 1,
            interleaved: false
        )!
    }

    public func requestMicrophoneAccessIfNeeded(timeoutSeconds: TimeInterval = 3) async -> RealtimeMicrophonePermissionResult {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            return .granted
        case .denied:
            return .denied
        case .undetermined:
            return await requestAudioApplicationPermission(timeoutSeconds: timeoutSeconds)
        @unknown default:
            return .denied
        }
    }

    @discardableResult
    public func start(useVoiceProcessing: Bool = false) throws -> RealtimeMicrophoneCaptureInfo {
        let inputNode = engine.inputNode
        try inputNode.setVoiceProcessingEnabled(useVoiceProcessing)
        let format = inputNode.outputFormat(forBus: 0)
        inputFormat = format
        converter = AVAudioConverter(from: format, to: outputFormat)
        chunkIndex = 0

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
            self?.handle(buffer)
        }
        isTapInstalled = true

        engine.prepare()
        try engine.start()

        return RealtimeMicrophoneCaptureInfo(
            inputSampleRate: format.sampleRate,
            inputChannelCount: format.channelCount,
            outputSampleRate: outputFormat.sampleRate,
            voiceProcessingEnabled: useVoiceProcessing,
            inputDeviceName: AVCaptureDevice.default(for: .audio)?.localizedName
        )
    }

    public func stop() {
        if isTapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            isTapInstalled = false
        }
        if engine.isRunning {
            engine.stop()
        }
        converter = nil
        inputFormat = nil
        chunkIndex = 0
        onPCM16Chunk = nil
        onChunkStats = nil
    }

    private func handle(_ buffer: AVAudioPCMBuffer) {
        guard let converter else { return }

        let ratio = outputFormat.sampleRate / buffer.format.sampleRate
        let capacity = max(AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 1, 1)
        guard let converted = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: capacity) else { return }

        var didProvideInput = false
        let inputBlock: AVAudioConverterInputBlock = { _, status in
            if didProvideInput {
                status.pointee = .noDataNow
                return nil
            }
            didProvideInput = true
            status.pointee = .haveData
            return buffer
        }

        var error: NSError?
        converter.convert(to: converted, error: &error, withInputFrom: inputBlock)
        guard error == nil,
              let channelData = converted.int16ChannelData,
              converted.frameLength > 0
        else {
            return
        }

        let byteCount = Int(converted.frameLength) * MemoryLayout<Int16>.size
        let data = Data(bytes: channelData[0], count: byteCount)
        chunkIndex += 1
        let stats = Self.stats(for: data, chunkIndex: chunkIndex)
        if stats.shouldReportForDiagnostics {
            onChunkStats?(stats)
        }
        onPCM16Chunk?(data)
    }

    private static func stats(for data: Data, chunkIndex: Int) -> RealtimeMicrophoneChunkStats {
        var peak = 0.0
        var sumSquares = 0.0
        var sampleCount = 0

        data.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress else { return }
            let samples = baseAddress.assumingMemoryBound(to: Int16.self)
            sampleCount = data.count / MemoryLayout<Int16>.size
            for index in 0..<sampleCount {
                let normalized = Double(samples[index]) / Double(Int16.max)
                let magnitude = abs(normalized)
                peak = max(peak, magnitude)
                sumSquares += normalized * normalized
            }
        }

        let rms = sampleCount > 0 ? sqrt(sumSquares / Double(sampleCount)) : 0
        return RealtimeMicrophoneChunkStats(
            chunkIndex: chunkIndex,
            byteCount: data.count,
            peakLevel: peak,
            rmsLevel: rms
        )
    }

    private func requestAudioApplicationPermission(timeoutSeconds: TimeInterval) async -> RealtimeMicrophonePermissionResult {
        await withCheckedContinuation { continuation in
            let gate = RealtimeMicrophonePermissionContinuation(continuation: continuation)
            AVAudioApplication.requestRecordPermission { granted in
                gate.resume(granted ? .granted : .denied)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + timeoutSeconds) {
                gate.resume(.timedOut)
            }
        }
    }
}

public enum RealtimeAudioBridgeError: LocalizedError, Equatable {
    case microphonePermissionDenied
    case microphonePermissionTimedOut
    case microphoneCaptureTimedOut

    public var errorDescription: String? {
        switch self {
        case .microphonePermissionDenied:
            "Microphone access is required for a live Realtime voice session."
        case .microphonePermissionTimedOut:
            "macOS did not return a microphone permission decision. Check System Settings > Privacy & Security > Microphone for Benefit Voice Navigator, then start voice again."
        case .microphoneCaptureTimedOut:
            "Microphone permission is not enough: AVAudioEngine did not produce input audio buffers. Check the selected macOS input device, then start voice again."
        }
    }
}

private final class RealtimeMicrophonePermissionContinuation: @unchecked Sendable {
    private let lock = NSLock()
    private var didResume = false
    private let continuation: CheckedContinuation<RealtimeMicrophonePermissionResult, Never>

    init(continuation: CheckedContinuation<RealtimeMicrophonePermissionResult, Never>) {
        self.continuation = continuation
    }

    func resume(_ result: RealtimeMicrophonePermissionResult) {
        lock.lock()
        defer { lock.unlock() }
        guard !didResume else { return }
        didResume = true
        continuation.resume(returning: result)
    }
}

public final class RealtimeAudioPlayer {
    private let engine: AVAudioEngine
    private let player = AVAudioPlayerNode()
    private let format: AVAudioFormat
    private let minimumBufferedOutputBytes = 24_000 * MemoryLayout<Int16>.size / 8
    private var pendingOutputPCM16 = Data()
    private var playbackTracker = RealtimeOutputAudioPlaybackTracker(sampleRate: 24_000)

    public init(engine: AVAudioEngine = AVAudioEngine()) {
        self.engine = engine
        self.format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 24_000,
            channels: 1,
            interleaved: false
        )!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    public func setVoiceProcessingEnabled(_ enabled: Bool) throws {
        try engine.outputNode.setVoiceProcessingEnabled(enabled)
    }

    public func start() throws {
        if !engine.isRunning {
            try engine.start()
        }
        if !player.isPlaying {
            player.play()
        }
    }

    public func enqueuePCM16(_ data: Data) {
        schedulePCM16(data)
    }

    public func enqueueOutputAudio(_ chunk: RealtimeOutputAudioChunk) {
        playbackTracker.noteOutputAudioChunk(chunk)
        playbackTracker.markPlaybackStarted()
        pendingOutputPCM16.append(chunk.data)
        if pendingOutputPCM16.count >= minimumBufferedOutputBytes {
            flushPendingOutputAudio()
        }
    }

    public func flushPendingOutputAudio() {
        guard !pendingOutputPCM16.isEmpty else { return }
        let data = pendingOutputPCM16
        pendingOutputPCM16.removeAll(keepingCapacity: true)
        schedulePCM16(data)
    }

    private func schedulePCM16(_ data: Data) {
        guard !data.isEmpty else { return }
        let frameCount = AVAudioFrameCount(data.count / MemoryLayout<Int16>.size)
        guard frameCount > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channelData = buffer.floatChannelData
        else {
            return
        }

        buffer.frameLength = frameCount
        data.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress else { return }
            let samples = baseAddress.assumingMemoryBound(to: Int16.self)
            for index in 0..<Int(frameCount) {
                channelData[0][index] = Float(samples[index]) / Float(Int16.max)
            }
        }
        player.scheduleBuffer(buffer)
    }

    public func interruptPlayback() -> RealtimeOutputAudioInterruption? {
        let interruption = playbackTracker.interruption()
        pendingOutputPCM16.removeAll(keepingCapacity: true)
        player.stop()
        player.reset()
        if engine.isRunning {
            player.play()
        }
        return interruption
    }

    public func resetPlaybackTracking() {
        pendingOutputPCM16.removeAll(keepingCapacity: true)
        playbackTracker.reset()
    }

    public func remainingPlaybackMilliseconds() -> Int {
        let pendingMilliseconds = pendingOutputPCM16.count * 1_000 / (24_000 * MemoryLayout<Int16>.size)
        return playbackTracker.remainingAudioMilliseconds()
            + pendingMilliseconds
    }

    public func stop() {
        pendingOutputPCM16.removeAll(keepingCapacity: true)
        player.stop()
        engine.stop()
        playbackTracker.reset()
    }
}
