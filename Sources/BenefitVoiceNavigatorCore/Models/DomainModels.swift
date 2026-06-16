import Foundation

public enum CoverageStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case covered
    case conditional
    case excluded
    case needsReview

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .covered: "Covered"
        case .conditional: "Conditional"
        case .excluded: "Excluded"
        case .needsReview: "Needs Review"
        }
    }

    public var systemImage: String {
        switch self {
        case .covered: "checkmark.seal.fill"
        case .conditional: "exclamationmark.triangle.fill"
        case .excluded: "xmark.octagon.fill"
        case .needsReview: "questionmark.diamond.fill"
        }
    }
}

public enum BenefitSection: String, Codable, CaseIterable, Identifiable, Sendable {
    case overview
    case eligibility
    case coverage
    case exclusions
    case notes
    case authorization

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .overview: "Overview"
        case .eligibility: "Eligibility"
        case .coverage: "Coverage"
        case .exclusions: "Exclusions"
        case .notes: "Notes"
        case .authorization: "Authorization"
        }
    }

    public var systemImage: String {
        switch self {
        case .overview: "rectangle.grid.2x2"
        case .eligibility: "person.text.rectangle"
        case .coverage: "checklist.checked"
        case .exclusions: "nosign"
        case .notes: "note.text"
        case .authorization: "signature"
        }
    }
}

public enum AppNavigationTarget: String, Codable, CaseIterable, Identifiable, Sendable {
    case top
    case caseSummary = "case_summary"
    case caseBriefing = "case_briefing"
    case workflow
    case commandCenter = "command_center"
    case memberAnswer = "member_answer"
    case wrapUp = "wrap_up"
    case evidence
    case guidance
    case escalation
    case procedureSearch = "procedure_search"
    case sectionContent = "section_content"
    case transcript
    case audit

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .top: "Top"
        case .caseSummary: "Case Summary"
        case .caseBriefing: "Case Briefing"
        case .workflow: "Workflow"
        case .commandCenter: "Command Center"
        case .memberAnswer: "Member Answer"
        case .wrapUp: "Wrap-Up"
        case .evidence: "Case Evidence"
        case .guidance: "Advocate Guidance"
        case .escalation: "Escalation Handoff"
        case .procedureSearch: "Procedure Search"
        case .sectionContent: "Section Content"
        case .transcript: "Transcript"
        case .audit: "Audit"
        }
    }
}

public struct AppNavigationRequest: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let target: AppNavigationTarget
    public let section: BenefitSection?

    public init(id: UUID = UUID(), target: AppNavigationTarget, section: BenefitSection? = nil) {
        self.id = id
        self.target = target
        self.section = section
    }
}

public enum CaseMilestone: String, Codable, CaseIterable, Identifiable, Sendable {
    case queued
    case ready
    case sourced
    case noteReady
    case appended
    case closed

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .queued: "Queued"
        case .ready: "Ready"
        case .sourced: "Sourced"
        case .noteReady: "Note Ready"
        case .appended: "Appended"
        case .closed: "Closed"
        }
    }

    public var systemImage: String {
        switch self {
        case .queued: "tray.full"
        case .ready: "arrow.right.circle.fill"
        case .sourced: "doc.text.magnifyingglass"
        case .noteReady: "square.and.pencil"
        case .appended: "checkmark.seal.fill"
        case .closed: "checkmark.circle.fill"
        }
    }
}

public enum NavigatorPrimaryActionKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case runBenefitsCheck
    case queueReview
    case appendNote
    case nextRoutedCall

    public var id: String { rawValue }
}

public struct RoutedCallTriage: Codable, Equatable, Sendable {
    public let serviceCode: String
    public let serviceName: String
    public let coverageStatus: CoverageStatus?

    public init(serviceCode: String, serviceName: String, coverageStatus: CoverageStatus?) {
        self.serviceCode = serviceCode
        self.serviceName = serviceName
        self.coverageStatus = coverageStatus
    }
}

public struct RoutedCallQueueBadge: Codable, Equatable, Sendable {
    public let title: String
    public let systemImage: String
    public let isClosed: Bool

    public init(title: String, systemImage: String, isClosed: Bool) {
        self.title = title
        self.systemImage = systemImage
        self.isClosed = isClosed
    }
}

public struct RoutedCallQueueProgressItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let position: Int
    public let memberName: String
    public let isSelected: Bool
    public let isClosed: Bool

    public init(
        id: String,
        position: Int,
        memberName: String,
        isSelected: Bool,
        isClosed: Bool
    ) {
        self.id = id
        self.position = position
        self.memberName = memberName
        self.isSelected = isSelected
        self.isClosed = isClosed
    }
}

public enum CaseEvidenceStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case ready
    case attention
    case pending

    public var id: String { rawValue }
}

public struct CallControlSignal: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let value: String
    public let detail: String
    public let systemImage: String
    public let status: CaseEvidenceStatus

    public init(
        id: String,
        title: String,
        value: String,
        detail: String,
        systemImage: String,
        status: CaseEvidenceStatus
    ) {
        self.id = id
        self.title = title
        self.value = value
        self.detail = detail
        self.systemImage = systemImage
        self.status = status
    }
}

public struct CaseEvidenceCheck: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let systemImage: String
    public let status: CaseEvidenceStatus

    public init(
        id: String,
        title: String,
        detail: String,
        systemImage: String,
        status: CaseEvidenceStatus
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.status = status
    }
}

public struct CaseActionReceiptItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let systemImage: String
    public let status: CaseEvidenceStatus

    public init(
        id: String,
        title: String,
        detail: String,
        systemImage: String,
        status: CaseEvidenceStatus
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.status = status
    }
}

public struct CallDispositionItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let value: String
    public let detail: String
    public let systemImage: String
    public let status: CaseEvidenceStatus

    public init(
        id: String,
        title: String,
        value: String,
        detail: String,
        systemImage: String,
        status: CaseEvidenceStatus
    ) {
        self.id = id
        self.title = title
        self.value = value
        self.detail = detail
        self.systemImage = systemImage
        self.status = status
    }
}

public enum CaseBriefingTone: String, Codable, CaseIterable, Identifiable, Sendable {
    case neutral
    case positive
    case attention
    case critical
    case source

    public var id: String { rawValue }
}

public struct CaseBriefingItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let systemImage: String
    public let tone: CaseBriefingTone

    public init(
        id: String,
        title: String,
        detail: String,
        systemImage: String,
        tone: CaseBriefingTone
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.tone = tone
    }
}

public enum WrapUpReadinessStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case ready
    case actionNeeded
    case pending

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ready: "Ready"
        case .actionNeeded: "Action Needed"
        case .pending: "Pending"
        }
    }
}

public struct WrapUpReadinessItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let systemImage: String
    public let status: WrapUpReadinessStatus

    public init(
        id: String,
        title: String,
        detail: String,
        systemImage: String,
        status: WrapUpReadinessStatus
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.status = status
    }
}

public struct CaseJourneyStep: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let systemImage: String
    public let isComplete: Bool
    public let isActive: Bool

    public init(
        id: String,
        title: String,
        detail: String,
        systemImage: String,
        isComplete: Bool,
        isActive: Bool
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.isComplete = isComplete
        self.isActive = isActive
    }
}

public enum AdvocateGuidanceTone: String, Codable, CaseIterable, Identifiable, Sendable {
    case positive
    case attention
    case critical
    case source

    public var id: String { rawValue }
}

public struct AdvocateGuidanceItem: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let systemImage: String
    public let tone: AdvocateGuidanceTone

    public init(
        id: String,
        title: String,
        detail: String,
        systemImage: String,
        tone: AdvocateGuidanceTone
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.tone = tone
    }
}

public struct AdvocateTalkTrack: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let status: CoverageStatus
    public let openingLine: String
    public let confirmationLine: String
    public let nextStepLine: String
    public let systemImage: String
    public let isCloseout: Bool
    public let copyActionTitle: String

    public init(
        id: String,
        title: String,
        status: CoverageStatus,
        openingLine: String,
        confirmationLine: String,
        nextStepLine: String,
        systemImage: String,
        isCloseout: Bool = false,
        copyActionTitle: String = "Copy Script"
    ) {
        self.id = id
        self.title = title
        self.status = status
        self.openingLine = openingLine
        self.confirmationLine = confirmationLine
        self.nextStepLine = nextStepLine
        self.systemImage = systemImage
        self.isCloseout = isCloseout
        self.copyActionTitle = copyActionTitle
    }
}

public enum VoiceIntentStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case ready
    case waiting
    case active
    case blocked
    case done
    case actionNeeded

    public var id: String { rawValue }
}

