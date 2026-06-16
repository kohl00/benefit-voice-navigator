import Combine
import AVFoundation
import Foundation

private struct OpenAIKeySourceSnapshot: Sendable {
    let source: OpenAIAPIKeySource
    let errorMessage: String?
}

private struct ClosedRoutedCallSnapshot: Sendable {
    let selectedProcedureCode: Procedure.ID?
    let coverageResult: CoverageRule?
    let callNoteDraft: String
    let appendedCallNotes: [String]
    let copiedWrapUpPacket: String?
    let queuedEscalationReason: String?
}

@MainActor
public final class NavigatorStore: ObservableObject {
    @Published public var members: [MemberProfile]
    @Published public var procedures: [Procedure]
    @Published public var selectedMemberID: MemberProfile.ID?
    @Published public var selectedProcedureCode: String?
    @Published public var activeSection: BenefitSection
    @Published public var appNavigationRequest: AppNavigationRequest?
    @Published public var coverageResult: CoverageRule?
    @Published public var transcript: [CallTranscriptEntry]
    @Published public var auditEvents: [AuditEvent]
    @Published public var callNoteDraft: String
    @Published public var appendedCallNotes: [String]
    @Published public var voiceStatus: VoiceSessionStatus
    @Published public var selectedRealtimeVoice: RealtimeVoice {
        didSet {
            UserDefaults.standard.set(selectedRealtimeVoice.id, forKey: Self.realtimeVoiceDefaultsKey)
        }
    }
    @Published public var isRunningDemo: Bool
    @Published public var searchText: String
    @Published public var pendingAssistantText: String
    @Published public var realtimeTurnCaptureState: RealtimeTurnCaptureState
    @Published public var realtimeMicInputSummary: String
    @Published public var realtimeSpeechDetectionSummary: String
    @Published public var realtimeLastTurnSummary: String
    @Published public var openAIKeySource: OpenAIAPIKeySource
    @Published public var realtimeConnectionCheck: RealtimeConnectionCheckResult
    @Published public var pendingOpenAIAPIKey: String
    @Published public var keyManagementMessage: String
    @Published public var copiedMemberAnswer: String?
    @Published public var copiedCallNote: String?
    @Published public var copiedTalkTrack: String?
    @Published public var copiedEscalationHandoff: String?
    @Published public var copiedWrapUpPacket: String?
    @Published public var queuedEscalationReason: String?
    @Published public var demoStage: DemoWorkflowStage
    @Published public var lastVoicePromptRehearsal: VoicePromptRehearsalReceipt?
    @Published public var closedRoutedCallIDs: Set<MemberProfile.ID>

    private var realtimeClient: OpenAIRealtimeWebSocketClient?
    private var realtimeListenTask: Task<Void, Never>?
    private var realtimeAudioSendTask: Task<Void, Error>?
    private var realtimeAudioSendPipeline: RealtimeAudioSendPipeline?
    private var realtimePlaybackDrainTask: Task<Void, Never>?
    private var realtimeDeferredResponseTask: Task<Void, Never>?
    private var realtimeDeferredResponseRetryCount = 0
    private var realtimeAssistantResponseActive = false
    private var realtimeAssistantAudioOutputActive = false
    private var realtimeMicrophonePreflightPassed = false
    private var realtimeMicrophoneVoiceProcessingEnabled = true
    private var realtimeDidLogNonSilentMicAudio = false
    private var realtimeDidLogSilentMicWarning = false
    private var realtimeLastMicLevelLogChunk = 0
    private var realtimeSpeechStartedAt: Date?
    private var realtimeSpeechStoppedAt: Date?
    private var realtimeAudioCommittedAt: Date?
    private var realtimeFirstOutputAt: Date?
    private var realtimeAssistantOutputStartedAt: Date?
    private let realtimeAudioEngine = AVAudioEngine()
    private lazy var microphoneStreamer = RealtimeMicrophoneStreamer(engine: realtimeAudioEngine)
    private lazy var audioPlayer = RealtimeAudioPlayer(engine: realtimeAudioEngine)
    private let realtimeMicUplinkGate = RealtimeMicUplinkGate()
    private let demoListeningPauseNanoseconds: UInt64 = 300_000_000
    private let demoStagePauseNanoseconds: UInt64 = 650_000_000
    private static let realtimeVoiceDefaultsKey = "BenefitVoiceNavigator.realtimeVoice"
    private var closedRoutedCallSnapshots: [MemberProfile.ID: ClosedRoutedCallSnapshot]

    public init() {
        self.members = SampleData.members
        self.procedures = SampleData.procedures
        self.selectedMemberID = SampleData.members.first?.id
        self.selectedProcedureCode = SampleData.procedures.first?.code
        self.activeSection = .overview
        self.appNavigationRequest = nil
        self.coverageResult = nil
        self.transcript = [
            CallTranscriptEntry(role: .system, text: "Synthetic benefits demo. No real member data is loaded.")
        ]
        self.auditEvents = [
            AuditEvent(title: "Demo initialized", detail: "Mock Benefits Navigator data loaded.", status: .info)
        ]
        self.callNoteDraft = ""
        self.appendedCallNotes = []
        self.voiceStatus = .idle
        self.selectedRealtimeVoice = Self.storedRealtimeVoice()
        self.isRunningDemo = false
        self.searchText = ""
        self.pendingAssistantText = ""
        self.realtimeTurnCaptureState = .idle
        self.realtimeMicInputSummary = "Mic idle."
        self.realtimeSpeechDetectionSummary = "Realtime has not heard speech."
        self.realtimeLastTurnSummary = "No live turn yet."
        self.openAIKeySource = .missing
        self.realtimeConnectionCheck = Self.initialRealtimeConnectionCheck()
        self.pendingOpenAIAPIKey = ""
        self.keyManagementMessage = ""
        self.copiedMemberAnswer = nil
        self.copiedCallNote = nil
        self.copiedTalkTrack = nil
        self.copiedEscalationHandoff = nil
        self.copiedWrapUpPacket = nil
        self.queuedEscalationReason = nil
        self.demoStage = .idle
        self.lastVoicePromptRehearsal = nil
        self.closedRoutedCallIDs = []
        self.closedRoutedCallSnapshots = [:]
    }

    private static func storedRealtimeVoice() -> RealtimeVoice {
        guard let storedVoiceID = UserDefaults.standard.string(forKey: realtimeVoiceDefaultsKey),
              let storedVoice = RealtimeVoice(rawValue: storedVoiceID)
        else {
            return .marin
        }
        return storedVoice
    }

    private static func initialRealtimeConnectionCheck() -> RealtimeConnectionCheckResult {
        RealtimeConnectionCheckResult(
            state: .notRun,
            title: "Session not checked",
            detail: "Run a non-audio Realtime check before starting the mic.",
            systemImage: "network"
        )
    }

    public var canChangeRealtimeVoice: Bool {
        switch voiceStatus {
        case .connecting, .live:
            return false
        case .idle, .mock, .failed:
            return true
        }
    }

    public var isCheckingRealtimeConnection: Bool {
        realtimeConnectionCheck.state == .checking
    }

    public var canRunRealtimeConnectionCheck: Bool {
        guard openAIKeySource.hasUsableKey, !isCheckingRealtimeConnection else {
            return false
        }

        switch voiceStatus {
        case .connecting, .live:
            return false
        case .idle, .mock, .failed:
            return true
        }
    }

    public var realtimeTurnStatusHelp: String {
        switch realtimeTurnCaptureState {
        case .idle:
            return "The live session is connected and ready for speech."
        case .starting:
            return "macOS microphone access is being verified and the audio engine is starting."
        case .recording:
            return "Microphone audio is streaming continuously. Realtime VAD will detect speech and respond."
        case .sending:
            return "Realtime is accepting the current user audio."
        case .waitingForAssistant:
            return "The assistant is responding."
        case .failed(let message):
            return message
        }
    }

    public var realtimeConnectionCheckActionTitle: String {
        switch realtimeConnectionCheck.state {
        case .checking:
            return "Checking..."
        case .passed, .failed:
            return "Check Again"
        case .notRun:
            return "Check Realtime"
        }
    }

    public var realtimeConnectionCheckActionHelp: String {
        if isCheckingRealtimeConnection {
            return "Realtime session check is running."
        }
        if !openAIKeySource.hasUsableKey {
            return "Add an OpenAI API key before checking the live Realtime session."
        }
        switch voiceStatus {
        case .connecting, .live:
            return "Stop the active voice session before running a non-audio check."
        case .idle, .mock, .failed:
            return "Verify the Realtime WebSocket session without starting microphone capture."
        }
    }

    public var realtimeConnectionCheckReadinessStatus: VoiceReadinessStatus {
        switch realtimeConnectionCheck.state {
        case .notRun:
            return openAIKeySource.hasUsableKey ? .waiting : .setupNeeded
        case .checking:
            return .waiting
        case .passed:
            return .ready
        case .failed:
            return .failed
        }
    }

    public var selectedMember: MemberProfile? {
        guard let selectedMemberID else { return nil }
        return members.first { $0.id == selectedMemberID }
    }

    public var selectedProcedure: Procedure? {
        guard let selectedProcedureCode else { return nil }
        return procedures.first { $0.code == selectedProcedureCode }
    }

    public var filteredProcedures: [Procedure] {
        SampleData.procedureSearch(searchText)
    }

    public var hasProcedureSearchQuery: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public func routedCallTriage(for member: MemberProfile) -> RoutedCallTriage {
        let scenario = demoScenario(for: member)
        let procedure = SampleData.procedure(code: scenario.procedureCode)
        let rule = SampleData.coverage(planID: member.planID, procedureCode: scenario.procedureCode)

        return RoutedCallTriage(
            serviceCode: scenario.procedureCode,
            serviceName: procedure?.name ?? "Unknown service",
            coverageStatus: rule?.status
        )
    }

    public func isRoutedCallClosed(_ member: MemberProfile) -> Bool {
        closedRoutedCallIDs.contains(member.id)
    }

    public func routedCallQueueBadge(for member: MemberProfile) -> RoutedCallQueueBadge {
        if isRoutedCallClosed(member) {
            return RoutedCallQueueBadge(
                title: "Closed",
                systemImage: "checkmark.circle.fill",
                isClosed: true
            )
        }

        let triage = routedCallTriage(for: member)
        return RoutedCallQueueBadge(
            title: triage.coverageStatus?.title ?? "Review",
            systemImage: triage.coverageStatus?.systemImage ?? "questionmark.circle.fill",
            isClosed: false
        )
    }

    public var routedProcedureCode: String? {
        guard let selectedMember else { return nil }
        return demoScenario(for: selectedMember).procedureCode
    }

    public var routedProcedure: Procedure? {
        routedProcedureCode.flatMap(SampleData.procedure(code:))
    }

    public var selectedProcedureMatchesRoutedCall: Bool {
        guard let routedProcedureCode else { return true }
        return selectedProcedureCode == routedProcedureCode
    }

    public var selectedRoutedCallIndex: Int? {
        guard let selectedMemberID else { return nil }
        return members.firstIndex { $0.id == selectedMemberID }
    }

    public var routedCallQueuePosition: String {
        guard let selectedRoutedCallIndex else {
            return "No routed call"
        }
        return "\(selectedRoutedCallIndex + 1) of \(members.count)"
    }

    public var closedRoutedCallCount: Int {
        members.filter { closedRoutedCallIDs.contains($0.id) }.count
    }

    public var openRoutedCallCount: Int {
        max(members.count - closedRoutedCallCount, 0)
    }

    public var routedCallQueueProgressSummary: String {
        guard !members.isEmpty else {
            return "No routed calls"
        }
        return "\(openRoutedCallCount) open · \(closedRoutedCallCount) closed"
    }

    public var routedCallQueueHeaderSummary: String {
        guard !members.isEmpty else {
            return "No routed calls"
        }
        return "\(routedCallQueuePosition) · \(openRoutedCallCount) open"
    }

    public var routedCallQueueProgressItems: [RoutedCallQueueProgressItem] {
        members.enumerated().map { index, member in
            RoutedCallQueueProgressItem(
                id: member.id,
                position: index + 1,
                memberName: member.displayName,
                isSelected: member.id == selectedMemberID,
                isClosed: closedRoutedCallIDs.contains(member.id)
            )
        }
    }

    public var nextRoutedMember: MemberProfile? {
        guard !members.isEmpty else { return nil }

        let currentIndex = selectedRoutedCallIndex ?? -1
        return routedMember(relativeTo: currentIndex, offset: 1, preferOpen: true)
    }

    public var nextRoutedCallSummary: String {
        guard let nextRoutedMember else {
            return "No calls waiting"
        }

        let triage = routedCallTriage(for: nextRoutedMember)
        let status = triage.coverageStatus?.title ?? "Review"
        return "\(nextRoutedMember.displayName) · CPT \(triage.serviceCode) · \(status)"
    }

    public var currentRoutedCallSummaryTitle: String {
        guard let selectedMember else {
            return "Current"
        }

        return isRoutedCallClosed(selectedMember) ? "Closed Case" : "Current"
    }

    public var currentRoutedCallSummaryIcon: String {
        guard let selectedMember else {
            return "person.crop.circle"
        }

        return isRoutedCallClosed(selectedMember) ? "checkmark.circle.fill" : "person.crop.circle"
    }

    public var currentRoutedCallSummary: String {
        guard let selectedMember else {
            return "No routed call selected"
        }

        let triage = routedCallTriage(for: selectedMember)
        let status = isRoutedCallClosed(selectedMember) ? "Closed" : triage.coverageStatus?.title ?? "Review"
        return "\(selectedMember.displayName) · CPT \(triage.serviceCode) · \(status)"
    }

    public var memberAnswerText: String? {
        guard let result = coverageResult,
              let procedure = selectedProcedure
        else {
            return nil
        }

        return [
            "\(procedure.codeSystem) \(procedure.code) - \(procedure.name): \(result.memberFacingSummary)",
            memberAnswerActionSentence(for: result),
            "Source reviewed: \(result.sourceDocument), last reviewed \(result.lastReviewed)."
        ].joined(separator: " ")
    }

    public var canCopyMemberAnswer: Bool {
        memberAnswerText != nil
    }

    public var canAppendCallNote: Bool {
        !callNoteDraft.isEmpty && appendedCallNotes.isEmpty && !canQueueEscalation
    }

    public var callNoteForCopy: String? {
        if let appended = appendedCallNotes.last {
            return appended
        }
        if !callNoteDraft.isEmpty {
            return callNoteDraft
        }
        return nil
    }

    public var canCopyCallNote: Bool {
        callNoteForCopy != nil
    }

    public var caseMilestone: CaseMilestone {
        if let selectedMember, isRoutedCallClosed(selectedMember) { return .closed }
        if !appendedCallNotes.isEmpty { return .appended }
        if !callNoteDraft.isEmpty { return .noteReady }
        if coverageResult != nil { return .sourced }
        if selectedMember != nil && selectedProcedure != nil { return .ready }
        return .queued
    }

    public var workspaceHeaderSubtitle: String {
        guard let procedure = selectedProcedure else {
            return "Synthetic HCSC advocate workspace"
        }

        if caseMilestone == .closed {
            return "\(procedure.codeSystem) \(procedure.code) closed case review"
        }

        return "\(procedure.codeSystem) \(procedure.code) coverage workspace"
    }

    public var shouldShowHeaderCoverageBadge: Bool {
        coverageResult != nil && caseMilestone != .closed
    }

    public var callNoteReceiptTitle: String {
        caseMilestone == .closed ? "Saved to closed case" : "Saved to synthetic case"
    }

    public var callNoteReceiptDetail: String {
        if caseMilestone == .closed {
            return "Packet copied with source and authorization details preserved."
        }

        return "Ready for wrap-up with source and authorization details preserved."
    }

    public var caseActionTitle: String {
        if isRunningDemo {
            return demoStage.title
        }
        if selectedMember == nil {
            return "Select routed call"
        }
        if selectedProcedure == nil {
            return "Match procedure"
        }
        if canQueueEscalation {
            return escalationRecommendation?.title ?? "Queue specialist review"
        }
        guard let result = coverageResult else {
            return "Ready for coverage check"
        }
        if callNoteDraft.isEmpty {
            return result.priorAuthorizationRequired ? "Review authorization requirements" : "Review coverage answer"
        }
        if appendedCallNotes.isEmpty {
            return "Call note ready for confirmation"
        }
        if let packet = wrapUpPacketForCopy,
           copiedWrapUpPacket != packet {
            return "Wrap-up packet ready"
        }
        if let selectedMember, isRoutedCallClosed(selectedMember) {
            return "Case closed"
        }
        return "Ready for next routed call"
    }

    public var caseActionDetail: String {
        if isRunningDemo {
            return demoStage.detail
        }
        if let result = coverageResult {
            if canQueueEscalation, let recommendation = escalationRecommendation {
                return recommendation.detail
            }
            if queuedEscalationReason != nil && !appendedCallNotes.isEmpty {
                if let packet = wrapUpPacketForCopy,
                   copiedWrapUpPacket != packet {
                    return "Copy the final packet before advancing. Next: \(nextRoutedCallSummary)."
                }
                return "Packet copied. Next: \(nextRoutedCallSummary)."
            }
            if queuedEscalationReason != nil {
                return "The review handoff is queued. Append the call note to preserve the conversation record."
            }
            if !callNoteDraft.isEmpty && appendedCallNotes.isEmpty {
                return "Review the drafted note, confirm the source, then append it to the synthetic case record."
            }
            if !appendedCallNotes.isEmpty {
                if let packet = wrapUpPacketForCopy,
                   copiedWrapUpPacket != packet {
                    return "Copy the final packet before advancing. Next: \(nextRoutedCallSummary)."
                }
                return "Packet copied. Next: \(nextRoutedCallSummary)."
            }
            return result.memberFacingSummary
        }
        return selectedMember?.callReason ?? "Pick a member from the routed call queue."
    }

    public var selectedServiceSummary: String {
        guard let procedure = selectedProcedure else {
            return "No service selected"
        }
        return "\(procedure.codeSystem) \(procedure.code) - \(procedure.name)"
    }

    public var selectedServiceCodeSummary: String {
        guard let procedure = selectedProcedure else {
            return "No service"
        }
        return "\(procedure.codeSystem) \(procedure.code)"
    }

    public var selectedServiceContextSummary: String {
        selectedProcedure?.category ?? "Select from queue"
    }

    public var authorizationSummary: String {
        guard let result = coverageResult else {
            return "Authorization pending"
        }
        return result.priorAuthorizationRequired ? "Prior authorization required" : "No prior authorization"
    }

    public var authorizationCompactSummary: String {
        guard let result = coverageResult else {
            return "Auth pending"
        }
        return result.priorAuthorizationRequired ? "Prior auth required" : "No prior auth"
    }

    public var authorizationContextSummary: String {
        guard let result = coverageResult else {
            return "Run check"
        }
        return result.priorAuthorizationRequired ? "Before service" : "No gate listed"
    }

