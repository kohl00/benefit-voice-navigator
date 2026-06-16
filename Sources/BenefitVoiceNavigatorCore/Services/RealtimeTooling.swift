import Foundation

public enum NavigatorToolName: String, CaseIterable, Sendable {
    case lookupMember = "lookup_member"
    case selectRoutedCall = "select_routed_call"
    case searchProcedure = "search_procedure"
    case openBenefitSection = "open_benefit_section"
    case navigateApp = "navigate_app"
    case lookupCoverage = "lookup_coverage"
    case getInclusionsExclusions = "get_inclusions_exclusions"
    case getPlanNotes = "get_plan_notes"
    case draftCallNote = "draft_call_note"
    case appendCallNote = "append_call_note"
    case escalateToHuman = "escalate_to_human"
    case waitForUser = "wait_for_user"
}

public struct RealtimeToolDefinition: Identifiable, Equatable, Sendable {
    public let name: String
    public let description: String
    public let parameters: JSONValue

    public var id: String { name }

    public func asJSON() -> JSONValue {
        .object([
            "type": .string("function"),
            "name": .string(name),
            "description": .string(description),
            "parameters": parameters
        ])
    }
}

public struct ToolOutput: Codable, Equatable, Sendable {
    public let ok: Bool
    public let responseText: String
    public let data: [String: JSONValue]
    public let requireRepeatVerbatim: Bool

    public var shouldCreateSpokenFollowUp: Bool {
        data["should_speak"]?.boolValue != false
    }

    public init(
        ok: Bool,
        responseText: String,
        data: [String: JSONValue] = [:],
        requireRepeatVerbatim: Bool = false
    ) {
        self.ok = ok
        self.responseText = responseText
        self.data = data
        self.requireRepeatVerbatim = requireRepeatVerbatim
    }
}

public enum RealtimeToolCatalog {
    public static let tools: [RealtimeToolDefinition] = [
        RealtimeToolDefinition(
            name: NavigatorToolName.lookupMember.rawValue,
            description: "Look up the synthetic member record by exact member number. Confirm the member number before using this tool.",
            parameters: objectSchema(required: ["member_number"], properties: [
                "member_number": stringSchema("Exact member number, for example HCSC-782-441-009.")
            ])
        ),
        RealtimeToolDefinition(
            name: NavigatorToolName.selectRoutedCall.rawValue,
            description: "Select or switch the visible routed call/profile by member name, member id, member number, or queue direction. Use this for natural-language UI navigation such as switch to Jordan, go to the next profile, previous case, or first open call.",
            parameters: objectSchema(required: [], properties: [
                "member_query": stringSchema("Optional member display name, first or last name, synthetic member id, or member number, for example Jordan Brooks, Jordan, member_jordan, or HCSC-551-220-114."),
                "direction": enumSchema("Optional queue direction when no member name is supplied.", values: ["current", "next", "previous", "first_open"])
            ])
        ),
        RealtimeToolDefinition(
            name: NavigatorToolName.searchProcedure.rawValue,
            description: "Search synthetic Benefits Navigator procedures by CPT code, procedure name, or common caller phrase.",
            parameters: objectSchema(required: ["query"], properties: [
                "query": stringSchema("Procedure phrase or code, such as knee MRI or 73721.")
            ])
        ),
        RealtimeToolDefinition(
            name: NavigatorToolName.openBenefitSection.rawValue,
            description: "Move the wrapped Benefits Navigator surface to a named section.",
            parameters: objectSchema(required: ["section"], properties: [
                "section": enumSchema("Benefits Navigator section.", values: BenefitSection.allCases.map(\.rawValue))
            ])
        ),
        RealtimeToolDefinition(
            name: NavigatorToolName.navigateApp.rawValue,
            description: "Scroll or navigate the visible app surface to a specific panel, section, transcript, or audit area. Use this for natural-language UI commands like scroll down to evidence, show the transcript, jump to authorization, go to the top, or open audit.",
            parameters: objectSchema(required: ["target"], properties: [
                "target": enumSchema("Visible destination in the app.", values: AppNavigationTarget.allCases.map(\.rawValue)),
                "section": enumSchema("Optional Benefits Navigator section to open before scrolling to section content.", values: BenefitSection.allCases.map(\.rawValue))
            ])
        ),
        RealtimeToolDefinition(
            name: NavigatorToolName.lookupCoverage.rawValue,
            description: "Look up coverage for the selected or supplied member and procedure.",
            parameters: objectSchema(required: ["procedure_code"], properties: [
                "member_id": stringSchema("Optional synthetic member id. Use the selected member if omitted."),
                "procedure_code": stringSchema("Procedure code such as 73721 or 95810.")
            ])
        ),
        RealtimeToolDefinition(
            name: NavigatorToolName.getInclusionsExclusions.rawValue,
            description: "Return inclusion and exclusion details for the current coverage result.",
            parameters: objectSchema(required: [], properties: [:])
        ),
        RealtimeToolDefinition(
            name: NavigatorToolName.getPlanNotes.rawValue,
            description: "Return plan notes and source document details for the current coverage result.",
            parameters: objectSchema(required: [], properties: [:])
        ),
        RealtimeToolDefinition(
            name: NavigatorToolName.draftCallNote.rawValue,
            description: "Draft a benefits call note from the current selected member, procedure, coverage result, and source evidence.",
            parameters: objectSchema(required: [], properties: [
                "additional_context": stringSchema("Optional one-line advocate context to include in the draft.")
            ])
        ),
        RealtimeToolDefinition(
            name: NavigatorToolName.appendCallNote.rawValue,
            description: "Report that the drafted call note is ready for visible advocate confirmation. This Realtime tool never appends the note; the advocate must use the visible Append Note button for writeback.",
            parameters: objectSchema(required: [], properties: [:])
        ),
        RealtimeToolDefinition(
            name: NavigatorToolName.escalateToHuman.rawValue,
            description: "Escalate the call to a human specialist when policy uncertainty, dissatisfaction, or unsupported workflow requires it.",
            parameters: objectSchema(required: ["reason"], properties: [
                "reason": stringSchema("Short reason for escalation.")
            ])
        ),
        RealtimeToolDefinition(
            name: NavigatorToolName.waitForUser.rawValue,
            description: "Use when audio is silence, background noise, hold music, side conversation, or not addressed to the assistant.",
            parameters: objectSchema(required: [], properties: [:])
        )
    ]

    public static func sessionToolsJSON() -> JSONValue {
        .array(tools.map { $0.asJSON() })
    }

    private static func objectSchema(required: [String], properties: [String: JSONValue]) -> JSONValue {
        .object([
            "type": .string("object"),
            "properties": .object(properties),
            "required": .array(required.map { .string($0) })
        ])
    }

    private static func stringSchema(_ description: String) -> JSONValue {
        .object([
            "type": .string("string"),
            "description": .string(description)
        ])
    }

    private static func boolSchema(_ description: String) -> JSONValue {
        .object([
            "type": .string("boolean"),
            "description": .string(description)
        ])
    }

    private static func enumSchema(_ description: String, values: [String]) -> JSONValue {
        .object([
            "type": .string("string"),
            "description": .string(description),
            "enum": .array(values.map { .string($0) })
        ])
    }
}