public struct VoiceIntentSummary: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let systemImage: String
    public let status: VoiceIntentStatus

    public init(
        id: String,
        title: String,
        detail: String,
        systemImage: String,
        status: VoiceIntentStatus
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.status = status
    }
}

public struct VoicePromptSuggestion: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let phrase: String
    public let systemImage: String
    public let isPrimary: Bool

    public init(
        id: String,
        title: String,
        phrase: String,
        systemImage: String,
        isPrimary: Bool = false
    ) {
        self.id = id
        self.title = title
        self.phrase = phrase
        self.systemImage = systemImage
        self.isPrimary = isPrimary
    }
}

public struct VoicePromptRehearsalResult: Codable, Equatable, Sendable {
    public let ok: Bool
    public let responseText: String
    public let pasteboardString: String?

    public init(ok: Bool, responseText: String, pasteboardString: String? = nil) {
        self.ok = ok
        self.responseText = responseText
        self.pasteboardString = pasteboardString
    }
}

public struct VoicePromptRehearsalReceipt: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let phrase: String
    public let responseText: String
    public let systemImage: String
    public let ok: Bool

    public init(
        id: String,
        title: String,
        phrase: String,
        responseText: String,
        systemImage: String,
        ok: Bool
    ) {
        self.id = id
        self.title = title
        self.phrase = phrase
        self.responseText = responseText
        self.systemImage = systemImage
        self.ok = ok
    }
}

public struct EscalationRecommendation: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let route: String
    public let reason: String
    public let systemImage: String

    public init(
        id: String,
        title: String,
        detail: String,
        route: String,
        reason: String,
        systemImage: String
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.route = route
        self.reason = reason
        self.systemImage = systemImage
    }
}

public enum VoiceReadinessStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case ready
    case setupNeeded
    case waiting
    case failed

    public var id: String { rawValue }
}

public struct VoiceReadinessCheck: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let systemImage: String
    public let status: VoiceReadinessStatus

    public init(
        id: String,
        title: String,
        detail: String,
        systemImage: String,
        status: VoiceReadinessStatus
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.status = status
    }
}

public enum RealtimeConnectionCheckState: String, Codable, CaseIterable, Identifiable, Sendable {
    case notRun
    case checking
    case passed
    case failed

    public var id: String { rawValue }
}

public struct RealtimeConnectionCheckResult: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let state: RealtimeConnectionCheckState
    public let title: String
    public let detail: String
    public let systemImage: String
    public let timestamp: Date?

    public init(
        id: String = "realtime_connection_check",
        state: RealtimeConnectionCheckState,
        title: String,
        detail: String,
        systemImage: String,
        timestamp: Date? = nil
    ) {
        self.id = id
        self.state = state
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.timestamp = timestamp
    }
}

public enum DemoWorkflowStage: String, Codable, CaseIterable, Identifiable, Sendable {
    case idle
    case listening
    case memberLookup
    case procedureMatch
    case coverageCheck
    case planNotes
    case noteDraft
    case done

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .idle: "Ready for coverage check"
        case .listening: "Listening to caller context"
        case .memberLookup: "Looking up member"
        case .procedureMatch: "Matching procedure"
        case .coverageCheck: "Checking coverage"
        case .planNotes: "Loading plan notes"
        case .noteDraft: "Drafting call note"
        case .done: "Call note ready for confirmation"
        }
    }

    public var detail: String {
        switch self {
        case .idle:
            "Run the selected synthetic benefits check."
        case .listening:
            "Capturing the caller request and advocate context before using Benefits Navigator tools."
        case .memberLookup:
            "Confirming the routed member, plan, group, and active eligibility."
        case .procedureMatch:
            "Matching the caller phrase to a synthetic CPT procedure."
        case .coverageCheck:
            "Reviewing the selected plan coverage rule and authorization requirement."
        case .planNotes:
            "Loading inclusions, exclusions, plan notes, and the reviewed policy source."
        case .noteDraft:
            "Preparing an advocate-ready call note with coverage, authorization, and source details."
        case .done:
            "Review the drafted note, confirm the source, then append it to the synthetic case record."
        }
    }

    public var systemImage: String {
        switch self {
        case .idle: "arrow.right.circle.fill"
        case .listening: "ear"
        case .memberLookup: "person.text.rectangle"
        case .procedureMatch: "cross.case"
        case .coverageCheck: "checklist.checked"
        case .planNotes: "note.text"
        case .noteDraft: "square.and.pencil"
        case .done: "checkmark.seal.fill"
        }
    }
}