    public var sourceReviewSummary: String {
        guard let result = coverageResult else {
            return "Source pending"
        }
        return "\(result.sourceDocument) · reviewed \(result.lastReviewed)"
    }

    public var sourceCompactSummary: String {
        guard let result = coverageResult else {
            return "Source pending"
        }
        return compactSourceCitation(result)
    }

    public var voiceSnapshotStatusSummary: String {
        if let selectedMember, isRoutedCallClosed(selectedMember) {
            return "Closed"
        }
        return coverageResult?.status.title ?? "Pending"
    }

    public var voiceSnapshotAnswerSummary: String? {
        coverageResult?.memberFacingSummary
    }

    public var voiceSnapshotGuardrailSummary: String? {
        advocateTalkTrack?.nextStepLine
    }

    public var caseBriefingItems: [CaseBriefingItem] {
        [
            callerBriefingItem,
            coverageBriefingItem,
            nextMoveBriefingItem
        ]
    }

    public var caseActionReceiptItems: [CaseActionReceiptItem] {
        if isRunningDemo {
            return [
                CaseActionReceiptItem(
                    id: "demo",
                    title: "Demo Running",
                    detail: demoStage.title,
                    systemImage: demoStage.systemImage,
                    status: .attention
                ),
                memberReceiptItem,
                serviceReceiptItem
            ]
        }

        if canQueueEscalation, let recommendation = escalationRecommendation {
            return [
                coverageReceiptItem,
                CaseActionReceiptItem(
                    id: "review",
                    title: "Review Needed",
                    detail: recommendation.route,
                    systemImage: recommendation.systemImage,
                    status: .attention
                ),
                sourceReceiptItem
            ]
        }

        if let packet = wrapUpPacketForCopy {
            if copiedWrapUpPacket == packet {
                return [
                    CaseActionReceiptItem(
                        id: "packet",
                        title: "Packet Copied",
                        detail: "Wrap-up is on the pasteboard",
                        systemImage: "checkmark.circle.fill",
                        status: .ready
                    ),
                    CaseActionReceiptItem(
                        id: "queue",
                        title: "Queue Staged",
                        detail: nextRoutedCallSummary,
                        systemImage: "arrow.right.circle.fill",
                        status: .ready
                    ),
                    CaseActionReceiptItem(
                        id: "case",
                        title: "Case Closed",
                        detail: wrapUpReviewPathSummary,
                        systemImage: "checkmark.seal.fill",
                        status: .ready
                    )
                ]
            }

            return [
                coverageReceiptItem,
                reviewReceiptItem,
                CaseActionReceiptItem(
                    id: "packet",
                    title: "Packet Ready",
                    detail: "Copy before advancing",
                    systemImage: "doc.on.doc",
                    status: .attention
                )
            ]
        }

        if canAppendCallNote {
            return [
                coverageReceiptItem,
                reviewReceiptItem,
                CaseActionReceiptItem(
                    id: "note",
                    title: "Note Ready",
                    detail: "Awaiting advocate append",
                    systemImage: "tray.and.arrow.down",
                    status: .attention
                )
            ]
        }

        if coverageResult != nil {
            return [
                coverageReceiptItem,
                sourceReceiptItem,
                CaseActionReceiptItem(
                    id: "note",
                    title: "Note Pending",
                    detail: "Draft the call note next",
                    systemImage: "square.and.pencil",
                    status: .pending
                )
            ]
        }

        return [
            memberReceiptItem,
            serviceReceiptItem,
            CaseActionReceiptItem(
                id: "coverage",
                title: "Coverage Pending",
                detail: "Run lookup to source answer",
                systemImage: "checklist.checked",
                status: .pending
            )
        ]
    }

    public var callDispositionItems: [CallDispositionItem] {
        guard let result = coverageResult else { return [] }

        return [
            coverageDispositionItem(for: result),
            authorizationDispositionItem(for: result),
            reviewDispositionItem(for: result),
            recordDispositionItem
        ]
    }

    public var primaryCallDispositionItem: CallDispositionItem? {
        callDispositionItems.first { $0.id == "coverage" }
    }

    public var supportingCallDispositionItems: [CallDispositionItem] {
        callDispositionItems.filter { $0.id != "coverage" }
    }

    public var callDispositionActionSummary: String {
        let actionCount = callDispositionItems.filter { $0.status == .attention }.count
        guard actionCount > 0 else {
            return "Ready path"
        }
        return "\(actionCount) action\(actionCount == 1 ? "" : "s")"
    }

    public var callControlSignals: [CallControlSignal] {
        [
            coverageControlSignal,
            riskControlSignal,
            closeoutControlSignal
        ]
    }

    public var voiceIntentSummaries: [VoiceIntentSummary] {
        [
            coverageVoiceIntent,
            reviewVoiceIntent,
            noteVoiceIntent
        ]
    }

    public var voicePromptSuggestions: [VoicePromptSuggestion] {
        if isRunningDemo {
            return [
                VoicePromptSuggestion(
                    id: "demo_listen",
                    title: "Narrate progress",
                    phrase: "Keep walking through the caller request and Benefits Navigator steps.",
                    systemImage: "waveform.path.ecg",
                    isPrimary: true
                ),
                VoicePromptSuggestion(
                    id: "demo_summarize",
                    title: "Summarize next",
                    phrase: "Summarize the next required action for this routed call.",
                    systemImage: "text.bubble"
                )
            ]
        }

        if canQueueEscalation, let recommendation = escalationRecommendation {
            let secondarySuggestion: VoicePromptSuggestion
            if callNoteDraft.isEmpty {
                secondarySuggestion = VoicePromptSuggestion(
                    id: "cautious_note",
                    title: "Draft note",
                    phrase: "Draft a cautious call note with the source and review path.",
                    systemImage: "square.and.pencil"
                )
            } else {
                secondarySuggestion = VoicePromptSuggestion(
                    id: "held_note",
                    title: "Review held note",
                    phrase: "Summarize the held call note and \(recommendation.route) requirement.",
                    systemImage: "lock.fill"
                )
            }

            return [
                VoicePromptSuggestion(
                    id: "queue_review",
                    title: "Queue review",
                    phrase: "Queue \(recommendation.route) for this \(selectedServiceCodeSummary) case.",
                    systemImage: recommendation.systemImage,
                    isPrimary: true
                ),
                secondarySuggestion
            ]
        }

        if let packet = wrapUpPacketForCopy {
            if copiedWrapUpPacket == packet {
                return [
                    VoicePromptSuggestion(
                        id: "next_call",
                        title: "Advance queue",
                        phrase: "Move to the next routed call.",
                        systemImage: "arrow.right.circle.fill",
                        isPrimary: true
                    ),
                    VoicePromptSuggestion(
                        id: "recap_packet",
                        title: "Recap packet",
                        phrase: "Recap the copied wrap-up packet for the advocate.",
                        systemImage: "checkmark.circle.fill"
                    )
                ]
            }

            let confirmationSuggestion: VoicePromptSuggestion
            if let recommendation = escalationRecommendation, queuedEscalationReason != nil {
                confirmationSuggestion = VoicePromptSuggestion(
                    id: "confirm_handoff",
                    title: "Confirm handoff",
                    phrase: "Read the source, authorization, \(recommendation.route) handoff, and member-facing guardrail before wrap-up.",
                    systemImage: recommendation.systemImage
                )
            } else {
                confirmationSuggestion = VoicePromptSuggestion(
                    id: "read_source",
                    title: "Confirm source",
                    phrase: "Read the source, authorization, and member-facing answer before wrap-up.",
                    systemImage: "doc.text.magnifyingglass"
                )
            }

            return [
                VoicePromptSuggestion(
                    id: "copy_packet",
                    title: "Copy packet",
                    phrase: "Copy the final wrap-up packet.",
                    systemImage: "doc.on.doc",
                    isPrimary: true
                ),
                confirmationSuggestion
            ]
        }

        if canAppendCallNote {
            return [
                VoicePromptSuggestion(
                    id: "append_note",
                    title: "Append note",
                    phrase: "Append the confirmed call note.",
                    systemImage: "tray.and.arrow.down.fill",
                    isPrimary: true
                ),
                VoicePromptSuggestion(
                    id: "read_answer",
                    title: "Read answer",
                    phrase: "Read the member-facing answer and prior authorization requirement.",
                    systemImage: "quote.bubble"
                )
            ]
        }

        if coverageResult != nil {
            return [
                VoicePromptSuggestion(
                    id: "draft_note",
                    title: "Draft note",
                    phrase: "Draft the call note with coverage, source, and authorization details.",
                    systemImage: "square.and.pencil",
                    isPrimary: true
                ),
                VoicePromptSuggestion(
                    id: "explain_answer",
                    title: "Explain answer",
                    phrase: "Explain what I should tell the member in plain language.",
                    systemImage: "quote.bubble"
                )
            ]
        }

        return [
            VoicePromptSuggestion(
                id: "check_coverage",
                title: "Check coverage",
                phrase: "Check coverage for \(currentRoutedCallSummary).",
                systemImage: "checklist.checked",
                isPrimary: true
            ),
            VoicePromptSuggestion(
                id: "confirm_service",
                title: "Confirm service",
                phrase: "Confirm the member, service, and authorization status.",
                systemImage: "person.text.rectangle"
            )
        ]
    }

    public var primaryVoicePromptSuggestion: VoicePromptSuggestion? {
        voicePromptSuggestions.first(where: \.isPrimary) ?? voicePromptSuggestions.first
    }

    @discardableResult
    public func rehearsePrimaryVoicePromptSuggestion() -> VoicePromptRehearsalResult? {
        guard let primaryVoicePromptSuggestion else { return nil }
        return rehearseVoicePromptSuggestion(primaryVoicePromptSuggestion)
    }

    public var wrapUpReadinessItems: [WrapUpReadinessItem] {
        [
            coverageReadinessItem,
            memberAnswerReadinessItem,
            handoffReadinessItem,
            callNoteReadinessItem
        ]
    }

    public var caseJourneySteps: [CaseJourneyStep] {
        [
            memberJourneyStep,
            serviceJourneyStep,
            coverageJourneyStep,
            reviewJourneyStep,
            noteJourneyStep,
            packetJourneyStep,
            queueJourneyStep
        ]
    }

    @discardableResult
    public func focusCaseJourneyStep(_ stepID: String) -> BenefitSection? {
        let section: BenefitSection
        switch stepID {
        case "member":
            section = .eligibility
        case "service":
            section = .overview
        case "coverage":
            section = .coverage
        case "review":
            section = escalationRecommendation == nil ? .coverage : .exclusions
        case "note", "packet":
            section = .notes
        case "queue":
            section = .overview
        default:
            return nil
        }

        activeSection = section
        return section
    }

    public var wrapUpReadinessTitle: String {
        let items = wrapUpReadinessItems
        let actionCount = items.filter { $0.status == .actionNeeded }.count
        let pendingCount = items.filter { $0.status == .pending }.count

        if actionCount > 0 {
            return "\(actionCount) \(actionCount == 1 ? "Action" : "Actions") Before Wrap-Up"
        }
        if pendingCount == 0 {
            return "Ready For Wrap-Up"
        }
        if coverageResult == nil {
            return "Run Benefits Check"
        }
        return "Wrap-Up In Progress"
    }

    public var wrapUpReadinessDetail: String {
        let actionItems = wrapUpReadinessItems.filter { $0.status == .actionNeeded }
        if !actionItems.isEmpty {
            return "Resolve \(readableList(actionItems.map(\.title))) before closing the synthetic case."
        }

        if wrapUpReadinessItems.allSatisfy({ $0.status == .ready }) {
            return "Answer, review path, and note writeback are ready for advocate wrap-up."
        }

        return "Coverage, member-facing answer, handoff path, and case note will fill in as the workflow runs."
    }

    public var wrapUpReadinessReadyCount: Int {
        wrapUpReadinessItems.filter { $0.status == .ready }.count
    }

    public var wrapUpPacketForCopy: String? {
        guard wrapUpReadinessItems.allSatisfy({ $0.status == .ready }),
              let member = selectedMember,
              let procedure = selectedProcedure,
              let result = coverageResult,
              let answer = memberAnswerText,
              let note = appendedCallNotes.last
        else {
            return nil
        }

        return [
            "Benefit Voice Navigator wrap-up",
            "Member: \(member.displayName) · \(member.memberNumber)",
            "Plan: \(member.planName) · \(member.groupNumber)",
            "Service: \(procedure.codeSystem) \(procedure.code) - \(procedure.name)",
            "Coverage: \(result.status.title). \(result.memberFacingSummary)",
            "Authorization: \(authorizationSummary)",
            "Review path: \(wrapUpReviewPathSummary)",
            "Source: \(sourceReviewSummary)",
            "Member-facing answer: \(answer)",
            "Call note: \(note)"
        ].joined(separator: "\n")
    }

    public var escalationRecommendation: EscalationRecommendation? {
        guard let result = coverageResult else { return nil }

        switch result.status {
        case .excluded:
            return EscalationRecommendation(
                id: "clinical_review",
                title: "Clinical review recommended",
                detail: "Do not give a final denial script if documentation or an exception may already be in flight.",
                route: "Clinical Review",
                reason: "Excluded benefit requires medical policy exception review for \(selectedServiceSummary).",
                systemImage: "person.crop.circle.badge.exclamationmark"
            )
        case .needsReview:
            return EscalationRecommendation(
                id: "benefits_specialist",
                title: "Specialist review needed",
                detail: "Coverage is not final from the available synthetic policy source.",
                route: "Benefits Specialist",
                reason: "Coverage source requires specialist review for \(selectedServiceSummary).",
                systemImage: "questionmark.folder"
            )
        case .covered, .conditional:
            return nil
        }
    }

    public var canQueueEscalation: Bool {
        escalationRecommendation != nil && queuedEscalationReason == nil
    }

    public var canCopyEscalationHandoff: Bool {
        escalationHandoffForCopy != nil
    }

    public var escalationHandoffForCopy: String? {
        guard let recommendation = escalationRecommendation,
              let member = selectedMember,
              let result = coverageResult
        else {
            return nil
        }

        return [
            "\(recommendation.route) handoff",
            "Member: \(member.displayName) · \(member.memberNumber)",
            "Service: \(selectedServiceSummary)",
            "Coverage: \(result.status.title). \(result.memberFacingSummary)",
            "Reason: \(recommendation.reason)",
            "Source: \(sourceReviewSummary)",
            "Guardrail: \(recommendation.detail)"
        ].joined(separator: "\n")
    }

    public var voiceReadinessTitle: String {
        if openAIKeySource.hasUsableKey {
            return "Live voice ready"
        }
        return "Mock voice ready"
    }

    public var voiceReadinessDetail: String {
        if openAIKeySource.hasUsableKey {
            return "Mic starts a live \(RealtimeSessionFactory.modelID) session with synthetic Benefits Navigator tools."
        }
        return "Mic starts deterministic mock mode. Add an OpenAI API key in Settings to test live speech-to-speech."
    }

    public var voiceReadinessChecks: [VoiceReadinessCheck] {
        [
            VoiceReadinessCheck(
                id: "model",
                title: "Realtime model",
                detail: "\(RealtimeSessionFactory.modelID), voice \(selectedRealtimeVoice.id)",
                systemImage: "waveform.badge.magnifyingglass",
                status: .ready
            ),
            VoiceReadinessCheck(
                id: "api_key",
                title: "API key",
                detail: openAIKeySource.hasUsableKey ? openAIKeySource.title : "Missing key; live calls fall back to mock mode",
                systemImage: openAIKeySource.hasUsableKey ? "key.fill" : "key.slash",
                status: openAIKeySource.hasUsableKey ? .ready : .setupNeeded
            ),
            VoiceReadinessCheck(
                id: "realtime_session",
                title: "Realtime session",
                detail: realtimeConnectionCheck.detail,
                systemImage: realtimeConnectionCheck.systemImage,
                status: realtimeConnectionCheckReadinessStatus
            ),
            VoiceReadinessCheck(
                id: "microphone",
                title: "Microphone",
                detail: openAIKeySource.hasUsableKey ? "Permission is checked before the live Realtime greeting" : "Not requested while using mock mode",
                systemImage: "mic",
                status: openAIKeySource.hasUsableKey ? .waiting : .setupNeeded
            ),
            VoiceReadinessCheck(
                id: "tools",
                title: "Navigator tools",
                detail: "\(RealtimeToolCatalog.tools.count) function tools loaded for coverage, notes, and escalation",
                systemImage: "wrench.and.screwdriver",
                status: .ready
            ),
            VoiceReadinessCheck(
                id: "data_boundary",
                title: "Data boundary",
                detail: "Synthetic members, procedures, notes, and audit events only",
                systemImage: "lock.shield",
                status: .ready
            )
        ]
    }

    public func realtimeSessionUpdateEvent() -> JSONValue {
        RealtimeSessionFactory.sessionUpdateEvent(voice: selectedRealtimeVoice, context: realtimeCaseContext)
    }

    private var realtimeCaseContext: String {
        let member = selectedMember
        let procedure = selectedProcedure
        let coverage = coverageResult
        let routedCalls = members
            .enumerated()
            .map { index, member in
                let scenario = demoScenario(for: member)
                let state = closedRoutedCallIDs.contains(member.id) ? "closed" : "open"
                return "\(index + 1). \(member.displayName) (\(member.id), \(member.memberNumber), CPT \(scenario.procedureCode), \(state))"
            }
            .joined(separator: "\n")

        return """
        Selected routed case:
        - Member name: \(member?.displayName ?? "None selected")
        - Member number: \(member?.memberNumber ?? "None selected")
        - Plan: \(member?.planName ?? "None selected")
        - Procedure code: \(procedure?.code ?? "None selected")
        - Procedure name: \(procedure?.name ?? "None selected")
        - Service category: \(procedure?.category ?? "None selected")
        - Current coverage result: \(coverage?.status.rawValue ?? "not checked")
        - Prior authorization: \(coverage?.priorAuthorizationRequired == true ? "required" : coverage == nil ? "not checked" : "not required")

        Available routed profiles:
        \(routedCalls)

        Use select_routed_call to switch the visible profile by name, member id, member number, or queue direction.
        Use navigate_app to scroll to case evidence, advocate guidance, transcript, audit, wrap-up, command center, procedure search, or the top of the app.
        """
    }

