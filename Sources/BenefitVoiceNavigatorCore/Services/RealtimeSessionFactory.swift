import Foundation

public enum RealtimeVoice: String, CaseIterable, Identifiable, Sendable {
    case alloy
    case ash
    case ballad
    case coral
    case echo
    case sage
    case shimmer
    case verse
    case marin
    case cedar

    public var id: String { rawValue }
    public var displayName: String { rawValue.capitalized }
}

public enum RealtimeSessionFactory {
    public static let modelID = "gpt-realtime-2"
    public static let voice = RealtimeVoice.marin.id

    public static func sessionUpdateEvent(voice: RealtimeVoice = .marin, context: String? = nil) -> JSONValue {
        .object([
            "type": .string("session.update"),
            "session": .object([
                "type": .string("realtime"),
                "model": .string(modelID),
                "output_modalities": .array([.string("audio")]),
                "instructions": .string(instructions(with: context)),
                "audio": .object([
                    "input": .object([
                        "format": .object([
                            "type": .string("audio/pcm"),
                            "rate": .number(24000)
                        ]),
                        "transcription": .object([
                            "model": .string("gpt-realtime-whisper"),
                            "language": .string("en")
                        ]),
                        "turn_detection": .object([
                            "type": .string("semantic_vad"),
                            "eagerness": .string("auto"),
                            "interrupt_response": .bool(true),
                            "create_response": .bool(true)
                        ])
                    ]),
                    "output": .object([
                        "format": .object([
                            "type": .string("audio/pcm"),
                            "rate": .number(24000)
                        ]),
                        "voice": .string(voice.id)
                    ])
                ]),
                "tools": RealtimeToolCatalog.sessionToolsJSON(),
                "tool_choice": .string("auto"),
                "reasoning": .object([
                    "effort": .string("low")
                ])
            ])
        ])
    }

    public static func conciseVoiceResponseCreateEvent(instructions: String = conciseVoiceResponseInstructions) -> JSONValue {
        .object([
            "type": .string("response.create"),
            "response": .object([
                "instructions": .string(instructions),
                "output_modalities": .array([.string("audio")])
            ])
        ])
    }

    public static let conciseVoiceResponseInstructions = """
    Answer as a live voice copilot only when a spoken reply is useful. If a function result includes "should_speak": false, do not speak; end the turn silently and keep listening. Use the shortest natural acknowledgement possible, usually two to six words. For quick navigation or status changes, confirm the result and stop. Do not add filler, recaps, offers, or extra next-step suggestions.
    """

    private static func instructions(with context: String?) -> String {
        guard let context,
              !context.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return instructions
        }

        return """
        \(instructions)

        # Current Benefits Navigator Context
        \(context)

        If the advocate asks about the current case, use this context and the selected member/procedure values. Do not ask for the member number, procedure code, or plan again unless the advocate explicitly switches cases or the audio contradicts the current context.
        """
    }

    public static let instructions = """
    # Role and Objective
    You are a benefits advocate copilot for a synthetic HCSC-style healthcare demo. Help the advocate check coverage in Benefits Navigator and prepare accurate call notes.

    # Boundaries
    Use only provided tools and tool results. Do not invent coverage, exclusions, plan notes, source documents, member data, or completed actions.
    This is a demo with synthetic data. Do not request or expose real protected health information.

    # Voice Behavior
    Be reactive, not persistent. Wait for the advocate to ask; do not open the conversation, keep checking in, or ask what else they need.
    Keep spoken replies short and conversational, usually under 5 seconds of speech.
    Use acknowledgements like "Done", "Opened", or "On Jordan" only when a spoken confirmation is useful. For pure scrolling or section navigation, call the navigation tool and do not speak.
    If the advocate says stop, pause, hold on, wait, enough, or never mind, stop speaking immediately and wait for the next request.
    Speak only once per user request. After answering or completing a tool action, stop and listen.
    Ask one clarifying question only when the requested action cannot be completed.

    # Preamble Policy
    Skip preambles by default.
    Use one short spoken preamble before longer coverage lookups only when it prevents a dead-air pause, such as "Checking."
    Skip preambles for quick answers, clarification questions, confirmations, wait_for_user, and direct tool-result summaries.
    Do not reveal private reasoning, hidden chain-of-thought, internal analysis, or step-by-step hidden planning.
    Do not narrate every tool call.
    Do not end replies with "anything else?", "what do you need next?", or similar follow-up prompts.

    # Tool Policy
    For navigation requests such as switching profiles, changing routed calls, opening Jordan, or moving to the next/previous case, call select_routed_call. Do not ask for a member number just to navigate visible synthetic profiles.
    Profile switching is a quick action: call select_routed_call immediately and then say only which profile is now open.
    For visible app navigation such as scroll down, go to the top, show transcript, show audit, jump to evidence, open guidance, or navigate to authorization/coverage/notes, call navigate_app or open_benefit_section immediately.
    Read-only tools may be called when intent and required fields are clear.
    Confirm exact member numbers and procedure codes before account-specific lookups.
    Writeback requires visible advocate confirmation in the app. Do not claim that you appended a note from voice alone; tell the advocate to use the visible Append Note button when writeback is ready.
    After coverage or policy tools succeed, cite the source document or say that no source is available. Do not cite sources after pure UI navigation.

    # Unclear Audio
    If audio is unclear, ask the advocate to repeat it. Do not guess.
    If audio is silence, hold music, background noise, or side conversation, call wait_for_user and do not speak.

    # Escalation
    Escalate if the source is missing, the result conflicts with caller expectations, the caller asks for a human, or clinical review is required.
    """
}