public struct MemberProfile: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let displayName: String
    public let memberNumber: String
    public let planID: String
    public let planName: String
    public let groupNumber: String
    public let relationship: String
    public let effectiveDate: String
    public let status: String
    public let syntheticDOB: String
    public let callReason: String

    public init(
        id: String,
        displayName: String,
        memberNumber: String,
        planID: String,
        planName: String,
        groupNumber: String,
        relationship: String,
        effectiveDate: String,
        status: String,
        syntheticDOB: String,
        callReason: String
    ) {
        self.id = id
        self.displayName = displayName
        self.memberNumber = memberNumber
        self.planID = planID
        self.planName = planName
        self.groupNumber = groupNumber
        self.relationship = relationship
        self.effectiveDate = effectiveDate
        self.status = status
        self.syntheticDOB = syntheticDOB
        self.callReason = callReason
    }
}

public struct Procedure: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let code: String
    public let codeSystem: String
    public let name: String
    public let category: String
    public let commonPhrases: [String]

    public init(
        id: String,
        code: String,
        codeSystem: String,
        name: String,
        category: String,
        commonPhrases: [String]
    ) {
        self.id = id
        self.code = code
        self.codeSystem = codeSystem
        self.name = name
        self.category = category
        self.commonPhrases = commonPhrases
    }
}

public struct CoverageRule: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let planID: String
    public let procedureCode: String
    public let status: CoverageStatus
    public let summary: String
    public let memberFacingSummary: String
    public let inclusions: [String]
    public let exclusions: [String]
    public let notes: [String]
    public let priorAuthorizationRequired: Bool
    public let sourceDocument: String
    public let lastReviewed: String

    public init(
        id: String,
        planID: String,
        procedureCode: String,
        status: CoverageStatus,
        summary: String,
        memberFacingSummary: String,
        inclusions: [String],
        exclusions: [String],
        notes: [String],
        priorAuthorizationRequired: Bool,
        sourceDocument: String,
        lastReviewed: String
    ) {
        self.id = id
        self.planID = planID
        self.procedureCode = procedureCode
        self.status = status
        self.summary = summary
        self.memberFacingSummary = memberFacingSummary
        self.inclusions = inclusions
        self.exclusions = exclusions
        self.notes = notes
        self.priorAuthorizationRequired = priorAuthorizationRequired
        self.sourceDocument = sourceDocument
        self.lastReviewed = lastReviewed
    }
}

public enum TranscriptRole: String, Codable, Sendable {
    case caller
    case advocate
    case assistant
    case system

    public var title: String {
        switch self {
        case .caller: "Caller"
        case .advocate: "Advocate"
        case .assistant: "Assistant"
        case .system: "System"
        }
    }
}

public struct CallTranscriptEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let role: TranscriptRole
    public let text: String
    public let timestamp: Date

    public init(id: UUID = UUID(), role: TranscriptRole, text: String, timestamp: Date = Date()) {
        self.id = id
        self.role = role
        self.text = text
        self.timestamp = timestamp
    }
}

public enum AuditStatus: String, Codable, Sendable {
    case info
    case success
    case blocked
    case failure
}

public struct AuditEvent: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let title: String
    public let detail: String
    public let status: AuditStatus
    public let timestamp: Date

    public init(id: UUID = UUID(), title: String, detail: String, status: AuditStatus, timestamp: Date = Date()) {
        self.id = id
        self.title = title
        self.detail = detail
        self.status = status
        self.timestamp = timestamp
    }
}

public enum VoiceSessionStatus: Equatable, Sendable {
    case idle
    case mock
    case connecting
    case live
    case failed(String)

    public var title: String {
        switch self {
        case .idle: "Idle"
        case .mock: "Mock"
        case .connecting: "Connecting"
        case .live: "Live"
        case .failed: "Failed"
        }
    }
}

public enum RealtimeTurnCaptureState: Equatable, Sendable {
    case idle
    case starting
    case recording
    case sending
    case waitingForAssistant
    case failed(String)

    public var title: String {
        switch self {
        case .idle: "Ready"
        case .starting: "Starting mic"
        case .recording: "Listening"
        case .sending: "Sending"
        case .waitingForAssistant: "Responding"
        case .failed: "Turn Failed"
        }
    }
}