    public func checkRealtimeConnection() async {
        guard !isCheckingRealtimeConnection else { return }

        guard openAIKeySource.hasUsableKey else {
            realtimeConnectionCheck = RealtimeConnectionCheckResult(
                state: .failed,
                title: "Missing API key",
                detail: "Add an OpenAI API key before checking the live Realtime session.",
                systemImage: "key.slash",
                timestamp: Date()
            )
            keyManagementMessage = realtimeConnectionCheck.detail
            log("Realtime check skipped", detail: realtimeConnectionCheck.detail, status: .blocked)
            return
        }

        switch voiceStatus {
        case .connecting, .live:
            realtimeConnectionCheck = RealtimeConnectionCheckResult(
                state: .failed,
                title: "Voice session active",
                detail: "Stop the active voice session before running a non-audio Realtime check.",
                systemImage: "mic.fill",
                timestamp: Date()
            )
            keyManagementMessage = realtimeConnectionCheck.detail
            log("Realtime check blocked", detail: realtimeConnectionCheck.detail, status: .blocked)
            return
        case .idle, .mock, .failed:
            break
        }

        realtimeConnectionCheck = RealtimeConnectionCheckResult(
            state: .checking,
            title: "Checking Realtime",
            detail: "Opening a non-audio \(RealtimeSessionFactory.modelID) session and waiting for session.updated.",
            systemImage: "antenna.radiowaves.left.and.right",
            timestamp: Date()
        )
        keyManagementMessage = ""
        log("Realtime check started", detail: "Verifying the Realtime session without starting microphone capture.", status: .info)

        let client = OpenAIRealtimeWebSocketClient()
        do {
            let resolution = try await Self.resolveRealtimeAPIKey()
            openAIKeySource = resolution.source

            guard let apiKey = resolution.key, !apiKey.isEmpty else {
                throw RealtimeClientError.missingAPIKey
            }

            try await client.connect(apiKey: apiKey, safetyIdentifier: selectedMemberID.map { "benefit-demo-\($0)-check" })

            let createdEvent = try await client.receiveText(timeoutSeconds: 10)
            try Self.validateRealtimeEvent(createdEvent)
            let createdType = RealtimeEventParser.eventType(from: createdEvent) ?? "unknown"

            try await client.send(realtimeSessionUpdateEvent())

            let updatedEvent = try await client.receiveText(timeoutSeconds: 10)
            try Self.validateRealtimeEvent(updatedEvent)
            let updatedType = RealtimeEventParser.eventType(from: updatedEvent) ?? "unknown"

            await client.disconnect()

            guard createdType == "session.created", updatedType == "session.updated" else {
                throw RealtimeClientError.serverError("Expected session.created -> session.updated, got \(createdType) -> \(updatedType).")
            }

            realtimeConnectionCheck = RealtimeConnectionCheckResult(
                state: .passed,
                title: "Realtime checked",
                detail: "Non-audio session updated successfully for \(RealtimeSessionFactory.modelID). Mic was not started.",
                systemImage: "checkmark.seal.fill",
                timestamp: Date()
            )
            keyManagementMessage = "Realtime connection check passed."
            log("Realtime check passed", detail: realtimeConnectionCheck.detail, status: .success)
        } catch {
            await client.disconnect()
            let detail = "Failed before microphone capture: \(error.localizedDescription)"
            realtimeConnectionCheck = RealtimeConnectionCheckResult(
                state: .failed,
                title: "Realtime check failed",
                detail: detail,
                systemImage: "exclamationmark.triangle.fill",
                timestamp: Date()
            )
            keyManagementMessage = detail
            log("Realtime check failed", detail: detail, status: .failure)
        }
    }

    private nonisolated static func resolveRealtimeAPIKey() async throws -> OpenAIAPIKeyResolution {
        try await Task.detached(priority: .userInitiated) {
            let environmentKey = ProcessInfo.processInfo.environment["OPENAI_API_KEY"]
            let environmentResolution = OpenAIAPIKeyValidator.resolve(stored: nil, environment: environmentKey)
            if environmentResolution.key != nil {
                return environmentResolution
            }

            do {
                return OpenAIAPIKeyValidator.resolve(
                    stored: try OpenAIAPIKeyStore.load(),
                    environment: nil
                )
            } catch {
                throw error
            }
        }.value
    }

    public var caseEvidenceChecks: [CaseEvidenceCheck] {
        guard let result = coverageResult else { return [] }

        let eligibilityDetail: String
        if let member = selectedMember {
            eligibilityDetail = "\(member.status) on \(member.planName), effective \(member.effectiveDate)"
        } else {
            eligibilityDetail = "Member eligibility is not loaded"
        }

        let writebackStatus: CaseEvidenceStatus
        let writebackDetail: String
        if !appendedCallNotes.isEmpty {
            writebackStatus = .ready
            writebackDetail = "Confirmed note saved to the synthetic case record"
        } else if !callNoteDraft.isEmpty {
            writebackStatus = .attention
            writebackDetail = "Draft is ready and waiting for advocate confirmation"
        } else {
            writebackStatus = .pending
            writebackDetail = "Call note draft will appear after the coverage workflow"
        }

        return [
            CaseEvidenceCheck(
                id: "eligibility",
                title: "Eligibility",
                detail: eligibilityDetail,
                systemImage: "person.crop.circle.badge.checkmark",
                status: selectedMember == nil ? .pending : .ready
            ),
            CaseEvidenceCheck(
                id: "coverage",
                title: "Coverage",
                detail: result.status == .excluded ? result.memberFacingSummary : result.summary,
                systemImage: result.status.systemImage,
                status: result.status == .excluded ? .attention : .ready
            ),
            CaseEvidenceCheck(
                id: "authorization",
                title: "Authorization",
                detail: authorizationSummary,
                systemImage: "signature",
                status: result.priorAuthorizationRequired ? .attention : .ready
            ),
            CaseEvidenceCheck(
                id: "source",
                title: "Source",
                detail: compactSourceCitation(result),
                systemImage: "doc.text.magnifyingglass",
                status: .ready
            ),
            CaseEvidenceCheck(
                id: "writeback",
                title: "Writeback",
                detail: writebackDetail,
                systemImage: "tray.and.arrow.down",
                status: writebackStatus
            )
        ]
    }

    public var advocateGuidanceItems: [AdvocateGuidanceItem] {
        guard let result = coverageResult else { return [] }

        var items = [
            AdvocateGuidanceItem(
                id: "coverage_language",
                title: "Coverage language",
                detail: result.memberFacingSummary,
                systemImage: coverageLanguageIcon(for: result.status),
                tone: coverageGuidanceTone(for: result.status)
            ),
            AdvocateGuidanceItem(
                id: "authorization_guardrail",
                title: "Authorization guardrail",
                detail: result.priorAuthorizationRequired
                    ? "Do not tell the caller they can schedule until provider authorization is confirmed before the service date."
                    : "No prior authorization gate is present for the selected service in the synthetic plan data.",
                systemImage: "signature",
                tone: result.priorAuthorizationRequired ? .attention : .positive
            )
        ]

        if result.status == .excluded, let reviewNote = result.notes.first {
            items.append(
                AdvocateGuidanceItem(
                    id: "review_path",
                    title: "Review path",
                    detail: reviewNote,
                    systemImage: "arrow.triangle.branch",
                    tone: .critical
                )
            )
        }

        items.append(
            AdvocateGuidanceItem(
                id: "source_anchor",
                title: "Source anchor",
                detail: compactSourceCitation(result),
                systemImage: "doc.text.magnifyingglass",
                tone: .source
            )
        )

        return items
    }

    public var advocateTalkTrack: AdvocateTalkTrack? {
        guard let result = coverageResult,
              let procedure = selectedProcedure
        else {
            return nil
        }

        let service = "\(procedure.codeSystem) \(procedure.code)"
        let openingLine = "\(service): \(result.memberFacingSummary)"
        let closureNextStepLine = postNoteTalkTrackNextStepLine

        if let selectedMember, isRoutedCallClosed(selectedMember) {
            return AdvocateTalkTrack(
                id: "\(result.id)_closeout_track",
                title: "Case closeout cue",
                status: result.status,
                openingLine: "Wrap-up packet copied; \(selectedMember.displayName)'s \(service) case is closed.",
                confirmationLine: "\(wrapUpReviewPathSummary) Source and call note are preserved.",
                nextStepLine: "Advance to \(nextRoutedCallSummary).",
                systemImage: "checkmark.circle.fill",
                isCloseout: true,
                copyActionTitle: "Copy Recap"
            )
        }

        let title: String
        let confirmationLine: String
        let nextStepLine: String
        switch result.status {
        case .covered:
            title = "Covered service script"
            confirmationLine = "No prior authorization gate is listed for this service."
            nextStepLine = closureNextStepLine ?? "Document the source and close the note after caller questions are answered."
        case .conditional:
            title = "Conditional coverage script"
            confirmationLine = result.priorAuthorizationRequired
                ? "Confirm prior authorization before the service date."
                : "No prior authorization gate is listed for this service."
            nextStepLine = closureNextStepLine ?? (result.priorAuthorizationRequired
                ? "Tell the caller scheduling should wait until the provider completes authorization."
                : "Confirm plan limits, then document the source in the call note.")
        case .excluded:
            let route = escalationRecommendation?.route ?? "Clinical Review"
            if queuedEscalationReason != nil {
                title = "Exception review queued script"
                confirmationLine = "\(route) is queued before final denial language."
                nextStepLine = closureNextStepLine ?? "Append the note with the source and \(route) handoff preserved."
            } else {
                title = "Exception review script"
                confirmationLine = "Do not give final denial language until \(route) is queued."
                nextStepLine = "Queue \(route) before giving final denial language."
            }
        case .needsReview:
            let route = escalationRecommendation?.route ?? "Benefits Specialist"
            if queuedEscalationReason != nil {
                title = "Specialist review queued script"
                confirmationLine = "\(route) is queued before final coverage language."
                nextStepLine = closureNextStepLine ?? "Append the note with the source and \(route) handoff preserved."
            } else {
                title = "Specialist review script"
                confirmationLine = "Do not give final coverage language until \(route) is queued."
                nextStepLine = "Route to \(route) before giving final coverage language."
            }
        }

        return AdvocateTalkTrack(
            id: "\(result.id)_talk_track",
            title: title,
            status: result.status,
            openingLine: openingLine,
            confirmationLine: confirmationLine,
            nextStepLine: nextStepLine,
            systemImage: result.status.systemImage
        )
    }

    public var talkTrackForCopy: String? {
        guard let talkTrack = advocateTalkTrack else {
            return nil
        }

        return [
            "\(talkTrack.title)",
            "Say: \(talkTrack.openingLine)",
            "Confirm: \(talkTrack.confirmationLine)",
            "Next: \(talkTrack.nextStepLine)"
        ].joined(separator: "\n")
    }

    public var canCopyTalkTrack: Bool {
        talkTrackForCopy != nil
    }

    private var postNoteTalkTrackNextStepLine: String? {
        guard !appendedCallNotes.isEmpty else { return nil }
        if let packet = wrapUpPacketForCopy,
           copiedWrapUpPacket != packet {
            return "Copy the final wrap-up packet before advancing."
        }
        return "Advance to \(nextRoutedCallSummary)."
    }

    public var benefitsCheckActionTitle: String {
        if isRunningDemo { return "Checking Benefits" }
        if !appendedCallNotes.isEmpty { return "Run Another Check" }
        if coverageResult != nil { return "Refresh Benefits Check" }
        return "Run Benefits Check"
    }

    public var benefitsCheckActionIcon: String {
        if isRunningDemo { return "hourglass" }
        if !appendedCallNotes.isEmpty { return "arrow.clockwise" }
        return "play.fill"
    }

    public var primaryCaseActionKind: NavigatorPrimaryActionKind {
        if !appendedCallNotes.isEmpty { return .nextRoutedCall }
        if canQueueEscalation { return .queueReview }
        if canAppendCallNote { return .appendNote }
        return .runBenefitsCheck
    }

    public var primaryCaseActionTitle: String {
        switch primaryCaseActionKind {
        case .queueReview:
            return "Queue Review"
        case .appendNote:
            return "Append Note"
        case .nextRoutedCall:
            return "Next Routed Call"
        case .runBenefitsCheck:
            return benefitsCheckActionTitle
        }
    }

    public var primaryCaseActionIcon: String {
        switch primaryCaseActionKind {
        case .queueReview:
            return escalationRecommendation?.systemImage ?? "person.crop.circle.badge.exclamationmark"
        case .appendNote:
            return "tray.and.arrow.down"
        case .nextRoutedCall:
            return "arrow.right.square"
        case .runBenefitsCheck:
            return benefitsCheckActionIcon
        }
    }

    public var primaryCaseActionHelp: String {
        switch primaryCaseActionKind {
        case .queueReview:
            return "Queue the recommended specialist review for this synthetic case."
        case .appendNote:
            return "Append the confirmed call note to the synthetic case record."
        case .nextRoutedCall:
            if requiresWrapUpPacketCopy {
                return "Copy the final wrap-up packet before advancing to the next routed call."
            }
            return "Advance to the next routed call in the synthetic queue."
        case .runBenefitsCheck:
            return "Run the selected synthetic benefits check."
        }
    }

    public var canPerformPrimaryCaseAction: Bool {
        guard !isRunningDemo else { return false }
        if primaryCaseActionKind == .nextRoutedCall {
            return canAdvanceRoutedCall
        }
        return true
    }

    public var requiresWrapUpPacketCopy: Bool {
        guard let packet = wrapUpPacketForCopy else { return false }
        return copiedWrapUpPacket != packet
    }

    public var canAdvanceRoutedCall: Bool {
        !isRunningDemo && !requiresWrapUpPacketCopy
    }

    public var canCopyWrapUpPacket: Bool {
        wrapUpPacketForCopy != nil
    }

    public var canRehearsePrimaryVoicePrompt: Bool {
        primaryVoicePromptSuggestion != nil
    }

    public var wrapUpPacketActionTitle: String {
        guard let packet = wrapUpPacketForCopy else {
            return "Copy Packet"
        }
        return copiedWrapUpPacket == packet ? "Copied" : "Copy Packet"
    }

    public var wrapUpPacketActionIcon: String {
        guard let packet = wrapUpPacketForCopy else {
            return "doc.on.doc"
        }
        return copiedWrapUpPacket == packet ? "checkmark.circle.fill" : "doc.on.doc"
    }

    public var wrapUpPacketActionHelp: String {
        "Copy the final wrap-up packet"
    }

    public func performPrimaryCaseAction() async {
        guard !isRunningDemo else { return }
        guard canPerformPrimaryCaseAction else { return }

        switch primaryCaseActionKind {
        case .queueReview:
            _ = queueRecommendedEscalation()
        case .appendNote:
            _ = appendConfirmedCallNote()
        case .nextRoutedCall:
            selectNextRoutedCall()
        case .runBenefitsCheck:
            await runDemoScenario()
        }
    }

    @discardableResult
    public func appendConfirmedCallNote() -> ToolOutput {
        appendCallNote(confirmed: true, noteText: nil)
    }

    @discardableResult
    public func queueRecommendedEscalation() -> ToolOutput {
        guard let recommendation = escalationRecommendation else {
            return ToolOutput(ok: false, responseText: "No specialist review is recommended for the current synthetic case.")
        }

        return executeTool(
            name: NavigatorToolName.escalateToHuman.rawValue,
            arguments: ["reason": .string(recommendation.reason)]
        )
    }

    public func markMemberAnswerCopied(_ answer: String) {
        copiedMemberAnswer = answer == memberAnswerText ? answer : nil
    }

    public func markCallNoteCopied(_ note: String) {
        copiedCallNote = note == callNoteForCopy ? note : nil
    }

    public func markTalkTrackCopied(_ talkTrack: String) {
        copiedTalkTrack = talkTrack == talkTrackForCopy ? talkTrack : nil
    }

    public func markEscalationHandoffCopied(_ handoff: String) {
        copiedEscalationHandoff = handoff == escalationHandoffForCopy ? handoff : nil
    }

    public func markWrapUpPacketCopied(_ packet: String) {
        copiedWrapUpPacket = packet == wrapUpPacketForCopy ? packet : nil
        if copiedWrapUpPacket != nil, let selectedMemberID {
            closedRoutedCallIDs.insert(selectedMemberID)
            closedRoutedCallSnapshots[selectedMemberID] = ClosedRoutedCallSnapshot(
                selectedProcedureCode: selectedProcedureCode,
                coverageResult: coverageResult,
                callNoteDraft: callNoteDraft,
                appendedCallNotes: appendedCallNotes,
                copiedWrapUpPacket: copiedWrapUpPacket,
                queuedEscalationReason: queuedEscalationReason
            )
        }
    }

    @discardableResult
    public func rehearseVoicePromptSuggestion(_ suggestion: VoicePromptSuggestion) -> VoicePromptRehearsalResult {
        appendTranscript(.caller, suggestion.phrase)

        let result = voicePromptRehearsalResult(for: suggestion)
        appendTranscript(.assistant, result.responseText)
        log(
            "Voice prompt rehearsed",
            detail: "\(suggestion.title): \(result.responseText)",
            status: result.ok ? .success : .blocked
        )
        lastVoicePromptRehearsal = VoicePromptRehearsalReceipt(
            id: "\(suggestion.id)_\(auditEvents.count)",
            title: suggestion.title,
            phrase: suggestion.phrase,
            responseText: result.responseText,
            systemImage: suggestion.systemImage,
            ok: result.ok
        )
        return result
    }

    public func selectMember(_ id: MemberProfile.ID) {
        if restoreClosedRoutedCallSnapshot(for: id) {
            return
        }

        selectedMemberID = id
        if let member = SampleData.member(id: id) {
            selectedProcedureCode = demoScenario(for: member).procedureCode
        }
        clearCaseProgress()
        resetVoiceConsole(
            title: "Routed call selected",
            detail: selectedCaseReadyDetail()
        )
    }

    @discardableResult
    public func selectRoutedCallProgressItem(_ id: RoutedCallQueueProgressItem.ID) -> Bool {
        guard members.contains(where: { $0.id == id }) else {
            return false
        }

        selectMember(id)
        return true
    }

    public func reopenRoutedCall(_ id: MemberProfile.ID) {
        let wasClosed = closedRoutedCallIDs.remove(id) != nil
        closedRoutedCallSnapshots[id] = nil
        selectedMemberID = id
        if let member = SampleData.member(id: id) {
            selectedProcedureCode = demoScenario(for: member).procedureCode
        }
        clearCaseProgress()
        resetVoiceConsole(
            title: wasClosed ? "Routed call reopened" : "Routed call selected",
            detail: selectedCaseReadyDetail()
        )
    }

    @discardableResult
    public func selectNextRoutedCall() -> Bool {
        selectRelativeRoutedCall(offset: 1)
    }

    @discardableResult
    public func selectPreviousRoutedCall() -> Bool {
        selectRelativeRoutedCall(offset: -1)
    }

    public func selectProcedure(_ code: String) {
        let wasClosed = reopenSelectedRoutedCallIfNeeded()
        selectedProcedureCode = code
        clearCaseProgress()
        resetVoiceConsole(
            title: wasClosed ? "Routed call reopened" : "Procedure selected",
            detail: selectedCaseReadyDetail()
        )
    }

    @discardableResult
    public func restoreRoutedProcedure() -> Bool {
        guard let routedProcedureCode,
              selectedProcedureCode != routedProcedureCode
        else {
            return false
        }

        selectedProcedureCode = routedProcedureCode
        let wasClosed = reopenSelectedRoutedCallIfNeeded()
        clearCaseProgress()
        resetVoiceConsole(
            title: wasClosed ? "Routed call reopened" : "Routed service restored",
            detail: selectedCaseReadyDetail()
        )
        return true
    }

    public func clearProcedureSearch() {
        searchText = ""
    }

    public func resetDemo() {
        selectedMemberID = SampleData.members.first?.id
        selectedProcedureCode = SampleData.procedures.first?.code
        activeSection = .overview
        coverageResult = nil
        transcript = [
            CallTranscriptEntry(role: .system, text: "Synthetic benefits demo reset.")
        ]
        auditEvents = [
            AuditEvent(title: "Demo reset", detail: "State restored to the first routed call.", status: .info)
        ]
        callNoteDraft = ""
        appendedCallNotes = []
        searchText = ""
        pendingAssistantText = ""
        copiedMemberAnswer = nil
        copiedCallNote = nil
        copiedTalkTrack = nil
        copiedEscalationHandoff = nil
        copiedWrapUpPacket = nil
        queuedEscalationReason = nil
        lastVoicePromptRehearsal = nil
        closedRoutedCallIDs = []
        closedRoutedCallSnapshots = [:]
        isRunningDemo = false
        demoStage = .idle
    }

    public func refreshOpenAIKeySource() {
        applyOpenAIKeySourceSnapshot(Self.loadOpenAIKeySourceSnapshot())
    }

    public func refreshOpenAIKeySourceInBackground() {
        Task.detached(priority: .utility) {
            let snapshot = Self.loadOpenAIKeySourceSnapshot()
            await MainActor.run {
                self.applyOpenAIKeySourceSnapshot(snapshot)
            }
        }
    }

    private nonisolated static func loadOpenAIKeySourceSnapshot() -> OpenAIKeySourceSnapshot {
        let hasStoredKey: Bool
        do {
            hasStoredKey = try OpenAIAPIKeyStore.savedKeyExists()
        } catch {
            return OpenAIKeySourceSnapshot(source: .missing, errorMessage: error.localizedDescription)
        }

        let environmentKey = ProcessInfo.processInfo.environment["OPENAI_API_KEY"]
        return OpenAIKeySourceSnapshot(
            source: OpenAIAPIKeyValidator.resolvePresence(hasStoredKey: hasStoredKey, environment: environmentKey),
            errorMessage: nil
        )
    }

    private func applyOpenAIKeySourceSnapshot(_ snapshot: OpenAIKeySourceSnapshot) {
        openAIKeySource = snapshot.source
        keyManagementMessage = snapshot.errorMessage ?? ""
    }

    public func savePendingOpenAIAPIKey() {
        do {
            try OpenAIAPIKeyStore.save(pendingOpenAIAPIKey)
            pendingOpenAIAPIKey = ""
            refreshOpenAIKeySource()
            realtimeConnectionCheck = Self.initialRealtimeConnectionCheck()
            keyManagementMessage = "OpenAI API key saved in macOS Keychain."
            log("API key saved", detail: "A user-provided OpenAI API key is available from Keychain.", status: .success)
        } catch {
            keyManagementMessage = error.localizedDescription
            log("API key save failed", detail: error.localizedDescription, status: .failure)
        }
    }

    public func removeSavedOpenAIAPIKey() {
        do {
            try OpenAIAPIKeyStore.delete()
            pendingOpenAIAPIKey = ""
            refreshOpenAIKeySource()
            realtimeConnectionCheck = Self.initialRealtimeConnectionCheck()
            keyManagementMessage = "Saved OpenAI API key removed."
            log("API key removed", detail: "Keychain value was removed. The app will fall back to OPENAI_API_KEY if present.", status: .info)
        } catch {
            keyManagementMessage = error.localizedDescription
            log("API key removal failed", detail: error.localizedDescription, status: .failure)
        }
    }

    public func toggleVoiceSession() async {
        switch voiceStatus {
        case .idle, .failed:
            await connectRealtimeSession()
        case .mock, .connecting, .live:
            disconnectRealtimeSession()
        }
    }

    public func connectRealtimeSession() async {
        guard case .connecting = voiceStatus else {
            voiceStatus = .connecting
            return await startRealtimeConnection()
        }
    }

    private func startRealtimeConnection() async {
        let resolution: OpenAIAPIKeyResolution
        do {
            resolution = try await Self.resolveRealtimeAPIKey()
        } catch {
            voiceStatus = .failed(error.localizedDescription)
            log("Realtime failed", detail: error.localizedDescription, status: .failure)
            return
        }

        openAIKeySource = resolution.source

        guard let apiKey = resolution.key, !apiKey.isEmpty else {
            voiceStatus = .mock
            appendTranscript(.system, "Mock voice mode active. Add an OpenAI API key in Settings or set OPENAI_API_KEY before launch to connect to gpt-realtime-2.")
            log("Voice mode", detail: "No OpenAI API key configured; using deterministic mock mode.", status: .info)
            return
        }

        do {
            realtimeTurnCaptureState = .starting
            log("Mic preflight requested", detail: "Checking macOS microphone access and local PCM capture before opening the Realtime session.", status: .info)
            try await verifyRealtimeMicrophonePreflight()
            realtimeTurnCaptureState = .idle
            log("Mic preflight ready", detail: "Local microphone capture produced PCM buffers for live Realtime voice.", status: .success)
        } catch {
            realtimeMicrophonePreflightPassed = false
            realtimeTurnCaptureState = .failed(error.localizedDescription)
            voiceStatus = .failed(error.localizedDescription)
            log("Realtime microphone blocked", detail: error.localizedDescription, status: .failure)
            return
        }

        let client = OpenAIRealtimeWebSocketClient()
        do {
            try await client.connect(apiKey: apiKey, safetyIdentifier: selectedMemberID.map { "benefit-demo-\($0)" })

            let createdEvent = try await client.receiveText(timeoutSeconds: 10)
            if let errorMessage = RealtimeEventParser.errorMessage(from: createdEvent) {
                throw RealtimeClientError.serverError(errorMessage)
            }
            if RealtimeEventParser.eventType(from: createdEvent) != "session.created" {
                log("Realtime event", detail: RealtimeEventParser.eventType(from: createdEvent) ?? "unknown initial event", status: .info)
            }

            try await client.send(realtimeSessionUpdateEvent())

            let updatedEvent = try await client.receiveText(timeoutSeconds: 10)
            if let errorMessage = RealtimeEventParser.errorMessage(from: updatedEvent) {
                throw RealtimeClientError.serverError(errorMessage)
            }
            if RealtimeEventParser.eventType(from: updatedEvent) != "session.updated" {
                log("Realtime event", detail: RealtimeEventParser.eventType(from: updatedEvent) ?? "unknown update event", status: .info)
            }

            realtimeClient = client
            voiceStatus = .live
            try await startRealtimeTurnAudioSend(client: client)
            try audioPlayer.start()
            realtimeTurnCaptureState = .recording
            listenForRealtimeEvents(client)
            appendTranscript(.system, "Live Realtime session connected with \(RealtimeSessionFactory.modelID), voice \(selectedRealtimeVoice.id). Listening for your first command.")
            log("Realtime connected", detail: "Using \(resolution.source.title). Session update sent with voice \(selectedRealtimeVoice.id), \(RealtimeToolCatalog.tools.count) tools, semantic VAD, and continuous mic streaming. No startup response is created, so the first assistant audio waits for user speech.", status: .success)
        } catch {
            realtimePlaybackDrainTask?.cancel()
            realtimePlaybackDrainTask = nil
            realtimeDeferredResponseTask?.cancel()
            realtimeDeferredResponseTask = nil
            realtimeDeferredResponseRetryCount = 0
            realtimeAudioSendTask?.cancel()
            realtimeAudioSendTask = nil
            realtimeAudioSendPipeline?.finish()
            realtimeAudioSendPipeline = nil
            realtimeTurnCaptureState = .idle
            realtimeAssistantResponseActive = false
            realtimeAssistantAudioOutputActive = false
            realtimeMicUplinkGate.setAssistantOutputActive(false)
            resetRealtimeMicDiagnostics()
            resetRealtimeTurnTiming()
            microphoneStreamer.stop()
            audioPlayer.stop()
            await client.disconnect()
            realtimeClient = nil
            realtimeListenTask?.cancel()
            realtimeListenTask = nil
            voiceStatus = .failed(error.localizedDescription)
            log("Realtime failed", detail: error.localizedDescription, status: .failure)
        }
    }

    public func disconnectRealtimeSession() {
        realtimeListenTask?.cancel()
        realtimeListenTask = nil
        realtimePlaybackDrainTask?.cancel()
        realtimePlaybackDrainTask = nil
        realtimeDeferredResponseTask?.cancel()
        realtimeDeferredResponseTask = nil
        realtimeDeferredResponseRetryCount = 0
        realtimeAudioSendTask?.cancel()
        realtimeAudioSendTask = nil
        realtimeAudioSendPipeline?.finish()
        realtimeAudioSendPipeline = nil
        realtimeTurnCaptureState = .idle
        realtimeAssistantResponseActive = false
        realtimeAssistantAudioOutputActive = false
        realtimeMicUplinkGate.setAssistantOutputActive(false)
        realtimeMicrophonePreflightPassed = false
        realtimeMicrophoneVoiceProcessingEnabled = true
        resetRealtimeMicDiagnostics()
        resetRealtimeTurnTiming()
        microphoneStreamer.stop()
        audioPlayer.stop()
        Task { await realtimeClient?.disconnect() }
        realtimeClient = nil
        voiceStatus = .idle
        log("Voice session stopped", detail: "Realtime transport disconnected.", status: .info)
    }

    private func startRealtimeTurnAudioSend(client: OpenAIRealtimeWebSocketClient) async throws {
        if !realtimeMicrophonePreflightPassed {
            try await requireRealtimeMicrophonePermission()
        }

        resetRealtimeMicDiagnostics()
        let audioSendPipeline = RealtimeAudioSendPipeline()
        realtimeAudioSendPipeline = audioSendPipeline
        realtimeMicUplinkGate.setVoiceProcessingEnabled(realtimeMicrophoneVoiceProcessingEnabled)
        realtimeMicUplinkGate.setAssistantOutputActive(realtimeAssistantAudioOutputActive)
        try audioPlayer.setVoiceProcessingEnabled(realtimeMicrophoneVoiceProcessingEnabled)
        realtimeAudioSendTask?.cancel()
        realtimeAudioSendTask = Task.detached(priority: .userInitiated) { [weak self] in
            do {
                var didLogFirstChunk = false
                for await chunk in audioSendPipeline.chunks {
                    if Task.isCancelled { break }
                    try await client.sendInputAudioPCM16(chunk)
                    if !didLogFirstChunk {
                        didLogFirstChunk = true
                        await self?.log("Mic audio streaming", detail: "PCM16 input chunks are being sent to Realtime.", status: .info)
                    }
                }
            } catch {
                guard !Task.isCancelled else { return }
                await self?.handleRealtimeAudioSendFailure(error)
            }
        }
        let micUplinkGate = realtimeMicUplinkGate
        microphoneStreamer.onPCM16Chunk = { [weak audioSendPipeline] chunk in
            guard micUplinkGate.shouldSendMicChunk() else { return }
            audioSendPipeline?.enqueue(chunk)
        }
        microphoneStreamer.onChunkStats = { [weak self] stats in
            Task { @MainActor in
                self?.handleRealtimeMicStats(stats)
            }
        }
        let captureInfo = try microphoneStreamer.start(useVoiceProcessing: realtimeMicrophoneVoiceProcessingEnabled)
        log("Mic capture started", detail: captureInfo.summary, status: .info)
        let processingDetail = realtimeMicrophoneVoiceProcessingEnabled ? "with macOS voice processing" : "without macOS voice processing after preflight fallback"
        log("Voice listening", detail: "Microphone is streaming continuously \(processingDetail) so Realtime semantic VAD can detect turns and barge-in.", status: .info)
    }

    private func requireRealtimeMicrophonePermission() async throws {
        switch await microphoneStreamer.requestMicrophoneAccessIfNeeded() {
        case .granted:
            break
        case .denied:
            throw RealtimeAudioBridgeError.microphonePermissionDenied
        case .timedOut:
            log("Mic permission unresolved", detail: "macOS did not return a permission callback, so the app will verify AVAudioEngine capture directly.", status: .info)
        }
    }

    private func verifyRealtimeMicrophonePreflight() async throws {
        realtimeMicrophonePreflightPassed = false
        try await requireRealtimeMicrophonePermission()

        do {
            if let captureInfo = try await verifyRealtimeMicrophoneCapture(useVoiceProcessing: true) {
                realtimeMicrophoneVoiceProcessingEnabled = true
                realtimeMicrophonePreflightPassed = true
                log("Mic preflight selected", detail: "\(captureInfo.summary). Voice processing is the default so echo cancellation can support duplex interruption.", status: .success)
                return
            }
        } catch {
            log("Mic voice processing unavailable", detail: "Voice processing preflight failed: \(error.localizedDescription)", status: .info)
        }

        log("Mic voice processing fallback", detail: "Voice processing did not emit input buffers, so the app will try normal microphone capture as a compatibility fallback.", status: .info)
        if let captureInfo = try await verifyRealtimeMicrophoneCapture(useVoiceProcessing: false) {
            realtimeMicrophoneVoiceProcessingEnabled = false
            realtimeMicrophonePreflightPassed = true
            log("Mic preflight selected", detail: "\(captureInfo.summary). Normal capture is only being used because voice processing did not produce buffers.", status: .success)
            return
        }

        throw RealtimeAudioBridgeError.microphoneCaptureTimedOut
    }

    private func verifyRealtimeMicrophoneCapture(useVoiceProcessing: Bool) async throws -> RealtimeMicrophoneCaptureInfo? {
        let probe = RealtimeMicrophonePreflightProbe()
        microphoneStreamer.onPCM16Chunk = { chunk in
            probe.noteChunk(chunk)
        }
        microphoneStreamer.onChunkStats = nil

        do {
            try audioPlayer.setVoiceProcessingEnabled(useVoiceProcessing)
            let captureInfo = try microphoneStreamer.start(useVoiceProcessing: useVoiceProcessing)
            log("Mic preflight started", detail: captureInfo.summary, status: .info)
            let didReceiveChunk = await probe.waitForFirstChunk(timeoutSeconds: 2)
            microphoneStreamer.stop()

            return didReceiveChunk ? captureInfo : nil
        } catch {
            microphoneStreamer.stop()
            throw error
        }
    }

    private func resetRealtimeMicDiagnostics() {
        realtimeDidLogNonSilentMicAudio = false
        realtimeDidLogSilentMicWarning = false
        realtimeLastMicLevelLogChunk = 0
        realtimeMicInputSummary = "Waiting for microphone samples."
        realtimeSpeechDetectionSummary = "Realtime has not heard speech."
        realtimeLastTurnSummary = "No live turn yet."
    }

    private func resetRealtimeTurnTiming() {
        resetRealtimeUserTurnTiming()
        realtimeAssistantOutputStartedAt = nil
    }

    private func resetRealtimeUserTurnTiming() {
        realtimeSpeechStartedAt = nil
        realtimeSpeechStoppedAt = nil
        realtimeAudioCommittedAt = nil
        realtimeFirstOutputAt = nil
        realtimeSpeechDetectionSummary = "Realtime has not heard speech."
    }

    private func realtimeLatencyMilliseconds(from start: Date?, to end: Date?) -> Int? {
        guard let start, let end else { return nil }
        return max(Int(end.timeIntervalSince(start) * 1_000), 0)
    }

    private func realtimeLatencyDetail(_ label: String, milliseconds: Int, warningThreshold: Int) -> (detail: String, status: AuditStatus) {
        let status: AuditStatus = milliseconds <= warningThreshold ? .success : .blocked
        let state = milliseconds <= warningThreshold ? "ok" : "slow"
        return ("\(label) \(state): \(milliseconds) ms (warning threshold \(warningThreshold) ms).", status)
    }

    private func noteRealtimeFirstOutputIfNeeded() {
        guard realtimeFirstOutputAt == nil else { return }
        let outputAt = Date()
        realtimeFirstOutputAt = outputAt
        if realtimeAssistantResponseActive,
           realtimeAssistantOutputStartedAt == nil {
            realtimeAssistantOutputStartedAt = outputAt
        }

        if let latency = realtimeLatencyMilliseconds(from: realtimeAudioCommittedAt, to: outputAt) {
            let measurement = realtimeLatencyDetail("First output latency", milliseconds: latency, warningThreshold: 1_500)
            log("Realtime latency", detail: measurement.detail, status: measurement.status)
        }
    }

    private func handleRealtimeMicStats(_ stats: RealtimeMicrophoneChunkStats) {
        realtimeMicInputSummary = "\(stats.summary)."
        if stats.isLikelySpeech {
            realtimeSpeechDetectionSummary = "Local mic sees speech-level input; waiting for Realtime VAD."
            if !realtimeDidLogNonSilentMicAudio {
                realtimeDidLogNonSilentMicAudio = true
                log("Mic detected speech", detail: "\(stats.summary). Forwarding speech-level PCM to Realtime.", status: .success)
            }
            return
        }

        if stats.chunkIndex - realtimeLastMicLevelLogChunk >= 200 {
            realtimeLastMicLevelLogChunk = stats.chunkIndex
            log("Mic level", detail: "\(stats.summary). Waiting for speech-level input.", status: .info)
        }

        if stats.chunkIndex >= 150,
           !realtimeDidLogSilentMicWarning,
           !realtimeDidLogNonSilentMicAudio {
            realtimeDidLogSilentMicWarning = true
            log("Mic input looks silent", detail: "\(stats.summary). The app is capturing buffers, but speech is not reaching the selected macOS input device.", status: .blocked)
            realtimeSpeechDetectionSummary = "Local mic buffers are present, but speech level is not reaching the app."
        }
    }

    private func stopRealtimeTurnAudioSend(drain: Bool) async throws {
        microphoneStreamer.stop()
        realtimeAudioSendPipeline?.finish()

        if drain {
            try await realtimeAudioSendTask?.value
        } else {
            realtimeAudioSendTask?.cancel()
        }

        realtimeAudioSendTask = nil
        realtimeAudioSendPipeline = nil
        resetRealtimeMicDiagnostics()
    }

    private func listenForRealtimeEvents(_ client: OpenAIRealtimeWebSocketClient) {
        realtimeListenTask?.cancel()
        realtimeListenTask = Task { [weak self] in
            do {
                for try await message in await client.messages() {
                    await self?.handleRealtimeMessage(message, client: client)
                }
            } catch {
                self?.handleRealtimeFailure(error)
            }
        }
    }

    private func handleRealtimeMessage(_ message: String, client: OpenAIRealtimeWebSocketClient) async {
        if let errorMessage = RealtimeEventParser.errorMessage(from: message) {
            let errorCode = RealtimeEventParser.errorCode(from: message)
            if errorCode == "response_cancel_not_active" {
                realtimeAssistantResponseActive = false
                audioPlayer.resetPlaybackTracking()
                log("Realtime cancel ignored", detail: errorMessage, status: .info)
                return
            }
            if errorCode == "conversation_already_has_active_response" {
                log("Realtime response deferred", detail: errorMessage, status: .info)
                if case .live = voiceStatus,
                   realtimeDeferredResponseRetryCount < 4 {
                    realtimeDeferredResponseRetryCount += 1
                    scheduleRealtimeToolResponseCreate(client: client)
                }
                return
            }
            handleRealtimeFailureMessage(errorMessage)
            return
        }

        let eventType = RealtimeEventParser.eventType(from: message)

        if RealtimeEventParser.isResponseStarted(message) {
            realtimeDeferredResponseRetryCount = 0
            realtimeAssistantResponseActive = true
            realtimeAssistantAudioOutputActive = false
            if case .live = voiceStatus {
                realtimeTurnCaptureState = .recording
            }
        }

        if RealtimeEventParser.isResponseDone(message) {
            realtimeAssistantResponseActive = false
            if !realtimeAssistantAudioOutputActive {
                realtimeMicUplinkGate.setAssistantOutputActive(false)
            }
        }

        if RealtimeEventParser.isResponseCancelled(message) {
            realtimeAssistantResponseActive = false
            realtimeAssistantAudioOutputActive = false
            realtimeMicUplinkGate.setAssistantOutputActive(false)
            log("Realtime response cancelled", detail: "Server cancelled the in-progress assistant response.", status: .info)
            await stopAssistantPlaybackForInterruption(client: client)
        }

        if let eventType,
           eventType == "session.updated" || eventType == "session.created" {
            log("Realtime event", detail: eventType, status: .info)
        }

        if RealtimeEventParser.isInputSpeechStarted(message) {
            let speechStartedAt = Date()
            let wasAssistantResponseActive = realtimeAssistantResponseActive
            if !wasAssistantResponseActive {
                resetRealtimeUserTurnTiming()
            }
            realtimeSpeechStartedAt = speechStartedAt
            if wasAssistantResponseActive,
               let latency = realtimeLatencyMilliseconds(from: realtimeAssistantOutputStartedAt, to: speechStartedAt) {
                let measurement = realtimeLatencyDetail("Barge-in detection latency", milliseconds: latency, warningThreshold: 500)
                log("Realtime latency", detail: measurement.detail, status: measurement.status)
            }
            realtimeSpeechDetectionSummary = "Realtime heard speech."
            realtimeLastTurnSummary = "User speech started."
            log("Realtime heard speech", detail: "Realtime reported user audio start.", status: .info)
            if wasAssistantResponseActive {
                log("Realtime barge-in", detail: "Assistant audio is still playing; stopping playback for barge-in and truncating unplayed audio.", status: .info)
            }
            await handleRealtimeInputSpeechStarted(client: client)
        }

        if RealtimeEventParser.isInputSpeechStopped(message) {
            realtimeSpeechStoppedAt = Date()
            realtimeLastTurnSummary = "User speech ended; waiting for commit."
            log("Realtime speech ended", detail: "Realtime reported user audio stop.", status: .info)
        }

        if RealtimeEventParser.isInputAudioCommitted(message) {
            let committedAt = Date()
            realtimeAudioCommittedAt = committedAt
            realtimeLastTurnSummary = "Realtime committed user audio."
            log("Realtime audio committed", detail: "User audio was accepted into a Realtime turn.", status: .success)
            if let latency = realtimeLatencyMilliseconds(from: realtimeSpeechStoppedAt, to: committedAt) {
                let measurement = realtimeLatencyDetail("VAD commit latency", milliseconds: latency, warningThreshold: 500)
                log("Realtime latency", detail: measurement.detail, status: measurement.status)
            }
        }

        if let inputTranscript = RealtimeEventParser.inputAudioTranscript(from: message),
           !inputTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            appendTranscript(.advocate, inputTranscript)
            realtimeLastTurnSummary = "Transcript: \(inputTranscript)"
            log("Realtime transcribed input", detail: inputTranscript, status: .success)
        }

        if let delta = RealtimeEventParser.transcriptDelta(from: message) {
            noteRealtimeFirstOutputIfNeeded()
            pendingAssistantText += delta
        }

        if let audio = RealtimeEventParser.outputAudioChunk(from: message) {
            if !realtimeAssistantAudioOutputActive {
                realtimeAssistantAudioOutputActive = true
                realtimeMicUplinkGate.setAssistantOutputActive(true)
                if case .live = voiceStatus {
                    let detail = realtimeMicrophoneVoiceProcessingEnabled
                        ? "Assistant audio is streaming; voice-processed mic remains live so barge-in can cancel and truncate playback."
                        : "Assistant audio is streaming; normal mic uplink is gated during playback so speaker echo cannot cancel the response."
                    log("Assistant audio active", detail: detail, status: .info)
                }
            }
            noteRealtimeFirstOutputIfNeeded()
            audioPlayer.enqueueOutputAudio(audio)
        }

        if RealtimeEventParser.isOutputAudioDone(message) {
            audioPlayer.flushPendingOutputAudio()
            log("Realtime audio output complete", detail: "All assistant audio deltas for this response have arrived; local playback may still be draining.", status: .info)
        }

        let finalTranscript = RealtimeEventParser.finalTranscript(from: message)
        let functionCalls = RealtimeEventParser.functionCalls(from: message)
        var didScheduleSpokenToolFollowUp = false

        if let finalTranscript {
            pendingAssistantText = ""
            appendTranscript(.assistant, finalTranscript)
        }

        for call in functionCalls {
            noteRealtimeFirstOutputIfNeeded()
            realtimeLastTurnSummary = "Tool call: \(call.name)"
            let output = executeTool(name: call.name, arguments: call.arguments)
            let shouldCreateSpokenFollowUp = call.name != NavigatorToolName.waitForUser.rawValue
                && output.shouldCreateSpokenFollowUp
            do {
                try await client.sendFunctionOutput(
                    callID: call.callID,
                    output: output,
                    shouldCreateResponse: false
                )
                if shouldCreateSpokenFollowUp {
                    didScheduleSpokenToolFollowUp = true
                    if case .live = voiceStatus {
                        realtimeTurnCaptureState = .waitingForAssistant
                    }
                    scheduleRealtimeToolResponseCreate(client: client)
                } else if case .live = voiceStatus {
                    realtimeTurnCaptureState = .recording
                }
            } catch {
                log("Function output failed", detail: error.localizedDescription, status: .failure)
            }
        }

        if RealtimeEventParser.isResponseDone(message),
           !didScheduleSpokenToolFollowUp,
           case .live = voiceStatus {
            scheduleRealtimeMicReadinessAfterPlaybackDrains(client: client)
        }
    }

    private func scheduleRealtimeToolResponseCreate(client: OpenAIRealtimeWebSocketClient) {
        realtimeDeferredResponseTask?.cancel()
        realtimeDeferredResponseTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard let self,
                  case .live = self.voiceStatus
            else { return }
            do {
                try await client.createResponse(RealtimeSessionFactory.conciseVoiceResponseCreateEvent())
                self.log("Realtime response requested", detail: "Created the assistant follow-up after tool output was accepted.", status: .info)
            } catch {
                self.log("Realtime response create deferred", detail: error.localizedDescription, status: .blocked)
            }
        }
    }

    private func ensureRealtimeMicStreaming(client: OpenAIRealtimeWebSocketClient) async {
        guard realtimeAudioSendTask == nil,
              realtimeAudioSendPipeline == nil
        else {
            realtimeTurnCaptureState = .recording
            return
        }

        do {
            realtimeTurnCaptureState = .starting
            log("Mic capture requested", detail: "Starting native microphone capture for the next Realtime VAD turn.", status: .info)
            try await startRealtimeTurnAudioSend(client: client)
            realtimeTurnCaptureState = .recording
        } catch {
            handleRealtimeAudioSendFailure(error)
        }
    }

    private func scheduleRealtimeMicReadinessAfterPlaybackDrains(client: OpenAIRealtimeWebSocketClient) {
        realtimePlaybackDrainTask?.cancel()
        let remainingMilliseconds = audioPlayer.remainingPlaybackMilliseconds()
        let delayMilliseconds = remainingMilliseconds > 0 ? min(remainingMilliseconds + 750, 30_000) : 0
        if delayMilliseconds > 0 {
            log("Playback drain scheduled", detail: "Keeping mic live for barge-in while waiting \(delayMilliseconds) ms before clearing assistant playback tracking.", status: .info)
        }
        realtimePlaybackDrainTask = Task { @MainActor [weak self] in
            if delayMilliseconds > 0 {
                try? await Task.sleep(nanoseconds: UInt64(delayMilliseconds) * 1_000_000)
            }
            guard let self,
                  case .live = self.voiceStatus
            else { return }
            self.audioPlayer.resetPlaybackTracking()
            self.realtimeAssistantAudioOutputActive = false
            self.realtimeMicUplinkGate.setAssistantOutputActive(false)
            if self.realtimeAudioSendTask == nil || self.realtimeAudioSendPipeline == nil {
                await self.ensureRealtimeMicStreaming(client: client)
            } else {
                self.realtimeTurnCaptureState = .recording
            }
        }
    }

    private func handleRealtimeInputSpeechStarted(client: OpenAIRealtimeWebSocketClient) async {
        pendingAssistantText = ""
        await stopAssistantPlaybackForInterruption(client: client)
    }

    private func stopAssistantPlaybackForInterruption(client: OpenAIRealtimeWebSocketClient) async {
        realtimePlaybackDrainTask?.cancel()
        realtimePlaybackDrainTask = nil
        realtimeDeferredResponseTask?.cancel()
        realtimeDeferredResponseTask = nil
        realtimeDeferredResponseRetryCount = 0
        realtimeAssistantAudioOutputActive = false
        realtimeMicUplinkGate.setAssistantOutputActive(false)
        guard let interruption = audioPlayer.interruptPlayback() else {
            return
        }

        do {
            try await client.send(interruption.truncateEvent())
            log(
                "Realtime interrupted",
                detail: "Stopped assistant audio and truncated \(interruption.itemID) at \(interruption.audioEndMilliseconds) ms.",
                status: .info
            )
        } catch {
            log("Realtime truncation failed", detail: error.localizedDescription, status: .failure)
        }
    }

    private func handleRealtimeFailure(_ error: Error) {
        if Task.isCancelled { return }
        realtimePlaybackDrainTask?.cancel()
        realtimePlaybackDrainTask = nil
        realtimeDeferredResponseTask?.cancel()
        realtimeDeferredResponseTask = nil
        realtimeDeferredResponseRetryCount = 0
        realtimeAudioSendTask?.cancel()
        realtimeAudioSendTask = nil
        realtimeAudioSendPipeline?.finish()
        realtimeAudioSendPipeline = nil
        realtimeTurnCaptureState = .idle
        realtimeAssistantAudioOutputActive = false
        realtimeMicUplinkGate.setAssistantOutputActive(false)
        resetRealtimeMicDiagnostics()
        resetRealtimeTurnTiming()
        microphoneStreamer.stop()
        audioPlayer.stop()
        voiceStatus = .failed(error.localizedDescription)
        log("Realtime listener stopped", detail: error.localizedDescription, status: .failure)
    }

    private func handleRealtimeFailureMessage(_ message: String) {
        realtimePlaybackDrainTask?.cancel()
        realtimePlaybackDrainTask = nil
        realtimeDeferredResponseTask?.cancel()
        realtimeDeferredResponseTask = nil
        realtimeDeferredResponseRetryCount = 0
        realtimeAudioSendTask?.cancel()
        realtimeAudioSendTask = nil
        realtimeAudioSendPipeline?.finish()
        realtimeAudioSendPipeline = nil
        realtimeTurnCaptureState = .idle
        realtimeAssistantAudioOutputActive = false
        realtimeMicUplinkGate.setAssistantOutputActive(false)
        resetRealtimeMicDiagnostics()
        resetRealtimeTurnTiming()
        microphoneStreamer.stop()
        audioPlayer.stop()
        Task { await realtimeClient?.disconnect() }
        realtimeClient = nil
        realtimeListenTask?.cancel()
        realtimeListenTask = nil
        voiceStatus = .failed(message)
        appendTranscript(.system, "Realtime connection failed: \(message)")
        log("Realtime API error", detail: message, status: .failure)
    }

    private func handleRealtimeAudioSendFailure(_ error: Error) {
        if case .live = voiceStatus {
            voiceStatus = .failed(error.localizedDescription)
        }
        realtimePlaybackDrainTask?.cancel()
        realtimePlaybackDrainTask = nil
        realtimeDeferredResponseTask?.cancel()
        realtimeDeferredResponseTask = nil
        realtimeDeferredResponseRetryCount = 0
        realtimeAudioSendTask?.cancel()
        realtimeAudioSendTask = nil
        realtimeAudioSendPipeline?.finish()
        realtimeAudioSendPipeline = nil
        realtimeTurnCaptureState = .failed(error.localizedDescription)
        resetRealtimeMicDiagnostics()
        microphoneStreamer.stop()
        audioPlayer.stop()
        log("Realtime audio send failed", detail: error.localizedDescription, status: .failure)
    }

    public func runDemoScenario() async {
        guard !isRunningDemo else { return }
        let scenario = demoScenario(for: selectedMember ?? SampleData.members[0])
        selectedMemberID = scenario.memberID
        closedRoutedCallIDs.remove(scenario.memberID)
        closedRoutedCallSnapshots[scenario.memberID] = nil
        selectedProcedureCode = scenario.procedureCode
        activeSection = .overview
        coverageResult = nil
        callNoteDraft = ""
        appendedCallNotes = []
        searchText = ""
        pendingAssistantText = ""
        copiedMemberAnswer = nil
        copiedCallNote = nil
        copiedTalkTrack = nil
        copiedEscalationHandoff = nil
        copiedWrapUpPacket = nil
        queuedEscalationReason = nil
        lastVoicePromptRehearsal = nil
        transcript = [
            CallTranscriptEntry(role: .system, text: "Synthetic benefits demo. No real member data is loaded.")
        ]
        auditEvents = [
            AuditEvent(title: "Demo started", detail: "Running \(scenario.title).", status: .info)
        ]

        isRunningDemo = true
        demoStage = .listening
        defer { isRunningDemo = false }

        appendTranscript(.caller, scenario.callerLine)
        appendTranscript(.advocate, "I can check that. I have the member number as \(scenario.memberNumber).")
        appendTranscript(.assistant, scenario.assistantLine)
        try? await Task.sleep(nanoseconds: demoListeningPauseNanoseconds)
        demoStage = .memberLookup
        _ = executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string(scenario.memberNumber)
        ])
        try? await Task.sleep(nanoseconds: demoStagePauseNanoseconds)
        demoStage = .procedureMatch
        _ = executeTool(name: NavigatorToolName.searchProcedure.rawValue, arguments: [
            "query": .string(scenario.procedureQuery)
        ])
        try? await Task.sleep(nanoseconds: demoStagePauseNanoseconds)
        demoStage = .coverageCheck
        _ = executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string(scenario.procedureCode)
        ])
        try? await Task.sleep(nanoseconds: demoStagePauseNanoseconds)
        demoStage = .planNotes
        _ = executeTool(name: NavigatorToolName.getPlanNotes.rawValue, arguments: [:])
        try? await Task.sleep(nanoseconds: demoStagePauseNanoseconds)
        demoStage = .noteDraft
        let note = executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [
            "additional_context": .string(scenario.noteContext)
        ])
        appendTranscript(.assistant, note.responseText)
        demoStage = .done
    }

    private func voicePromptRehearsalResult(for suggestion: VoicePromptSuggestion) -> VoicePromptRehearsalResult {
        switch suggestion.id {
        case "check_coverage":
            return runCoverageVoiceRehearsal()
        case "confirm_service":
            return VoicePromptRehearsalResult(ok: true, responseText: currentServiceConfirmation)
        case "draft_note", "cautious_note":
            let output = executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [
                "additional_context": .string("Voice rehearsal asked for a source-aligned call note.")
            ])
            return VoicePromptRehearsalResult(ok: output.ok, responseText: output.responseText)
        case "held_note":
            return VoicePromptRehearsalResult(ok: !callNoteDraft.isEmpty, responseText: heldNoteReadout)
        case "explain_answer", "read_answer":
            guard let answer = memberAnswerText else {
                return VoicePromptRehearsalResult(ok: false, responseText: "Run coverage before reading the member-facing answer.")
            }
            return VoicePromptRehearsalResult(ok: true, responseText: answer)
        case "append_note":
            let output = appendConfirmedCallNote()
            return VoicePromptRehearsalResult(ok: output.ok, responseText: output.responseText)
        case "queue_review":
            let output = queueRecommendedEscalation()
            return VoicePromptRehearsalResult(ok: output.ok, responseText: output.responseText)
        case "copy_packet":
            guard let packet = wrapUpPacketForCopy else {
                return VoicePromptRehearsalResult(ok: false, responseText: "The wrap-up packet is not ready yet.")
            }
            return VoicePromptRehearsalResult(
                ok: true,
                responseText: "I copied the final wrap-up packet.",
                pasteboardString: packet
            )
        case "read_source":
            return VoicePromptRehearsalResult(ok: coverageResult != nil, responseText: sourceReadout)
        case "confirm_handoff":
            return VoicePromptRehearsalResult(ok: queuedEscalationReason != nil, responseText: handoffConfirmationReadout)
        case "next_call":
            let didAdvance = selectNextRoutedCall()
            return VoicePromptRehearsalResult(
                ok: didAdvance,
                responseText: didAdvance ? "Moved to \(currentRoutedCallSummary)." : primaryCaseActionHelp
            )
        case "recap_packet":
            guard let packet = wrapUpPacketForCopy else {
                return VoicePromptRehearsalResult(ok: false, responseText: "The copied wrap-up packet is no longer available.")
            }
            return VoicePromptRehearsalResult(ok: true, responseText: packet)
        case "demo_listen":
            return VoicePromptRehearsalResult(ok: true, responseText: "Demo is already running. \(demoStage.detail)")
        case "demo_summarize":
            return VoicePromptRehearsalResult(ok: true, responseText: caseActionDetail)
        default:
            return VoicePromptRehearsalResult(ok: false, responseText: "No rehearsal action is mapped for \(suggestion.title).")
        }
    }

    private func runCoverageVoiceRehearsal() -> VoicePromptRehearsalResult {
        guard let member = selectedMember,
              let procedure = selectedProcedure
        else {
            return VoicePromptRehearsalResult(ok: false, responseText: "Select a routed member and procedure before checking coverage.")
        }

        _ = executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string(member.memberNumber)
        ])
        _ = executeTool(name: NavigatorToolName.searchProcedure.rawValue, arguments: [
            "query": .string(procedure.code)
        ])

        let coverage = executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string(procedure.code)
        ])
        guard coverage.ok else {
            return VoicePromptRehearsalResult(ok: false, responseText: coverage.responseText)
        }

        _ = executeTool(name: NavigatorToolName.getPlanNotes.rawValue, arguments: [:])
        let note = executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [
            "additional_context": .string(member.callReason)
        ])

        guard note.ok else {
            return VoicePromptRehearsalResult(ok: false, responseText: note.responseText)
        }

        return VoicePromptRehearsalResult(
            ok: true,
            responseText: "I checked coverage, loaded the plan notes, and drafted the call note for \(member.displayName)."
        )
    }

    private var currentServiceConfirmation: String {
        [
            "Current routed call: \(currentRoutedCallSummary).",
            "Service: \(selectedServiceSummary).",
            "Authorization: \(authorizationSummary)."
        ].joined(separator: " ")
    }

    private var sourceReadout: String {
        guard coverageResult != nil else {
            return "Run coverage before reading source details."
        }

        return [
            "Source: \(sourceReviewSummary).",
            "Authorization: \(authorizationSummary).",
            memberAnswerText.map { "Member-facing answer: \($0)" }
        ]
        .compactMap { $0 }
        .joined(separator: " ")
    }

    private var heldNoteReadout: String {
        guard !callNoteDraft.isEmpty else {
            return "Draft the call note before reviewing held note details."
        }

        let route = escalationRecommendation?.route ?? "Clinical Review"
        return [
            "Held note is drafted but not appendable until \(route) is queued.",
            "Draft note: \(callNoteDraft)"
        ].joined(separator: " ")
    }

    private var handoffConfirmationReadout: String {
        guard queuedEscalationReason != nil else {
            let route = escalationRecommendation?.route ?? "Clinical Review"
            return "Queue \(route) before confirming the handoff."
        }

        return [
            escalationHandoffForCopy.map { "Handoff: \($0)" },
            sourceReadout,
            voiceSnapshotGuardrailSummary.map { "Guardrail: \($0)" }
        ]
        .compactMap { $0 }
        .joined(separator: " ")
    }

    private func demoScenario(for member: MemberProfile) -> DemoScenario {
        switch member.id {
        case "member_jordan":
            DemoScenario(
                title: "Jordan Brooks sleep study coverage",
                memberID: member.id,
                memberNumber: member.memberNumber,
                procedureCode: "95810",
                procedureQuery: "sleep study",
                callerLine: "My child was referred for an overnight sleep study. Is it covered?",
                assistantLine: "I will verify the HMO referral path and sleep study authorization requirements.",
                noteContext: "Parent wanted to confirm referral and authorization steps before scheduling the facility sleep study."
            )
        case "member_devon":
            DemoScenario(
                title: "Devon Chen genetic panel coverage",
                memberID: member.id,
                memberNumber: member.memberNumber,
                procedureCode: "81479",
                procedureQuery: "genetic panel",
                callerLine: "Can you check whether this broad genetic panel is covered?",
                assistantLine: "I will check the molecular pathology policy and exception guidance.",
                noteContext: "Caller asked whether broad genetic panel testing is covered or requires medical policy exception review."
            )
        default:
            DemoScenario(
                title: "Maria Alvarez knee MRI coverage",
                memberID: member.id,
                memberNumber: member.memberNumber,
                procedureCode: "73721",
                procedureQuery: "knee MRI",
                callerLine: "I need to know if my knee MRI is covered before I schedule it.",
                assistantLine: "I will pull up the member and check the MRI policy.",
                noteContext: "Caller wanted to confirm coverage before scheduling outpatient imaging."
            )
        }
    }

    @discardableResult
    public func executeTool(name: String, arguments: [String: JSONValue]) -> ToolOutput {
        guard let tool = NavigatorToolName(rawValue: name) else {
            let output = ToolOutput(ok: false, responseText: "That tool is not available: \(name).")
            log(name, detail: output.responseText, status: .failure)
            return output
        }

        let output: ToolOutput
        switch tool {
        case .lookupMember:
            output = lookupMember(memberNumber: arguments["member_number"]?.stringValue)
        case .selectRoutedCall:
            output = selectRoutedCall(
                memberQuery: arguments["member_query"]?.stringValue,
                direction: arguments["direction"]?.stringValue
            )
        case .searchProcedure:
            output = searchProcedure(query: arguments["query"]?.stringValue)
        case .openBenefitSection:
            output = openBenefitSection(sectionName: arguments["section"]?.stringValue)
        case .navigateApp:
            output = navigateApp(
                targetName: arguments["target"]?.stringValue,
                sectionName: arguments["section"]?.stringValue
            )
        case .lookupCoverage:
            output = lookupCoverage(
                memberID: arguments["member_id"]?.stringValue,
                procedureCode: arguments["procedure_code"]?.stringValue
            )
        case .getInclusionsExclusions:
            output = getInclusionsExclusions()
        case .getPlanNotes:
            output = getPlanNotes()
        case .draftCallNote:
            output = draftCallNote(additionalContext: arguments["additional_context"]?.stringValue)
        case .appendCallNote:
            output = appendCallNoteFromRealtimeTool()
        case .escalateToHuman:
            output = escalateToHuman(reason: arguments["reason"]?.stringValue)
        case .waitForUser:
            output = waitForUser()
        }

        log(name, detail: output.responseText, status: output.ok ? .success : .blocked)
        return output
    }

    private func selectRoutedCall(memberQuery: String?, direction: String?) -> ToolOutput {
        if let member = routedCallMember(matching: memberQuery) {
            return loadRoutedCallFromRealtimeTool(member)
        }

        let normalizedDirection = direction?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        switch normalizedDirection {
        case "current":
            guard let selectedMember else {
                return routedCallSelectionBlocked("No routed call is currently selected.")
            }
            return routedCallSelectionOutput(for: selectedMember, changedSelection: false)
        case "next":
            guard let member = routedMemberFromCurrent(offset: 1, preferOpen: true) else {
                return routedCallSelectionBlocked("No next routed call is available.")
            }
            return loadRoutedCallFromRealtimeTool(member)
        case "previous":
            guard let member = routedMemberFromCurrent(offset: -1, preferOpen: true) else {
                return routedCallSelectionBlocked("No previous routed call is available.")
            }
            return loadRoutedCallFromRealtimeTool(member)
        case "first_open":
            guard let member = members.first(where: { !closedRoutedCallIDs.contains($0.id) }) ?? members.first else {
                return routedCallSelectionBlocked("No routed calls are available.")
            }
            return loadRoutedCallFromRealtimeTool(member)
        default:
            if let memberQuery,
               !memberQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return routedCallSelectionBlocked("No routed call matched \(memberQuery). Available profiles: \(routedCallOptionList).")
            }
            return routedCallSelectionBlocked("Specify a member name, member id, member number, or queue direction. Available profiles: \(routedCallOptionList).")
        }
    }

    private func routedCallMember(matching query: String?) -> MemberProfile? {
        guard let query,
              !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return nil
        }

        let compactQuery = compactRoutedCallMatchText(query)
        let queryTokens = routedCallMatchTokens(query)
        return members.first { member in
            let compactName = compactRoutedCallMatchText(member.displayName)
            let compactID = compactRoutedCallMatchText(member.id)
            let compactNumber = compactRoutedCallMatchText(member.memberNumber)
            let memberTokens = routedCallMatchTokens(member.displayName)

            return compactName.contains(compactQuery) ||
                compactQuery.contains(compactName) ||
                compactID == compactQuery ||
                compactNumber == compactQuery ||
                !queryTokens.isDisjoint(with: memberTokens)
        }
    }

    private func routedCallMatchTokens(_ value: String) -> Set<String> {
        Set(
            value
                .lowercased()
                .split { !$0.isLetter && !$0.isNumber }
                .map(String.init)
                .filter { !$0.isEmpty }
        )
    }

    private func compactRoutedCallMatchText(_ value: String) -> String {
        value
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
    }

    private var routedCallOptionList: String {
        members.map(\.displayName).joined(separator: ", ")
    }

    private func routedMemberFromCurrent(offset: Int, preferOpen: Bool) -> MemberProfile? {
        let currentIndex = selectedMemberID.flatMap { id in
            members.firstIndex { $0.id == id }
        } ?? 0
        return routedMember(relativeTo: currentIndex, offset: offset, preferOpen: preferOpen)
    }

    private func loadRoutedCallFromRealtimeTool(_ member: MemberProfile) -> ToolOutput {
        if restoreClosedRoutedCallSnapshot(for: member.id) {
            return routedCallSelectionOutput(for: member, changedSelection: true, caseStatus: "closed")
        }

        selectedMemberID = member.id
        selectedProcedureCode = demoScenario(for: member).procedureCode
        clearCaseProgress()
        activeSection = .overview
        return routedCallSelectionOutput(for: member, changedSelection: true)
    }

    private func routedCallSelectionOutput(
        for member: MemberProfile,
        changedSelection: Bool,
        caseStatus: String = "open"
    ) -> ToolOutput {
        let scenario = demoScenario(for: member)
        let response = changedSelection
            ? "Switched to \(member.displayName)'s routed profile for CPT \(scenario.procedureCode)."
            : "\(member.displayName)'s routed profile is already selected for CPT \(scenario.procedureCode)."
        return ToolOutput(
            ok: true,
            responseText: response,
            data: [
                "member_id": .string(member.id),
                "member_name": .string(member.displayName),
                "member_number": .string(member.memberNumber),
                "procedure_code": .string(scenario.procedureCode),
                "case_status": .string(caseStatus),
                "queue_position": .number(Double((members.firstIndex { $0.id == member.id } ?? 0) + 1)),
                "queue_count": .number(Double(members.count))
            ]
        )
    }

    private func routedCallSelectionBlocked(_ message: String) -> ToolOutput {
        ToolOutput(ok: false, responseText: message)
    }

    private func lookupMember(memberNumber: String?) -> ToolOutput {
        guard let memberNumber, !memberNumber.isEmpty else {
            return ToolOutput(ok: false, responseText: "Member number is required before lookup.")
        }

        guard let member = SampleData.member(memberNumber: memberNumber) else {
            return ToolOutput(
                ok: false,
                responseText: "No synthetic member matched \(SpeechFormatter.readDigits(memberNumber)). Confirm the number and try again."
            )
        }

        if restoreClosedRoutedCallSnapshot(for: member.id) {
            return ToolOutput(
                ok: true,
                responseText: "Loaded \(member.displayName)'s closed routed call. The copied packet is available for review.",
                data: [
                    "member_id": .string(member.id),
                    "member_number": .string(member.memberNumber),
                    "plan_id": .string(member.planID),
                    "plan_name": .string(member.planName),
                    "case_status": .string("closed")
                ]
            )
        }

        selectedMemberID = member.id
        coverageResult = nil
        callNoteDraft = ""
        appendedCallNotes = []
        copiedMemberAnswer = nil
        copiedCallNote = nil
        copiedTalkTrack = nil
        copiedEscalationHandoff = nil
        copiedWrapUpPacket = nil
        queuedEscalationReason = nil
        activeSection = .eligibility
        return ToolOutput(
            ok: true,
            responseText: "Loaded \(member.displayName), active on \(member.planName).",
            data: [
                "member_id": .string(member.id),
                "member_number": .string(member.memberNumber),
                "plan_id": .string(member.planID),
                "plan_name": .string(member.planName)
            ]
        )
    }

    private func searchProcedure(query: String?) -> ToolOutput {
        let results = SampleData.procedureSearch(query ?? "")
        guard let first = results.first else {
            return ToolOutput(ok: false, responseText: "No procedure match found. Ask for a CPT code or clearer procedure name.")
        }

        let wasClosed = reopenSelectedRoutedCallIfNeeded()
        selectedProcedureCode = first.code
        coverageResult = nil
        callNoteDraft = ""
        appendedCallNotes = []
        copiedMemberAnswer = nil
        copiedCallNote = nil
        copiedTalkTrack = nil
        copiedEscalationHandoff = nil
        copiedWrapUpPacket = nil
        queuedEscalationReason = nil
        activeSection = .coverage
        return ToolOutput(
            ok: true,
            responseText: "\(wasClosed ? "Routed call reopened. " : "")Matched \(first.codeSystem) \(first.code): \(first.name).",
            data: [
                "selected_code": .string(first.code),
                "matches": .array(results.map { procedure in
                    .object([
                        "code": .string(procedure.code),
                        "name": .string(procedure.name),
                        "category": .string(procedure.category)
                    ])
                })
            ]
        )
    }

    private func openBenefitSection(sectionName: String?) -> ToolOutput {
        guard let sectionName,
              let section = BenefitSection(rawValue: sectionName)
        else {
            return ToolOutput(ok: false, responseText: "Unknown Benefits Navigator section.")
        }

        activeSection = section
        return ToolOutput(
            ok: true,
            responseText: "Opened \(section.title).",
            data: ["should_speak": .bool(false)]
        )
    }

    private func navigateApp(targetName: String?, sectionName: String?) -> ToolOutput {
        guard let targetName,
              let target = AppNavigationTarget(rawValue: targetName)
        else {
            return ToolOutput(ok: false, responseText: "Unknown app navigation target.")
        }

        let explicitSection = sectionName.flatMap(BenefitSection.init(rawValue:))
        let section = explicitSection ?? sectionForNavigationTarget(target)
        if let section {
            activeSection = section
        }
        appNavigationRequest = AppNavigationRequest(target: target, section: section)

        let destination = section.map { "\(target.title), \( $0.title )" } ?? target.title
        return ToolOutput(
            ok: true,
            responseText: "Navigated to \(destination).",
            data: [
                "target": .string(target.rawValue),
                "target_title": .string(target.title),
                "section": section.map { .string($0.rawValue) } ?? .null,
                "should_speak": .bool(false)
            ]
        )
    }

    private func sectionForNavigationTarget(_ target: AppNavigationTarget) -> BenefitSection? {
        switch target {
        case .caseSummary, .caseBriefing, .workflow, .commandCenter, .memberAnswer, .wrapUp, .evidence, .guidance, .escalation, .top:
            return nil
        case .procedureSearch:
            return .overview
        case .sectionContent:
            return activeSection
        case .transcript, .audit:
            return nil
        }
    }

    private func lookupCoverage(memberID: String?, procedureCode: String?) -> ToolOutput {
        guard let member = memberID.flatMap(SampleData.member(id:)) ?? selectedMember else {
            return ToolOutput(ok: false, responseText: "Select or look up a member before checking coverage.")
        }
        guard let procedureCode = procedureCode ?? selectedProcedureCode,
              let procedure = SampleData.procedure(code: procedureCode)
        else {
            return ToolOutput(ok: false, responseText: "Select or search for a procedure before checking coverage.")
        }
        closedRoutedCallIDs.remove(member.id)
        closedRoutedCallSnapshots[member.id] = nil
        guard let rule = SampleData.coverage(planID: member.planID, procedureCode: procedure.code) else {
            coverageResult = nil
            callNoteDraft = ""
            appendedCallNotes = []
            copiedMemberAnswer = nil
            copiedCallNote = nil
            copiedTalkTrack = nil
            copiedEscalationHandoff = nil
            copiedWrapUpPacket = nil
            queuedEscalationReason = nil
            activeSection = .coverage
            return ToolOutput(
                ok: false,
                responseText: "No synthetic coverage rule is available for \(procedure.code) on \(member.planName). Escalate or request plan documentation."
            )
        }

        selectedMemberID = member.id
        selectedProcedureCode = procedure.code
        coverageResult = rule
        callNoteDraft = ""
        appendedCallNotes = []
        copiedMemberAnswer = nil
        copiedCallNote = nil
        copiedTalkTrack = nil
        copiedEscalationHandoff = nil
        copiedWrapUpPacket = nil
        queuedEscalationReason = nil
        activeSection = rule.priorAuthorizationRequired ? .authorization : .coverage
        return ToolOutput(
            ok: true,
            responseText: "\(procedure.code) is \(rule.status.title.lowercased()) for \(member.planName). \(rule.memberFacingSummary) Source: \(rule.sourceDocument).",
            data: coverageData(rule: rule, member: member, procedure: procedure)
        )
    }

    private func getInclusionsExclusions() -> ToolOutput {
        guard let rule = coverageResult else {
            return ToolOutput(ok: false, responseText: "Check coverage before requesting inclusions and exclusions.")
        }
        activeSection = .exclusions
        return ToolOutput(
            ok: true,
            responseText: "Returned \(rule.inclusions.count) inclusions and \(rule.exclusions.count) exclusions from \(rule.sourceDocument).",
            data: [
                "inclusions": .array(rule.inclusions.map { .string($0) }),
                "exclusions": .array(rule.exclusions.map { .string($0) }),
                "source_document": .string(rule.sourceDocument)
            ]
        )
    }

    private func getPlanNotes() -> ToolOutput {
        guard let rule = coverageResult else {
            return ToolOutput(ok: false, responseText: "Check coverage before requesting plan notes.")
        }
        activeSection = .notes
        return ToolOutput(
            ok: true,
            responseText: "Plan notes loaded. \(rule.notes.joined(separator: " "))",
            data: [
                "notes": .array(rule.notes.map { .string($0) }),
                "source_document": .string(rule.sourceDocument),
                "last_reviewed": .string(rule.lastReviewed)
            ]
        )
    }

    private func draftCallNote(additionalContext: String?) -> ToolOutput {
        guard let member = selectedMember,
              let procedure = selectedProcedure,
              let rule = coverageResult
        else {
            return ToolOutput(ok: false, responseText: "Coverage result is required before drafting a call note.")
        }

        var lines = [
            "Member \(member.memberNumber) asked about \(procedure.codeSystem) \(procedure.code) - \(procedure.name).",
            "Coverage result: \(rule.status.title). \(rule.memberFacingSummary)",
            "Prior authorization required: \(rule.priorAuthorizationRequired ? "Yes" : "No").",
            "Source reviewed: \(rule.sourceDocument), last reviewed \(rule.lastReviewed)."
        ]

        if let recommendation = escalationRecommendation {
            lines.append("Review path: \(recommendation.route) recommended. \(recommendation.detail)")
        }

        if let additionalContext, !additionalContext.isEmpty {
            lines.append("Advocate context: \(additionalContext)")
        }

        callNoteDraft = lines.joined(separator: "\n")
        copiedCallNote = nil
        activeSection = .notes
        return ToolOutput(
            ok: true,
            responseText: "I drafted the call note. Review it before appending it to the case.",
            data: ["draft": .string(callNoteDraft)]
        )
    }

    private func appendCallNote(confirmed: Bool, noteText: String?) -> ToolOutput {
        guard confirmed else {
            return ToolOutput(
                ok: false,
                responseText: "Appending a call note requires explicit advocate confirmation."
            )
        }

        let note = noteText?.isEmpty == false ? noteText! : callNoteDraft
        guard !note.isEmpty else {
            return ToolOutput(ok: false, responseText: "There is no call note draft to append.")
        }

        if canQueueEscalation, let recommendation = escalationRecommendation {
            return ToolOutput(
                ok: false,
                responseText: "Queue \(recommendation.route) before appending the call note."
            )
        }

        if appendedCallNotes.contains(note) {
            return ToolOutput(
                ok: true,
                responseText: "Call note is already appended to the synthetic case.",
                data: [
                    "appended_note": .string(note),
                    "already_appended": .bool(true)
                ],
                requireRepeatVerbatim: true
            )
        }

        appendedCallNotes.append(note)
        copiedCallNote = copiedCallNote == note ? copiedCallNote : nil
        copiedWrapUpPacket = copiedWrapUpPacket == wrapUpPacketForCopy ? copiedWrapUpPacket : nil
        return ToolOutput(
            ok: true,
            responseText: "Call note appended to the synthetic case.",
            data: [
                "appended_note": .string(note),
                "already_appended": .bool(false)
            ],
            requireRepeatVerbatim: true
        )
    }

    private func appendCallNoteFromRealtimeTool() -> ToolOutput {
        guard !callNoteDraft.isEmpty else {
            return ToolOutput(ok: false, responseText: "There is no call note draft to append.")
        }

        if canQueueEscalation, let recommendation = escalationRecommendation {
            return ToolOutput(
                ok: false,
                responseText: "Queue \(recommendation.route) before appending the call note."
            )
        }

        return ToolOutput(
            ok: false,
            responseText: "The call note is ready. Use the visible Append Note button to confirm writeback."
        )
    }

    private func escalateToHuman(reason: String?) -> ToolOutput {
        activeSection = .overview
        let reason = reason?.isEmpty == false ? reason! : "Benefits review requires a human specialist."
        if let queuedEscalationReason {
            return ToolOutput(
                ok: true,
                responseText: "Escalation already queued: \(queuedEscalationReason)",
                data: [
                    "reason": .string(queuedEscalationReason),
                    "already_queued": .bool(true)
                ]
            )
        }

        queuedEscalationReason = reason
        appendTranscript(.assistant, "Thanks for your patience. I am connecting you with a benefits specialist now.")
        return ToolOutput(
            ok: true,
            responseText: "Escalation queued: \(reason)",
            data: [
                "reason": .string(reason),
                "already_queued": .bool(false)
            ]
        )
    }

    private func waitForUser() -> ToolOutput {
        ToolOutput(ok: true, responseText: "No response needed. Continue listening.", data: ["should_speak": .bool(false)])
    }

    private func coverageData(rule: CoverageRule, member: MemberProfile, procedure: Procedure) -> [String: JSONValue] {
        [
            "member_id": .string(member.id),
            "procedure_code": .string(procedure.code),
            "status": .string(rule.status.rawValue),
            "prior_authorization_required": .bool(rule.priorAuthorizationRequired),
            "summary": .string(rule.summary),
            "member_facing_summary": .string(rule.memberFacingSummary),
            "source_document": .string(rule.sourceDocument),
            "last_reviewed": .string(rule.lastReviewed)
        ]
    }

    private func memberAnswerActionSentence(for result: CoverageRule) -> String {
        switch result.status {
        case .covered:
            return result.priorAuthorizationRequired
                ? "Confirm prior authorization before the service date."
                : "No prior authorization is required for this selected service in the synthetic plan data."
        case .conditional:
            return result.priorAuthorizationRequired
                ? "Confirm prior authorization before the service date."
                : "Confirm the documented conditions are met before the service date."
        case .excluded:
            return "Do not treat this as ready to schedule; review medical policy exception or clinical review status before giving a final denial script."
        case .needsReview:
            return "Route this to a benefits specialist before giving the caller a final coverage answer."
        }
    }

    private var memberJourneyStep: CaseJourneyStep {
        CaseJourneyStep(
            id: "member",
            title: "Member",
            detail: journeyDetail(
                defaultValue: selectedMember?.displayName ?? "Select call",
                activeValue: "Loading member"
            ),
            systemImage: "person.crop.circle",
            isComplete: selectedMember != nil,
            isActive: isRunningDemo ? isActiveJourneyStage(.listening, .memberLookup) : selectedMember == nil
        )
    }

    private var serviceJourneyStep: CaseJourneyStep {
        CaseJourneyStep(
            id: "service",
            title: "Service",
            detail: journeyDetail(
                defaultValue: selectedProcedure.map { "\($0.codeSystem) \($0.code)" } ?? "Match CPT",
                activeValue: "Matching CPT"
            ),
            systemImage: "cross.case",
            isComplete: selectedProcedure != nil,
            isActive: isRunningDemo
                ? isActiveJourneyStage(.procedureMatch)
                : selectedMember != nil && selectedProcedure == nil
        )
    }

    private var coverageJourneyStep: CaseJourneyStep {
        CaseJourneyStep(
            id: "coverage",
            title: "Coverage",
            detail: journeyDetail(
                defaultValue: coverageResult?.status.title ?? "Run check",
                activeValue: "Checking rule"
            ),
            systemImage: "checklist.checked",
            isComplete: coverageResult != nil,
            isActive: isRunningDemo
                ? isActiveJourneyStage(.coverageCheck)
                : selectedMember != nil && selectedProcedure != nil && coverageResult == nil
        )
    }

    private var reviewJourneyStep: CaseJourneyStep {
        if isRunningDemo {
            return CaseJourneyStep(
                id: "review",
                title: "Review",
                detail: "After coverage",
                systemImage: "arrow.triangle.branch",
                isComplete: false,
                isActive: false
            )
        }

        guard coverageResult != nil else {
            return CaseJourneyStep(
                id: "review",
                title: "Review",
                detail: "After coverage",
                systemImage: "arrow.triangle.branch",
                isComplete: false,
                isActive: false
            )
        }

        guard let recommendation = escalationRecommendation else {
            return CaseJourneyStep(
                id: "review",
                title: "Review",
                detail: "No handoff",
                systemImage: "checkmark.seal.fill",
                isComplete: true,
                isActive: false
            )
        }

        return CaseJourneyStep(
            id: "review",
            title: "Review",
            detail: queuedEscalationReason == nil ? recommendation.route : "Queued",
            systemImage: queuedEscalationReason == nil ? recommendation.systemImage : "checkmark.seal.fill",
            isComplete: queuedEscalationReason != nil,
            isActive: queuedEscalationReason == nil
        )
    }

    private var noteJourneyStep: CaseJourneyStep {
        let isComplete = !appendedCallNotes.isEmpty
        let shouldWaitForReview = canQueueEscalation
        let detail: String
        let isActive: Bool

        if isRunningDemo {
            detail = journeyDetail(
                defaultValue: callNoteDraft.isEmpty ? "Draft note" : isComplete ? "Appended" : "Review draft",
                activeValue: demoStage == .planNotes ? "Loading notes" : "Drafting note"
            )
            isActive = isActiveJourneyStage(.planNotes, .noteDraft)
        } else if isComplete {
            detail = "Appended"
            isActive = false
        } else if shouldWaitForReview, let recommendation = escalationRecommendation {
            detail = "Queue \(recommendation.route)"
            isActive = false
        } else if !callNoteDraft.isEmpty {
            detail = "Append note"
            isActive = true
        } else if coverageResult != nil {
            detail = "Draft note"
            isActive = false
        } else {
            detail = "After coverage"
            isActive = false
        }

        return CaseJourneyStep(
            id: "note",
            title: "Note",
            detail: detail,
            systemImage: isComplete ? "tray.and.arrow.down.fill" : "note.text",
            isComplete: isComplete,
            isActive: isActive
        )
    }

    private var packetJourneyStep: CaseJourneyStep {
        let packet = wrapUpPacketForCopy
        let isCopied = packet != nil && copiedWrapUpPacket == packet
        let detail: String
        let isActive: Bool

        if isCopied {
            detail = "Copied"
            isActive = false
        } else if packet != nil {
            detail = "Copy packet"
            isActive = true
        } else if !appendedCallNotes.isEmpty {
            detail = "Preparing"
            isActive = false
        } else {
            detail = "After note"
            isActive = false
        }

        return CaseJourneyStep(
            id: "packet",
            title: "Packet",
            detail: detail,
            systemImage: isCopied ? "checkmark.circle.fill" : "doc.on.doc",
            isComplete: isCopied,
            isActive: isActive
        )
    }

    private var queueJourneyStep: CaseJourneyStep {
        let isClosed = selectedMember.map(isRoutedCallClosed) ?? false
        let canAdvance = primaryCaseActionKind == .nextRoutedCall && canAdvanceRoutedCall

        return CaseJourneyStep(
            id: "queue",
            title: "Next Call",
            detail: canAdvance ? nextRoutedCallSummary : isClosed ? "Closed" : "After packet",
            systemImage: canAdvance ? "arrow.right.square" : isClosed ? "checkmark.circle.fill" : "arrow.right.square",
            isComplete: isClosed && !canAdvance,
            isActive: canAdvance
        )
    }

    private func isActiveJourneyStage(_ stages: DemoWorkflowStage...) -> Bool {
        isRunningDemo && stages.contains(demoStage)
    }

    private func journeyDetail(defaultValue: String, activeValue: String) -> String {
        isRunningDemo ? activeValue : defaultValue
    }

    private var memberReceiptItem: CaseActionReceiptItem {
        guard let member = selectedMember else {
            return CaseActionReceiptItem(
                id: "member",
                title: "Member Pending",
                detail: "Select a routed call",
                systemImage: "person.crop.circle",
                status: .pending
            )
        }

        return CaseActionReceiptItem(
            id: "member",
            title: "Member Verified",
            detail: "\(member.displayName) · \(member.status)",
            systemImage: "person.crop.circle.badge.checkmark",
            status: .ready
        )
    }

    private var callerBriefingItem: CaseBriefingItem {
        CaseBriefingItem(
            id: "caller",
            title: "Caller Intent",
            detail: selectedMember?.callReason ?? "Select a routed call to load caller context.",
            systemImage: "phone.bubble.left",
            tone: .neutral
        )
    }

    private var coverageBriefingItem: CaseBriefingItem {
        guard let result = coverageResult else {
            return CaseBriefingItem(
                id: "coverage",
                title: "Coverage Pending",
                detail: "Run lookup for \(selectedServiceCodeSummary) before giving the caller an answer.",
                systemImage: "checklist.checked",
                tone: .source
            )
        }

        return CaseBriefingItem(
            id: "coverage",
            title: "\(result.status.title) Coverage",
            detail: "\(authorizationCompactSummary) · \(sourceCompactSummary)",
            systemImage: result.status.systemImage,
            tone: briefingTone(for: result.status)
        )
    }

    private var nextMoveBriefingItem: CaseBriefingItem {
        if isRunningDemo {
            return CaseBriefingItem(
                id: "next_move",
                title: "Demo Running",
                detail: demoStage.detail,
                systemImage: demoStage.systemImage,
                tone: .source
            )
        }

        if canQueueEscalation, let recommendation = escalationRecommendation {
            return CaseBriefingItem(
                id: "next_move",
                title: "Queue Review",
                detail: "\(recommendation.route): \(recommendation.detail)",
                systemImage: recommendation.systemImage,
                tone: .critical
            )
        }

        if let packet = wrapUpPacketForCopy {
            if copiedWrapUpPacket == packet {
                return CaseBriefingItem(
                    id: "next_move",
                    title: "Advance Queue",
                    detail: "Packet copied. Next: \(nextRoutedCallSummary).",
                    systemImage: "arrow.right.square",
                    tone: .positive
                )
            }

            return CaseBriefingItem(
                id: "next_move",
                title: "Copy Wrap-Up",
                detail: "Final packet is ready; copy it before advancing.",
                systemImage: "doc.on.doc",
                tone: .attention
            )
        }

        if canAppendCallNote {
            return CaseBriefingItem(
                id: "next_move",
                title: "Append Note",
                detail: "Draft is ready; write it back to the synthetic case record.",
                systemImage: "tray.and.arrow.down",
                tone: .attention
            )
        }

        if coverageResult != nil {
            return CaseBriefingItem(
                id: "next_move",
                title: "Draft Case Note",
                detail: "Use the sourced answer, guardrail, and policy citation to finish the record.",
                systemImage: "square.and.pencil",
                tone: .source
            )
        }

        return CaseBriefingItem(
            id: "next_move",
            title: "Run Benefits Check",
            detail: selectedServiceSummary,
            systemImage: benefitsCheckActionIcon,
            tone: .source
        )
    }

    private var serviceReceiptItem: CaseActionReceiptItem {
        guard let procedure = selectedProcedure else {
            return CaseActionReceiptItem(
                id: "service",
                title: "Service Pending",
                detail: "Match a CPT or procedure",
                systemImage: "cross.case",
                status: .pending
            )
        }

        return CaseActionReceiptItem(
            id: "service",
            title: selectedProcedureMatchesRoutedCall ? "Routed Service" : "Exploratory Service",
            detail: "\(procedure.codeSystem) \(procedure.code) · \(procedure.category)",
            systemImage: selectedProcedureMatchesRoutedCall ? "cross.case.fill" : "arrow.triangle.branch",
            status: selectedProcedureMatchesRoutedCall ? .ready : .attention
        )
    }

    private var coverageReceiptItem: CaseActionReceiptItem {
        guard let result = coverageResult else {
            return CaseActionReceiptItem(
                id: "coverage",
                title: "Coverage Pending",
                detail: "Run lookup to source answer",
                systemImage: "checklist.checked",
                status: .pending
            )
        }

        let needsCaution = result.status == .excluded || result.status == .needsReview
        return CaseActionReceiptItem(
            id: "coverage",
            title: "\(result.status.title) Sourced",
            detail: authorizationCompactSummary,
            systemImage: result.status.systemImage,
            status: needsCaution ? .attention : .ready
        )
    }

    private var sourceReceiptItem: CaseActionReceiptItem {
        CaseActionReceiptItem(
            id: "source",
            title: "Source Anchored",
            detail: sourceCompactSummary,
            systemImage: "doc.text.magnifyingglass",
            status: coverageResult == nil ? .pending : .ready
        )
    }

    private var reviewReceiptItem: CaseActionReceiptItem {
        guard coverageResult != nil else {
            return CaseActionReceiptItem(
                id: "review",
                title: "Review Pending",
                detail: "Determined after coverage",
                systemImage: "arrow.triangle.branch",
                status: .pending
            )
        }

        if let recommendation = escalationRecommendation {
            if queuedEscalationReason != nil {
                return CaseActionReceiptItem(
                    id: "review",
                    title: "Review Queued",
                    detail: recommendation.route,
                    systemImage: "checkmark.seal.fill",
                    status: .ready
                )
            }

            return CaseActionReceiptItem(
                id: "review",
                title: "Review Needed",
                detail: recommendation.route,
                systemImage: recommendation.systemImage,
                status: .attention
            )
        }

        return CaseActionReceiptItem(
            id: "review",
            title: "Review Clear",
            detail: "No specialist handoff",
            systemImage: "checkmark.seal.fill",
            status: .ready
        )
    }

    private func coverageDispositionItem(for result: CoverageRule) -> CallDispositionItem {
        let needsCaution = result.status == .excluded || result.status == .needsReview
        return CallDispositionItem(
            id: "coverage",
            title: "Coverage",
            value: result.status.title,
            detail: result.memberFacingSummary,
            systemImage: result.status.systemImage,
            status: needsCaution ? .attention : .ready
        )
    }

    private func authorizationDispositionItem(for result: CoverageRule) -> CallDispositionItem {
        CallDispositionItem(
            id: "authorization",
            title: "Authorization",
            value: authorizationCompactSummary,
            detail: result.priorAuthorizationRequired
                ? "Provider authorization must be completed before service."
                : "No authorization gate is listed for this selected service.",
            systemImage: "signature",
            status: result.priorAuthorizationRequired ? .attention : .ready
        )
    }

    private func reviewDispositionItem(for result: CoverageRule) -> CallDispositionItem {
        if let recommendation = escalationRecommendation {
            if queuedEscalationReason != nil {
                return CallDispositionItem(
                    id: "review",
                    title: "Review Path",
                    value: "Queued",
                    detail: recommendation.route,
                    systemImage: "checkmark.seal.fill",
                    status: .ready
                )
            }

            return CallDispositionItem(
                id: "review",
                title: "Review Path",
                value: "Queue review",
                detail: recommendation.route,
                systemImage: recommendation.systemImage,
                status: .attention
            )
        }

        return CallDispositionItem(
            id: "review",
            title: "Review Path",
            value: result.status == .covered ? "Routine" : "No handoff",
            detail: "No specialist handoff recommended.",
            systemImage: "checkmark.seal.fill",
            status: .ready
        )
    }

    private var recordDispositionItem: CallDispositionItem {
        if let packet = wrapUpPacketForCopy {
            if copiedWrapUpPacket == packet {
                return CallDispositionItem(
                    id: "record",
                    title: "Record",
                    value: "Packet copied",
                    detail: "Ready for \(nextRoutedCallSummary).",
                    systemImage: "checkmark.circle.fill",
                    status: .ready
                )
            }

            return CallDispositionItem(
                id: "record",
                title: "Record",
                value: "Packet ready",
                detail: "Copy the final wrap-up packet before advancing.",
                systemImage: "doc.on.doc",
                status: .attention
            )
        }

        if !appendedCallNotes.isEmpty {
            return CallDispositionItem(
                id: "record",
                title: "Record",
                value: "Note appended",
                detail: "Queue any required review before final packet copy.",
                systemImage: "checkmark.square.fill",
                status: queuedEscalationReason == nil && escalationRecommendation != nil ? .attention : .ready
            )
        }

        if canQueueEscalation {
            return CallDispositionItem(
                id: "record",
                title: "Record",
                value: "Review first",
                detail: "Queue the handoff before final writeback.",
                systemImage: "person.crop.circle.badge.exclamationmark",
                status: .pending
            )
        }

        if queuedEscalationReason != nil && callNoteDraft.isEmpty {
            return CallDispositionItem(
                id: "record",
                title: "Record",
                value: "Note pending",
                detail: "Draft the note with the queued review path.",
                systemImage: "square.and.pencil",
                status: .pending
            )
        }

        if !callNoteDraft.isEmpty {
            return CallDispositionItem(
                id: "record",
                title: "Record",
                value: "Draft ready",
                detail: "Append the confirmed call note.",
                systemImage: "tray.and.arrow.down",
                status: .attention
            )
        }

        return CallDispositionItem(
            id: "record",
            title: "Record",
            value: "Note pending",
            detail: "Draft the call note from the sourced answer.",
            systemImage: "square.and.pencil",
            status: .pending
        )
    }

    private var coverageControlSignal: CallControlSignal {
        guard let result = coverageResult else {
            return CallControlSignal(
                id: "coverage",
                title: "Coverage",
                value: "Pending",
                detail: "Run lookup for \(selectedServiceCodeSummary)",
                systemImage: "checklist.checked",
                status: .pending
            )
        }

        let needsCaution = result.status == .excluded || result.status == .needsReview
        return CallControlSignal(
            id: "coverage",
            title: "Coverage",
            value: result.status.title,
            detail: compactSourceCitation(result),
            systemImage: result.status.systemImage,
            status: needsCaution ? .attention : .ready
        )
    }

    private var riskControlSignal: CallControlSignal {
        guard let result = coverageResult else {
            return CallControlSignal(
                id: "risk",
                title: "Risk",
                value: "Unscored",
                detail: "Auth and review path update after lookup",
                systemImage: "shield.lefthalf.filled",
                status: .pending
            )
        }

        if let recommendation = escalationRecommendation {
            if queuedEscalationReason != nil {
                return CallControlSignal(
                    id: "risk",
                    title: "Risk",
                    value: "Review queued",
                    detail: recommendation.route,
                    systemImage: "checkmark.seal.fill",
                    status: .ready
                )
            }

            return CallControlSignal(
                id: "risk",
                title: "Risk",
                value: "Review",
                detail: recommendation.route,
                systemImage: recommendation.systemImage,
                status: .attention
            )
        }

        if result.priorAuthorizationRequired {
            return CallControlSignal(
                id: "risk",
                title: "Risk",
                value: "Prior auth",
                detail: "Required before service",
                systemImage: "signature",
                status: .attention
            )
        }

        return CallControlSignal(
            id: "risk",
            title: "Risk",
            value: "Clear",
            detail: "No auth or handoff gate listed",
            systemImage: "checkmark.seal.fill",
            status: .ready
        )
    }

    private var closeoutControlSignal: CallControlSignal {
        if isRunningDemo {
            return CallControlSignal(
                id: "closeout",
                title: "Closeout",
                value: demoStage.title,
                detail: demoStage.detail,
                systemImage: demoStage.systemImage,
                status: .attention
            )
        }

        if selectedMember == nil {
            return CallControlSignal(
                id: "closeout",
                title: "Closeout",
                value: "Select call",
                detail: "Choose a routed member",
                systemImage: "person.crop.circle",
                status: .pending
            )
        }

        if selectedProcedure == nil {
            return CallControlSignal(
                id: "closeout",
                title: "Closeout",
                value: "Match service",
                detail: "Select the routed CPT",
                systemImage: "cross.case",
                status: .pending
            )
        }

        if canQueueEscalation, let recommendation = escalationRecommendation {
            return CallControlSignal(
                id: "closeout",
                title: "Closeout",
                value: "Queue review",
                detail: recommendation.route,
                systemImage: recommendation.systemImage,
                status: .attention
            )
        }

        guard coverageResult != nil else {
            return CallControlSignal(
                id: "closeout",
                title: "Closeout",
                value: "Run check",
                detail: "Source answer before guidance",
                systemImage: benefitsCheckActionIcon,
                status: .pending
            )
        }

        if callNoteDraft.isEmpty {
            return CallControlSignal(
                id: "closeout",
                title: "Closeout",
                value: "Draft note",
                detail: "Turn the sourced answer into a record",
                systemImage: "square.and.pencil",
                status: .pending
            )
        }

        if appendedCallNotes.isEmpty {
            return CallControlSignal(
                id: "closeout",
                title: "Closeout",
                value: "Append note",
                detail: "Write back the confirmed note",
                systemImage: "tray.and.arrow.down",
                status: .attention
            )
        }

        if let packet = wrapUpPacketForCopy {
            if copiedWrapUpPacket == packet {
                return CallControlSignal(
                    id: "closeout",
                    title: "Closeout",
                    value: "Advance queue",
                    detail: nextRoutedCallSummary,
                    systemImage: "arrow.right.square",
                    status: .ready
                )
            }

            return CallControlSignal(
                id: "closeout",
                title: "Closeout",
                value: "Copy packet",
                detail: "Required before advancing",
                systemImage: "doc.on.doc",
                status: .attention
            )
        }

        return CallControlSignal(
            id: "closeout",
            title: "Closeout",
            value: primaryCaseActionTitle,
            detail: primaryCaseActionHelp,
            systemImage: primaryCaseActionIcon,
            status: .pending
        )
    }

    private var coverageReadinessItem: WrapUpReadinessItem {
        guard let result = coverageResult else {
            return WrapUpReadinessItem(
                id: "coverage",
                title: "Coverage",
                detail: "Run the selected benefits check.",
                systemImage: "checklist.checked",
                status: .pending
            )
        }

        let isHighRisk = result.status == .excluded || result.status == .needsReview
        return WrapUpReadinessItem(
            id: "coverage",
            title: "Coverage",
            detail: isHighRisk
                ? "\(result.status.title) result needs cautious language."
                : "\(result.status.title) answer is sourced.",
            systemImage: result.status.systemImage,
            status: .ready
        )
    }

    private var memberAnswerReadinessItem: WrapUpReadinessItem {
        if let answer = memberAnswerText {
            return WrapUpReadinessItem(
                id: "answer",
                title: "Member Answer",
                detail: copiedMemberAnswer == answer ? "Answer copied to pasteboard." : "Readout is ready to copy.",
                systemImage: copiedMemberAnswer == answer ? "checkmark.circle.fill" : "quote.bubble",
                status: .ready
            )
        }

        return WrapUpReadinessItem(
            id: "answer",
            title: "Member Answer",
            detail: "Appears after coverage is sourced.",
            systemImage: "quote.bubble",
            status: .pending
        )
    }

    private var coverageVoiceIntent: VoiceIntentSummary {
        if isRunningDemo {
            return VoiceIntentSummary(
                id: "coverage",
                title: "Coverage lookup",
                detail: demoStage.title,
                systemImage: "waveform.path.ecg",
                status: .active
            )
        }

        if let result = coverageResult {
            return VoiceIntentSummary(
                id: "coverage",
                title: "Coverage sourced",
                detail: "\(result.status.title) for \(selectedServiceCodeSummary)",
                systemImage: result.status.systemImage,
                status: .done
            )
        }

        return VoiceIntentSummary(
            id: "coverage",
            title: "Coverage lookup",
            detail: "Ready for \(selectedServiceCodeSummary)",
            systemImage: "checklist.checked",
            status: .ready
        )
    }

    private var reviewVoiceIntent: VoiceIntentSummary {
        guard coverageResult != nil else {
            return VoiceIntentSummary(
                id: "review",
                title: "Review path",
                detail: "Waiting for coverage",
                systemImage: "arrow.triangle.branch",
                status: .waiting
            )
        }

        if let recommendation = escalationRecommendation {
            if queuedEscalationReason != nil {
                return VoiceIntentSummary(
                    id: "review",
                    title: "Handoff queued",
                    detail: recommendation.route,
                    systemImage: "checkmark.seal.fill",
                    status: .done
                )
            }

            return VoiceIntentSummary(
                id: "review",
                title: "Specialist handoff",
                detail: recommendation.route,
                systemImage: recommendation.systemImage,
                status: .actionNeeded
            )
        }

        return VoiceIntentSummary(
            id: "review",
            title: "Review path clear",
            detail: "No handoff recommended",
            systemImage: "checkmark.seal.fill",
            status: .done
        )
    }

    private var noteVoiceIntent: VoiceIntentSummary {
        if !appendedCallNotes.isEmpty {
            if let packet = wrapUpPacketForCopy,
               copiedWrapUpPacket == packet {
                return VoiceIntentSummary(
                    id: "note",
                    title: "Case closed",
                    detail: "Packet copied",
                    systemImage: "checkmark.seal.fill",
                    status: .done
                )
            }

            return VoiceIntentSummary(
                id: "note",
                title: "Case note saved",
                detail: "Ready for wrap-up",
                systemImage: "checkmark.square.fill",
                status: .done
            )
        }

        if canAppendCallNote {
            return VoiceIntentSummary(
                id: "note",
                title: "Case note",
                detail: "Draft ready to append",
                systemImage: "tray.and.arrow.down",
                status: .actionNeeded
            )
        }

        if !callNoteDraft.isEmpty, let recommendation = escalationRecommendation, queuedEscalationReason == nil {
            return VoiceIntentSummary(
                id: "note",
                title: "Case note held",
                detail: "Queue \(recommendation.route) first",
                systemImage: "lock.fill",
                status: .blocked
            )
        }

        if coverageResult != nil {
            return VoiceIntentSummary(
                id: "note",
                title: "Case note",
                detail: "Waiting for note draft",
                systemImage: "square.and.pencil",
                status: .waiting
            )
        }

        return VoiceIntentSummary(
            id: "note",
            title: "Case note",
            detail: "Waiting for coverage",
            systemImage: "square.and.pencil",
            status: .waiting
        )
    }

    private var handoffReadinessItem: WrapUpReadinessItem {
        guard coverageResult != nil else {
            return WrapUpReadinessItem(
                id: "handoff",
                title: "Review Path",
                detail: "Determined after coverage check.",
                systemImage: "arrow.triangle.branch",
                status: .pending
            )
        }

        if let recommendation = escalationRecommendation {
            if queuedEscalationReason != nil {
                let handoffCopied = escalationHandoffForCopy.map { copiedEscalationHandoff == $0 } ?? false
                return WrapUpReadinessItem(
                    id: "handoff",
                    title: "Review Path",
                    detail: handoffCopied ? "\(recommendation.route) queued; handoff copied." : "\(recommendation.route) is queued.",
                    systemImage: "checkmark.seal.fill",
                    status: .ready
                )
            }

            let handoffCopied = escalationHandoffForCopy.map { copiedEscalationHandoff == $0 } ?? false
            return WrapUpReadinessItem(
                id: "handoff",
                title: "Review Path",
                detail: handoffCopied ? "Handoff copied; queue \(recommendation.route) before final wrap-up." : "Queue \(recommendation.route) before final wrap-up.",
                systemImage: handoffCopied ? "doc.on.doc" : recommendation.systemImage,
                status: .actionNeeded
            )
        }

        return WrapUpReadinessItem(
            id: "handoff",
            title: "Review Path",
            detail: "No specialist handoff recommended.",
            systemImage: "checkmark.seal.fill",
            status: .ready
        )
    }

    private var callNoteReadinessItem: WrapUpReadinessItem {
        if !appendedCallNotes.isEmpty {
            return WrapUpReadinessItem(
                id: "call_note",
                title: "Case Note",
                detail: "Confirmed note is saved.",
                systemImage: "tray.and.arrow.down.fill",
                status: .ready
            )
        }

        if !callNoteDraft.isEmpty {
            if let recommendation = escalationRecommendation, queuedEscalationReason == nil {
                return WrapUpReadinessItem(
                    id: "call_note",
                    title: "Case Note",
                    detail: "Queue \(recommendation.route) before appending the draft.",
                    systemImage: recommendation.systemImage,
                    status: .actionNeeded
                )
            }

            return WrapUpReadinessItem(
                id: "call_note",
                title: "Case Note",
                detail: "Append the reviewed draft.",
                systemImage: "square.and.pencil",
                status: .actionNeeded
            )
        }

        return WrapUpReadinessItem(
            id: "call_note",
            title: "Case Note",
            detail: "Draft appears after plan notes.",
            systemImage: "note.text",
            status: .pending
        )
    }

    private var wrapUpReviewPathSummary: String {
        guard let recommendation = escalationRecommendation else {
            return "No specialist handoff recommended."
        }

        if queuedEscalationReason != nil {
            return "\(recommendation.route) queued. \(recommendation.reason)"
        }

        return "\(recommendation.route) required before final wrap-up."
    }

    private func readableList(_ values: [String]) -> String {
        switch values.count {
        case 0:
            return ""
        case 1:
            return values[0]
        case 2:
            return "\(values[0]) and \(values[1])"
        default:
            return "\(values.dropLast().joined(separator: ", ")), and \(values.last ?? "")"
        }
    }

    private func compactSourceCitation(_ result: CoverageRule) -> String {
        let parts = result.sourceDocument
            .components(separatedBy: ", ")
            .filter { !$0.isEmpty }
        let citation = parts.count > 1 ? parts.suffix(2).joined(separator: ", ") : result.sourceDocument
        return "\(citation) · reviewed \(result.lastReviewed)"
    }

    private func coverageLanguageIcon(for status: CoverageStatus) -> String {
        switch status {
        case .covered: "checkmark.bubble.fill"
        case .conditional: "exclamationmark.bubble.fill"
        case .excluded: "xmark.bubble.fill"
        case .needsReview: "questionmark.bubble.fill"
        }
    }

    private func coverageGuidanceTone(for status: CoverageStatus) -> AdvocateGuidanceTone {
        switch status {
        case .covered: .positive
        case .conditional: .attention
        case .excluded: .critical
        case .needsReview: .attention
        }
    }

    private func briefingTone(for status: CoverageStatus) -> CaseBriefingTone {
        switch status {
        case .covered: .positive
        case .conditional: .attention
        case .excluded, .needsReview: .critical
        }
    }

    private func selectRelativeRoutedCall(offset: Int) -> Bool {
        guard canAdvanceRoutedCall, !members.isEmpty else { return false }

        let currentIndex = selectedMemberID.flatMap { id in
            members.firstIndex { $0.id == id }
        } ?? 0
        guard let member = routedMember(relativeTo: currentIndex, offset: offset, preferOpen: true) else { return false }
        selectMember(member.id)
        return true
    }

    private func routedMember(relativeTo currentIndex: Int, offset: Int, preferOpen: Bool) -> MemberProfile? {
        guard !members.isEmpty else { return nil }

        let direction = offset >= 0 ? 1 : -1

        if preferOpen {
            for distance in 1...members.count {
                let index = wrappedRoutedCallIndex(currentIndex + (direction * distance))
                let member = members[index]
                if !closedRoutedCallIDs.contains(member.id) {
                    return member
                }
            }
        }

        return members[wrappedRoutedCallIndex(currentIndex + direction)]
    }

    private func wrappedRoutedCallIndex(_ index: Int) -> Int {
        let count = members.count
        return (index % count + count) % count
    }

    private func clearCaseProgress() {
        activeSection = .overview
        coverageResult = nil
        callNoteDraft = ""
        appendedCallNotes = []
        searchText = ""
        pendingAssistantText = ""
        copiedMemberAnswer = nil
        copiedCallNote = nil
        copiedTalkTrack = nil
        copiedEscalationHandoff = nil
        copiedWrapUpPacket = nil
        queuedEscalationReason = nil
        lastVoicePromptRehearsal = nil
        demoStage = .idle
    }

    private func restoreClosedRoutedCallSnapshot(for id: MemberProfile.ID) -> Bool {
        guard closedRoutedCallIDs.contains(id) else { return false }
        guard let snapshot = closedRoutedCallSnapshots[id] else {
            closedRoutedCallIDs.remove(id)
            return false
        }

        selectedMemberID = id
        selectedProcedureCode = snapshot.selectedProcedureCode
        activeSection = .overview
        coverageResult = snapshot.coverageResult
        callNoteDraft = snapshot.callNoteDraft
        appendedCallNotes = snapshot.appendedCallNotes
        searchText = ""
        pendingAssistantText = ""
        copiedMemberAnswer = nil
        copiedCallNote = nil
        copiedTalkTrack = nil
        copiedEscalationHandoff = nil
        copiedWrapUpPacket = snapshot.copiedWrapUpPacket
        queuedEscalationReason = snapshot.queuedEscalationReason
        lastVoicePromptRehearsal = nil
        demoStage = .idle

        let memberName = SampleData.member(id: id)?.displayName ?? "the selected member"
        resetVoiceConsole(
            title: "Closed routed call selected",
            detail: "Reviewing \(memberName)'s copied wrap-up packet. Reopen the routed call before changing coverage or procedure."
        )
        return true
    }

    private func reopenSelectedRoutedCallIfNeeded() -> Bool {
        guard let selectedMemberID else { return false }
        let wasClosed = closedRoutedCallIDs.remove(selectedMemberID) != nil
        if wasClosed {
            closedRoutedCallSnapshots[selectedMemberID] = nil
        }
        return wasClosed
    }

    private func resetVoiceConsole(title: String, detail: String) {
        transcript = [
            CallTranscriptEntry(role: .system, text: detail)
        ]
        auditEvents = [
            AuditEvent(title: title, detail: detail, status: .info)
        ]
    }

    private func selectedCaseReadyDetail() -> String {
        switch (selectedMember, selectedProcedure) {
        case let (member?, procedure?):
            return "Ready to check \(member.displayName)'s \(procedure.codeSystem) \(procedure.code) coverage."
        case let (member?, nil):
            return "Ready to match a procedure for \(member.displayName)."
        case let (nil, procedure?):
            return "Ready to select a member for \(procedure.codeSystem) \(procedure.code)."
        case (nil, nil):
            return "Ready to select a routed call and procedure."
        }
    }

    private func appendTranscript(_ role: TranscriptRole, _ text: String) {
        transcript.append(CallTranscriptEntry(role: role, text: text))
    }

    private nonisolated static func validateRealtimeEvent(_ event: String) throws {
        if let errorMessage = RealtimeEventParser.errorMessage(from: event) {
            throw RealtimeClientError.serverError(errorMessage)
        }
    }

    private func log(_ title: String, detail: String, status: AuditStatus) {
        auditEvents.insert(AuditEvent(title: title, detail: detail, status: status), at: 0)
        if auditEvents.count > 80 {
            auditEvents.removeLast(auditEvents.count - 80)
        }
    }
}

private final class RealtimeMicrophonePreflightProbe: @unchecked Sendable {
    private let lock = NSLock()
    private var didObserveChunk = false
    private var continuation: CheckedContinuation<Bool, Never>?

    func noteChunk(_ data: Data) {
        guard !data.isEmpty else { return }

        let pendingContinuation: CheckedContinuation<Bool, Never>?
        lock.lock()
        didObserveChunk = true
        pendingContinuation = continuation
        continuation = nil
        lock.unlock()

        pendingContinuation?.resume(returning: true)
    }

    func waitForFirstChunk(timeoutSeconds: TimeInterval) async -> Bool {
        await withCheckedContinuation { continuation in
            lock.lock()
            if didObserveChunk {
                lock.unlock()
                continuation.resume(returning: true)
                return
            }
            self.continuation = continuation
            lock.unlock()

            DispatchQueue.main.asyncAfter(deadline: .now() + timeoutSeconds) { [weak self] in
                self?.timeout()
            }
        }
    }

    private func timeout() {
        let pendingContinuation: CheckedContinuation<Bool, Never>?
        lock.lock()
        pendingContinuation = continuation
        continuation = nil
        lock.unlock()

        pendingContinuation?.resume(returning: false)
    }
}

private struct DemoScenario {
    let title: String
    let memberID: String
    let memberNumber: String
    let procedureCode: String
    let procedureQuery: String
    let callerLine: String
    let assistantLine: String
    let noteContext: String
}
