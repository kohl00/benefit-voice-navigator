import BenefitVoiceNavigatorCore
import Foundation

@main
struct BenefitVoiceNavigatorValidation {
    @MainActor
    static func main() async {
        coverageLookupSelectsConditionalMRIResult()
        coveredProcedureDoesNotRequireAuthorization()
        excludedProcedureReturnsExclusion()
        wrongMemberNumberIsBlocked()
        missingCoverageRuleIsBlocked()
        unknownProcedureIsBlocked()
        appendCallNoteRequiresConfirmation()
        toolCatalogHasNoDuplicateNamesAndCoversRouterCases()
        toolCatalogExposesProfileNavigation()
        toolCatalogExposesAppNavigation()
        apiKeyResolverPrefersStoredKey()
        apiKeyResolverFallsBackToEnvironment()
        apiKeyResolverReportsStoredKeyPresence()
        apiKeyValidatorRejectsImplausibleKeys()
        voiceReadinessReflectsKeyState()
        realtimeSessionRequestsValidOutputModality()
        realtimeSessionUsesConfiguredVoice()
        realtimeSessionUsesSemanticVAD()
        realtimeInstructionsConfigurePreambles()
        realtimeInstructionsExposeProfileNavigation()
        realtimeStartupDoesNotCreateAssistantTurn()
        realtimeConciseVoiceResponseCreateConfiguresShortAudioTurns()
        realtimeNavigationToolOutputsStaySilent()
        realtimeStoreKeepsMicLiveDuringAssistantSpeech()
        realtimeAudioBridgeUsesSharedVoiceProcessingEngine()
        realtimeStoreAuditsTurnLatency()
        realtimeVoiceCatalogListsSupportedBuiltInVoices()
        realtimeStoreSelectionFeedsReadinessAndSessionPayload()
        realtimeVoiceSelectionLockFollowsSessionState()
        realtimeParserExtractsFunctionCalls()
        realtimeParserExtractsErrorMessages()
        realtimeParserExtractsOutputAudioChunkMetadata()
        realtimeParserRejectsOutOfRangeAudioChunkMetadata()
        realtimeParserExtractsInputAudioTranscript()
        realtimeParserDetectsInputSpeechStart()
        realtimeParserDetectsInputSpeechStopAndCommit()
        realtimeParserDetectsOutputAudioDone()
        realtimeParserDetectsResponseLifecycle()
        realtimeTruncateEventUsesAssistantAudioCursor()
        realtimeAudioPlaybackTrackerReportsPlayedDurationOnInterrupt()
        realtimeMicStatsReportEarlyDigitalSilenceForFallback()
        realtimeMicUplinkPolicySuppressesNormalCaptureDuringAssistantOutput()
        realtimeNormalCaptureDoesNotExposeAmplitudeBargeIn()
        await realtimeAudioSendPipelinePreservesMicChunkOrder()
        await realtimeAudioSendPipelineBoundsBacklogToNewestChunks()
        speechFormatterReadsIdentifiersConservatively()
        routedCallTriageSurfacesScenarioPosture()
        routedCallSelectionLoadsScenarioProcedure()
        routedProcedureRestoreRecoversFromExploratorySelection()
        procedureSearchQueryStateSupportsRecovery()
        routedCallNavigationCyclesScenarioQueue()
        realtimeToolSelectsRoutedCallByNameAndDirection()
        routedCallQueueContextTracksCurrentAndNextCall()
        routedCallProgressSelectionOpensRoutedCases()
        routedCallQueueBadgesTrackClosedCases()
        await routedCallSelectionResetsVoiceConsoleContext()
        benefitsCheckActionLabelsFollowWorkflowState()
        await primaryCaseActionFollowsWorkflowState()
        navigatorCommandAvailabilityFollowsWorkflowState()
        caseActionReceiptTracksWorkflowState()
        callControlSignalsTrackWorkflowState()
        callDispositionSummarizesOutcomeAndRecordState()
        caseBriefingTracksWorkflowState()
        caseJourneyStepsTrackCloseoutPath()
        caseJourneyStepFocusMovesRelevantSections()
        voiceIntentSummariesFollowWorkflowState()
        voicePromptSuggestionsFollowWorkflowState()
        voicePromptRehearsalExecutesSuggestedActions()
        mainVoiceShortcutTracksPrimaryPrompt()
        caseMilestoneFollowsWorkflowState()
        caseSummaryStringsStayAdvocateReady()
        caseEvidenceChecksTrackReviewAndWriteback()
        wrapUpReadinessTracksCaseClosure()
        wrapUpPacketCopiedStateFollowsCaseLifecycle()
        advocateGuidanceTracksCoveragePosture()
        advocateTalkTrackTranslatesCoverageIntoLiveCallLanguage()
        talkTrackCopiedStateFollowsCaseLifecycle()
        escalationRecommendationFollowsHighRiskCases()
        escalationHandoffCopiedStateFollowsCaseLifecycle()
        memberAnswerSummarizesConditionalCoverage()
        memberAnswerSummarizesExcludedCoverage()
        memberAnswerClearsWhenCaseResets()
        memberAnswerCopiedStateFollowsCaseLifecycle()
        callNoteCopiedStateFollowsCaseLifecycle()
        coverageLookupClearsStaleCallNote()
        toolLookupsClearStaleCaseState()
        await demoProgressStageRunsDuringScenario()
        await demoScenarioUsesSelectedJordanCall()
        await demoScenarioUsesSelectedDevonCall()
        print("BenefitVoiceNavigatorValidation passed")
    }

    @MainActor
    private static func coverageLookupSelectsConditionalMRIResult() {
        let store = NavigatorStore()

        let member = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-782-441-009")
        ])
        expect(member.ok, "member lookup should succeed")

        let procedure = store.executeTool(name: NavigatorToolName.searchProcedure.rawValue, arguments: [
            "query": .string("knee MRI")
        ])
        expect(procedure.ok, "procedure search should succeed")

        let coverage = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        expect(coverage.ok, "coverage lookup should succeed")
        expect(store.coverageResult?.status == .conditional, "MRI result should be conditional")
        expect(store.activeSection == .authorization, "prior authorization should open authorization section")
        expect(coverage.data["prior_authorization_required"]?.boolValue == true, "prior authorization flag should be true")
    }

    @MainActor
    private static func coveredProcedureDoesNotRequireAuthorization() {
        let store = NavigatorStore()
        _ = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-782-441-009")
        ])

        let coverage = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("97161")
        ])

        expect(coverage.ok, "covered PT evaluation should be found")
        expect(store.coverageResult?.status == .covered, "PT evaluation should be covered")
        expect(store.coverageResult?.priorAuthorizationRequired == false, "PT evaluation should not require prior auth")
        expect(store.activeSection == .coverage, "non-auth result should keep coverage section active")
    }

    @MainActor
    private static func excludedProcedureReturnsExclusion() {
        let store = NavigatorStore()
        _ = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-944-019-771")
        ])

        let coverage = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])

        expect(coverage.ok, "excluded genetic panel should still return a sourced result")
        expect(store.coverageResult?.status == .excluded, "genetic panel should be excluded")
        expect(coverage.responseText.contains("Source:"), "coverage response should cite source")
    }

    @MainActor
    private static func wrongMemberNumberIsBlocked() {
        let store = NavigatorStore()
        let output = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-000-000-000")
        ])

        expect(!output.ok, "unknown member lookup should be blocked")
        expect(output.responseText.contains("No synthetic member matched"), "unknown member should ask for confirmation")
    }

    @MainActor
    private static func missingCoverageRuleIsBlocked() {
        let store = NavigatorStore()
        _ = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-551-220-114")
        ])

        let output = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        expect(!output.ok, "missing plan/procedure rule should be blocked")
        expect(output.responseText.contains("No synthetic coverage rule"), "missing source should be explicit")
    }

    @MainActor
    private static func unknownProcedureIsBlocked() {
        let store = NavigatorStore()
        let output = store.executeTool(name: NavigatorToolName.searchProcedure.rawValue, arguments: [
            "query": .string("definitely not a procedure")
        ])

        expect(!output.ok, "unknown procedure query should be blocked")
        expect(output.responseText.contains("No procedure match"), "unknown procedure should request clearer input")
    }

    @MainActor
    private static func appendCallNoteRequiresConfirmation() {
        let store = NavigatorStore()
        expect(!store.canAppendCallNote, "append command should start disabled without a draft")
        store.callNoteDraft = "Synthetic note"
        expect(store.canAppendCallNote, "append command should enable when a draft is ready")

        let blocked = store.executeTool(name: NavigatorToolName.appendCallNote.rawValue, arguments: [
            "confirmed": .bool(false)
        ])
        expect(!blocked.ok, "unconfirmed append should be blocked")
        expect(store.appendedCallNotes.isEmpty, "blocked append should not persist notes")

        let appended = store.executeTool(name: NavigatorToolName.appendCallNote.rawValue, arguments: [
            "confirmed": .bool(true)
        ])
        expect(!appended.ok, "Realtime append tool should not be able to self-confirm")
        expect(appended.responseText.contains("visible Append Note button"), "Realtime append tool should direct the advocate to visible confirmation")
        expect(store.appendedCallNotes.isEmpty, "Realtime append tool should not persist notes")
        expect(store.canAppendCallNote, "visible append command should remain available after blocked Realtime append")

        let repeated = store.appendConfirmedCallNote()
        expect(repeated.ok, "visible confirmed append should succeed")
        expect(store.appendedCallNotes == ["Synthetic note"], "duplicate append should not persist another copy")
        expect(repeated.data["already_appended"]?.boolValue == false, "first visible append should report new writeback")

        let duplicate = store.appendConfirmedCallNote()
        expect(duplicate.ok, "duplicate append should be idempotent")
        expect(store.appendedCallNotes == ["Synthetic note"], "duplicate append should not persist another copy")
        expect(duplicate.data["already_appended"]?.boolValue == true, "duplicate append should report existing state")
    }

    private static func toolCatalogHasNoDuplicateNamesAndCoversRouterCases() {
        let names = RealtimeToolCatalog.tools.map(\.name)
        expect(Set(names).count == names.count, "tool names should be unique")
        expect(Set(names) == Set(NavigatorToolName.allCases.map(\.rawValue)), "tool catalog should cover every router case")
    }

    private static func toolCatalogExposesProfileNavigation() {
        guard let tool = RealtimeToolCatalog.tools.first(where: { $0.name == NavigatorToolName.selectRoutedCall.rawValue }),
              let parameters = tool.parameters.objectValue,
              let properties = parameters["properties"]?.objectValue
        else {
            expect(false, "Realtime tool catalog should include routed-call selection for voice profile switching")
            return
        }

        expect(tool.description.contains("switch"), "profile navigation tool should describe switching routed calls")
        expect(properties["member_query"] != nil, "profile navigation tool should accept member names or ids")
        expect(properties["direction"] != nil, "profile navigation tool should accept queue direction")
    }

    @MainActor
    private static func toolCatalogExposesAppNavigation() {
        guard let tool = RealtimeToolCatalog.tools.first(where: { $0.name == NavigatorToolName.navigateApp.rawValue }),
              let parameters = tool.parameters.objectValue,
              let properties = parameters["properties"]?.objectValue
        else {
            expect(false, "Realtime tool catalog should include app navigation for voice-controlled scrolling")
            return
        }

        expect(tool.description.contains("Scroll") || tool.description.contains("scroll"), "app navigation tool should describe scrolling")
        expect(properties["target"] != nil, "app navigation tool should accept a destination target")
        expect(properties["section"] != nil, "app navigation tool should accept optional benefit sections")

        let store = NavigatorStore()
        let output = store.executeTool(name: NavigatorToolName.navigateApp.rawValue, arguments: [
            "target": .string(AppNavigationTarget.evidence.rawValue)
        ])
        expect(output.ok, "navigate_app should accept visible app targets")
        expect(store.appNavigationRequest?.target == .evidence, "navigate_app should publish a scroll request")
        expect(output.data["should_speak"]?.boolValue == false, "navigate_app should not force a spoken follow-up for pure scrolling")

        let sectionOutput = store.executeTool(name: NavigatorToolName.navigateApp.rawValue, arguments: [
            "target": .string(AppNavigationTarget.sectionContent.rawValue),
            "section": .string(BenefitSection.authorization.rawValue)
        ])
        expect(sectionOutput.ok, "navigate_app should accept target plus section")
        expect(store.activeSection == .authorization, "navigate_app should open requested section before scrolling")
        expect(sectionOutput.data["should_speak"]?.boolValue == false, "section navigation should not force extra assistant chatter")
    }

    private static func apiKeyResolverPrefersStoredKey() {
        let resolution = OpenAIAPIKeyValidator.resolve(
            stored: " sk-test-stored-1234567890 ",
            environment: "sk-test-env-1234567890"
        )

        expect(resolution.key == "sk-test-stored-1234567890", "stored key should take precedence")
        if case .storedKeychain(let masked) = resolution.source {
            expect(masked == "••••7890", "stored key should be masked")
        } else {
            expect(false, "stored key source should be reported")
        }
    }

    private static func apiKeyResolverFallsBackToEnvironment() {
        let resolution = OpenAIAPIKeyValidator.resolve(
            stored: nil,
            environment: " sk-test-env-abcdef1234 "
        )

        expect(resolution.key == "sk-test-env-abcdef1234", "environment key should be used when no saved key exists")
        if case .environment(let masked) = resolution.source {
            expect(masked == "••••1234", "environment key should be masked")
        } else {
            expect(false, "environment key source should be reported")
        }
    }

    private static func apiKeyResolverReportsStoredKeyPresence() {
        let source = OpenAIAPIKeyValidator.resolvePresence(
            hasStoredKey: true,
            environment: "sk-test-env-abcdef1234"
        )

        if case .storedKeychain(let marker) = source {
            expect(marker == OpenAIAPIKeyValidator.savedKeyIndicator, "presence check should report saved key without reading secret data")
            expect(source.detail == "A saved macOS Keychain key is available.", "presence check should avoid showing a masked suffix")
        } else {
            expect(false, "stored key presence should take precedence")
        }
    }

    private static func apiKeyValidatorRejectsImplausibleKeys() {
        expect(!OpenAIAPIKeyValidator.isPlausible(""), "empty key should be invalid")
        expect(!OpenAIAPIKeyValidator.isPlausible("not-a-key"), "non sk prefix should be invalid")
        expect(OpenAIAPIKeyValidator.isPlausible("sk-test-valid-1234567890"), "sk-prefixed key with enough length should be plausible")
    }

    @MainActor
    private static func voiceReadinessReflectsKeyState() {
        let store = NavigatorStore()
        store.openAIKeySource = .missing

        expect(store.voiceReadinessTitle == "Mock voice ready", "missing key should make mock readiness explicit")
        let missingChecks = Dictionary(uniqueKeysWithValues: store.voiceReadinessChecks.map { ($0.id, $0) })
        expect(missingChecks["api_key"]?.status == .setupNeeded, "missing key should require setup for live voice")
        expect(missingChecks["realtime_session"]?.status == .setupNeeded, "missing key should block Realtime session checks")
        expect(missingChecks["microphone"]?.detail.contains("mock mode") == true, "missing key should not imply microphone capture")
        expect(missingChecks["data_boundary"]?.status == .ready, "synthetic data boundary should always be ready")

        store.openAIKeySource = .environment(masked: "••••1234")
        let liveChecks = Dictionary(uniqueKeysWithValues: store.voiceReadinessChecks.map { ($0.id, $0) })
        expect(store.voiceReadinessTitle == "Live voice ready", "configured key should make live readiness explicit")
        expect(liveChecks["api_key"]?.status == .ready, "environment key should satisfy API-key readiness")
        expect(liveChecks["realtime_session"]?.status == .waiting, "configured key should show Realtime session check as pending until checked")
        expect(liveChecks["microphone"]?.status == .waiting, "configured key should indicate pending microphone permission")

        store.realtimeConnectionCheck = RealtimeConnectionCheckResult(
            state: .passed,
            title: "Realtime checked",
            detail: "Synthetic pass",
            systemImage: "checkmark.seal.fill"
        )
        let checkedLiveChecks = Dictionary(uniqueKeysWithValues: store.voiceReadinessChecks.map { ($0.id, $0) })
        expect(checkedLiveChecks["realtime_session"]?.status == .ready, "passed check should satisfy Realtime session readiness")

        store.realtimeConnectionCheck = RealtimeConnectionCheckResult(
            state: .failed,
            title: "Realtime check failed",
            detail: "Synthetic failure",
            systemImage: "exclamationmark.triangle.fill"
        )
        let failedLiveChecks = Dictionary(uniqueKeysWithValues: store.voiceReadinessChecks.map { ($0.id, $0) })
        expect(failedLiveChecks["realtime_session"]?.status == .failed, "failed check should surface as failed readiness")
    }

    private static func realtimeSessionRequestsValidOutputModality() {
        guard let event = RealtimeSessionFactory.sessionUpdateEvent().objectValue,
              let session = event["session"]?.objectValue,
              let modalities = session["output_modalities"]?.arrayValue
        else {
            expect(false, "session update should include output modalities")
            return
        }

        expect(modalities == [.string("audio")], "Realtime should request audio only because audio responses include transcripts")
    }

    private static func realtimeSessionUsesConfiguredVoice() {
        guard let event = RealtimeSessionFactory.sessionUpdateEvent(voice: .cedar).objectValue,
              let session = event["session"]?.objectValue,
              let audio = session["audio"]?.objectValue,
              let output = audio["output"]?.objectValue,
              let format = output["format"]?.objectValue
        else {
            expect(false, "session update should include audio output configuration")
            return
        }

        expect(
            format == [
                "type": .string("audio/pcm"),
                "rate": .number(24_000)
            ],
            "Realtime output audio should declare the PCM sample rate required by the Realtime session schema"
        )
        expect(output["voice"] == .string(RealtimeVoice.cedar.id), "Realtime session update should use the selected voice")
    }

    private static func realtimeSessionUsesSemanticVAD() {
        guard let event = RealtimeSessionFactory.sessionUpdateEvent().objectValue,
              let session = event["session"]?.objectValue,
              let audio = session["audio"]?.objectValue,
              let input = audio["input"]?.objectValue
        else {
            expect(false, "session update should include audio input configuration")
            return
        }

        let turnDetection = input["turn_detection"]?.objectValue
        expect(turnDetection?["type"] == .string("semantic_vad"), "Realtime session should use semantic VAD so live speech triggers responses without Record/Send")
        expect(turnDetection?["eagerness"] == .string("auto"), "Realtime semantic VAD should use the default medium eagerness so it does not cut user turns too aggressively")
        expect(turnDetection?["interrupt_response"] == .bool(true), "Realtime semantic VAD should let user speech interrupt assistant responses")
        expect(turnDetection?["create_response"] == .bool(true), "Realtime semantic VAD should create assistant responses automatically after user speech")
        expect(
            input["transcription"]?.objectValue?["model"] == .string("gpt-realtime-whisper"),
            "Realtime session should request input transcription so captured user audio is visible in logs"
        )
    }

    private static func realtimeInstructionsConfigurePreambles() {
        guard let event = RealtimeSessionFactory.sessionUpdateEvent().objectValue,
              let session = event["session"]?.objectValue,
              let instructions = session["instructions"]?.stringValue
        else {
            expect(false, "session update should include prompt instructions")
            return
        }

        expect(instructions.contains("# Preamble Policy"), "Realtime prompt should explicitly configure preamble behavior")
        expect(instructions.contains("Skip preambles by default"), "preamble policy should avoid talkative startup behavior")
        expect(instructions.contains("Skip preambles for quick answers"), "preamble policy should define when to skip preambles")
        expect(instructions.contains("Be reactive, not persistent"), "voice behavior should prevent sticky check-in behavior")
        expect(instructions.contains("Do not end replies with \"anything else?\""), "voice behavior should ban persistent follow-up prompts")
        expect(instructions.contains("Do not reveal private reasoning"), "preambles should not expose hidden reasoning")
        expect(instructions.contains("If the advocate says stop, pause, hold on, wait, enough, or never mind"), "voice behavior should define stop-word handling")
    }

    private static func realtimeInstructionsExposeProfileNavigation() {
        guard let event = RealtimeSessionFactory.sessionUpdateEvent().objectValue,
              let session = event["session"]?.objectValue,
              let instructions = session["instructions"]?.stringValue
        else {
            expect(false, "session update should include prompt instructions")
            return
        }

        expect(instructions.contains("select_routed_call"), "Realtime prompt should route profile switching to the navigation tool")
        expect(instructions.contains("Do not ask for a member number just to navigate"), "profile switching should not require reciting member numbers")
        expect(instructions.contains("Profile switching is a quick action"), "profile switching should be treated as a fast voice command")
    }

    private static func realtimeStartupDoesNotCreateAssistantTurn() {
        let factorySource = readRepositoryFile("Sources/BenefitVoiceNavigatorCore/Services/RealtimeSessionFactory.swift")
        let storeSource = readRepositoryFile("Sources/BenefitVoiceNavigatorCore/Stores/NavigatorStore.swift")

        expect(!factorySource.contains("liveVoiceStartupEvents"), "Realtime startup should not create an automatic assistant greeting")
        expect(!storeSource.contains("liveVoiceStartupEvents"), "Realtime connection should start listening without sending startup response.create")
        expect(storeSource.contains("Listening for your first command"), "Realtime connection transcript should explain that the first turn comes from user speech")
    }

    private static func realtimeConciseVoiceResponseCreateConfiguresShortAudioTurns() {
        guard let event = RealtimeSessionFactory.conciseVoiceResponseCreateEvent().objectValue,
              let response = event["response"]?.objectValue,
              let instructions = response["instructions"]?.stringValue
        else {
            expect(false, "concise response.create should include response instructions")
            return
        }

        expect(event["type"] == .string("response.create"), "concise voice response should create a Realtime response")
        expect(response["output_modalities"] == .array([.string("audio")]), "concise voice response should request spoken audio")
        expect(instructions.contains("two to six words"), "per-response instructions should keep client-created turns terse")
        expect(instructions.contains("confirm the result and stop"), "per-response instructions should make quick navigation confirmations brief")
        expect(instructions.contains("Do not add filler"), "per-response instructions should suppress filler in live conversation")
        expect(instructions.contains("extra next-step suggestions"), "per-response instructions should suppress persistent suggestions")
        expect(instructions.contains("should_speak"), "per-response instructions should respect silent tool outputs")
    }

    @MainActor
    private static func realtimeNavigationToolOutputsStaySilent() {
        let store = NavigatorStore()

        let section = store.executeTool(name: NavigatorToolName.openBenefitSection.rawValue, arguments: [
            "section": .string(BenefitSection.coverage.rawValue)
        ])
        expect(section.ok, "open_benefit_section should succeed for visible section changes")
        expect(section.data["should_speak"]?.boolValue == false, "open_benefit_section should be a silent UI action")

        let scroll = store.executeTool(name: NavigatorToolName.navigateApp.rawValue, arguments: [
            "target": .string(AppNavigationTarget.guidance.rawValue)
        ])
        expect(scroll.ok, "navigate_app should succeed for visible scroll destinations")
        expect(scroll.data["should_speak"]?.boolValue == false, "navigate_app should be a silent UI action")
    }

    private static func realtimeStoreKeepsMicLiveDuringAssistantSpeech() {
        let source = readRepositoryFile("Sources/BenefitVoiceNavigatorCore/Stores/NavigatorStore.swift")
        let micStart = source.range(of: "try await startRealtimeTurnAudioSend(client: client)")?.lowerBound
        let audioStart = source.range(of: "try audioPlayer.start()")?.lowerBound
        let listeningLog = source.range(of: "No startup response is created")?.lowerBound

        expect(
            micStart != nil && listeningLog != nil && micStart! < listeningLog!,
            "Realtime mic capture should start before the app reports the session ready for first user speech"
        )
        expect(
            micStart != nil && audioStart != nil && micStart! < audioStart!,
            "Realtime should configure the shared voice-processing capture path before starting assistant playback"
        )
        expect(
            !source.contains("pauseRealtimeMicForAssistant"),
            "Realtime response.created handling should not pause microphone capture during assistant speech"
        )
        expect(
            source.contains("Assistant audio active") &&
            source.contains("voice-processed mic remains live so barge-in can cancel and truncate playback") &&
            source.contains("normal mic uplink is gated"),
            "response.created should describe whether mic uplink is duplex or echo-protected during assistant speech"
        )
        expect(
            source.contains("RealtimeEventParser.isInputSpeechStarted(message)") &&
            source.contains("Assistant audio is still playing; stopping playback for barge-in") &&
            source.contains("await handleRealtimeInputSpeechStarted(client: client)"),
            "Realtime speech_started should stop assistant playback and truncate unplayed audio during barge-in"
        )
        if let responseStarted = source.range(of: "if RealtimeEventParser.isResponseStarted(message)"),
           let responseDone = source.range(of: "if RealtimeEventParser.isResponseDone(message)") {
            let responseStartedBlock = source[responseStarted.lowerBound..<responseDone.lowerBound]
            expect(
                !responseStartedBlock.contains("setAssistantOutputActive(true)"),
                "response.created should not close normal mic uplink before assistant audio actually starts"
            )
        } else {
            expect(false, "Realtime response lifecycle handling should be present")
        }
        if let audioOutput = source.range(of: "if let audio = RealtimeEventParser.outputAudioChunk(from: message)"),
           let audioDone = source.range(of: "if RealtimeEventParser.isOutputAudioDone(message)") {
            let audioOutputBlock = source[audioOutput.lowerBound..<audioDone.lowerBound]
            expect(
                audioOutputBlock.contains("setAssistantOutputActive(true)"),
                "normal mic uplink should close only when assistant output audio is actually streaming"
            )
        } else {
            expect(false, "Realtime output audio handling should be present")
        }
        expect(!source.contains("ignoring barge-in"), "Realtime should not locally suppress user interruption while the assistant is speaking")
        expect(
            !source.contains("openForLocalBargeInIfNeeded") &&
            !source.contains("handleLocalRealtimeBargeIn") &&
            !source.contains("shouldCancelResponse"),
            "normal mic fallback should not use amplitude-only local barge-in because speaker echo can cancel assistant playback"
        )
        expect(
            source.contains("handleRealtimeAudioSendFailure(error)") &&
            source.contains("Realtime audio send failed"),
            "Realtime mic send task failures should surface in the app instead of leaving the UI stuck in Listening"
        )
        expect(
            source.contains("flushPendingOutputAudio()") &&
            source.contains("Realtime audio output complete"),
            "Realtime output audio should flush buffered PCM when output_audio.done arrives"
        )
        expect(
            source.contains("shouldCreateSpokenFollowUp") &&
            source.contains("scheduleRealtimeToolResponseCreate(client: client)"),
            "Realtime tool outputs should schedule spoken follow-ups only when the tool output asks for speech"
        )
        expect(
            source.contains("conversation_already_has_active_response") &&
            source.contains("Realtime response deferred"),
            "Realtime active-response backpressure should be handled as retryable instead of failing the voice session"
        )
        expect(
            source.contains("AppNavigationRequest") &&
            source.contains("appNavigationRequest = AppNavigationRequest"),
            "Realtime navigation tools should publish visible app scroll requests"
        )
        expect(
            !source.contains("restartRealtimeMicCaptureWithoutVoiceProcessing()") &&
            !source.contains("Mic capture fallback"),
            "Realtime should not abandon voice processing just because the user has not spoken yet"
        )
        expect(
            !source.contains("voiceProcessingSilentFallbackChunkThreshold"),
            "Realtime should not use an initial digital-silence threshold that disables duplex interruption"
        )
        let voiceProcessingPreflight = source.range(of: "verifyRealtimeMicrophoneCapture(useVoiceProcessing: true)")?.lowerBound
        let normalPreflight = source.range(of: "verifyRealtimeMicrophoneCapture(useVoiceProcessing: false)")?.lowerBound
        expect(
            normalPreflight != nil && voiceProcessingPreflight != nil && voiceProcessingPreflight! < normalPreflight!,
            "Realtime mic preflight should prefer voice processing first so echo cancellation can support duplex interruption"
        )
        expect(
            source.contains("Mic voice processing unavailable") &&
            source.contains("Voice processing preflight failed"),
            "Realtime mic preflight should fall back to normal capture only when enabling voice processing fails"
        )
    }

    private static func realtimeAudioBridgeUsesSharedVoiceProcessingEngine() {
        let bridgeSource = readRepositoryFile("Sources/BenefitVoiceNavigatorCore/Services/RealtimeAudioBridge.swift")
        let storeSource = readRepositoryFile("Sources/BenefitVoiceNavigatorCore/Stores/NavigatorStore.swift")

        expect(
            bridgeSource.contains("public init(engine: AVAudioEngine = AVAudioEngine())"),
            "Realtime microphone and player should accept an injected engine for one full-duplex audio path"
        )
        expect(
            storeSource.contains("private let realtimeAudioEngine = AVAudioEngine()") &&
            storeSource.contains("RealtimeMicrophoneStreamer(engine: realtimeAudioEngine)") &&
            storeSource.contains("RealtimeAudioPlayer(engine: realtimeAudioEngine)"),
            "NavigatorStore should share one AVAudioEngine between microphone capture and assistant playback"
        )
        expect(
            bridgeSource.contains("try engine.outputNode.setVoiceProcessingEnabled(enabled)") &&
            !bridgeSource.contains("setVoiceProcessingEnabled(false)"),
            "Assistant playback should use the same voice-processing output path instead of disabling it"
        )
        expect(
            !bridgeSource.contains("try? inputNode.setVoiceProcessingEnabled(useVoiceProcessing)"),
            "Realtime mic capture should not silently ignore failures when enabling voice processing"
        )
        expect(
            storeSource.contains("try audioPlayer.setVoiceProcessingEnabled(realtimeMicrophoneVoiceProcessingEnabled)"),
            "Realtime startup should configure output voice processing to match the selected mic mode before capture starts"
        )
    }

    private static func realtimeStoreAuditsTurnLatency() {
        let source = readRepositoryFile("Sources/BenefitVoiceNavigatorCore/Stores/NavigatorStore.swift")

        expect(source.contains("VAD commit latency"), "Realtime runtime should audit VAD commit latency in the app")
        expect(source.contains("First output latency"), "Realtime runtime should audit first model output latency in the app")
        expect(source.contains("Barge-in detection latency"), "Realtime runtime should audit how quickly user speech interrupts assistant output")
        expect(source.contains("warningThreshold: 500"), "VAD commit latency audit should include a concrete threshold")
        expect(source.contains("warningThreshold: 1_500"), "first output latency audit should include a concrete threshold")
        expect(source.contains("resetRealtimeTurnTiming()"), "Realtime timing state should be reset between turns and sessions")
    }

    private static func realtimeVoiceCatalogListsSupportedBuiltInVoices() {
        let expectedVoices = ["alloy", "ash", "ballad", "coral", "echo", "sage", "shimmer", "verse", "marin", "cedar"]
        expect(RealtimeVoice.allCases.map(\.id) == expectedVoices, "voice catalog should match the supported Realtime built-in voices")
    }

    @MainActor
    private static func realtimeStoreSelectionFeedsReadinessAndSessionPayload() {
        let store = NavigatorStore()
        store.selectedRealtimeVoice = .shimmer

        let checks = Dictionary(uniqueKeysWithValues: store.voiceReadinessChecks.map { ($0.id, $0) })
        expect(checks["model"]?.detail == "\(RealtimeSessionFactory.modelID), voice shimmer", "voice readiness should show the selected voice")

        guard let event = store.realtimeSessionUpdateEvent().objectValue,
              let session = event["session"]?.objectValue,
              let audio = session["audio"]?.objectValue,
              let output = audio["output"]?.objectValue,
              let instructions = session["instructions"]?.stringValue
        else {
            expect(false, "store should build a complete session update event")
            return
        }

        expect(output["voice"] == .string("shimmer"), "store session update should use the selected voice")
        expect(instructions.contains("# Current Benefits Navigator Context"), "store session update should include current navigator context")
        expect(instructions.contains("Maria Alvarez"), "store session update should include the selected member display name")
        expect(instructions.contains("Jordan Brooks"), "store session update should list available routed profiles for voice navigation")
        expect(instructions.contains("member_jordan"), "store session update should list routed profile ids for tool use")
        expect(instructions.contains("HCSC-782-441-009"), "store session update should include the selected member number")
        expect(instructions.contains("73721"), "store session update should include the selected procedure code")
    }

    @MainActor
    private static func realtimeVoiceSelectionLockFollowsSessionState() {
        let store = NavigatorStore()

        expect(store.canChangeRealtimeVoice, "voice selection should start editable")

        store.voiceStatus = .connecting
        expect(!store.canChangeRealtimeVoice, "voice selection should lock while connecting")

        store.voiceStatus = .live
        expect(!store.canChangeRealtimeVoice, "voice selection should lock during live sessions")

        store.voiceStatus = .failed("Synthetic failure")
        expect(store.canChangeRealtimeVoice, "voice selection should unlock after failure")

        store.voiceStatus = .mock
        expect(store.canChangeRealtimeVoice, "voice selection should remain editable in mock mode")
    }

    private static func realtimeParserExtractsFunctionCalls() {
        let raw = """
        {
          "type": "response.done",
          "response": {
            "output": [
              {
                "type": "function_call",
                "name": "lookup_coverage",
                "call_id": "call_123",
                "arguments": "{\\"procedure_code\\":\\"73721\\"}"
              }
            ]
          }
        }
        """

        let calls = RealtimeEventParser.functionCalls(from: raw)
        expect(calls.count == 1, "parser should find one function call")
        expect(calls.first?.name == "lookup_coverage", "parser should keep function name")
        expect(calls.first?.callID == "call_123", "parser should keep call id")
        expect(calls.first?.arguments["procedure_code"]?.stringValue == "73721", "parser should decode arguments")
    }

    private static func realtimeParserExtractsErrorMessages() {
        let raw = """
        {
          "type": "error",
          "error": {
            "code": "invalid_api_key",
            "message": "Incorrect API key provided."
          }
        }
        """

        expect(
            RealtimeEventParser.errorMessage(from: raw) == "Incorrect API key provided. (invalid_api_key)",
            "parser should include realtime error message and code"
        )
        expect(
            RealtimeEventParser.errorCode(from: raw) == "invalid_api_key",
            "parser should expose realtime error codes for lifecycle-specific handling"
        )
    }

    private static func realtimeParserExtractsOutputAudioChunkMetadata() {
        let audioData = Data([0x01, 0x02, 0x03, 0x04])
        let raw = """
        {
          "type": "response.output_audio.delta",
          "response_id": "resp_123",
          "item_id": "item_456",
          "output_index": 0,
          "content_index": 0,
          "delta": "\(audioData.base64EncodedString())"
        }
        """

        let chunk = RealtimeEventParser.outputAudioChunk(from: raw)
        expect(chunk?.itemID == "item_456", "audio delta parser should preserve assistant item id for truncation")
        expect(chunk?.contentIndex == 0, "audio delta parser should preserve content index for truncation")
        expect(chunk?.data == audioData, "audio delta parser should decode PCM payload")
    }

    private static func realtimeParserRejectsOutOfRangeAudioChunkMetadata() {
        let raw = """
        {
          "type": "response.output_audio.delta",
          "item_id": "item_456",
          "content_index": 1e100,
          "delta": "AQIDBA=="
        }
        """

        expect(
            RealtimeEventParser.outputAudioChunk(from: raw) == nil,
            "audio delta parser should reject out-of-range content index without trapping"
        )
    }

    private static func realtimeParserExtractsInputAudioTranscript() {
        let raw = """
        {
          "type": "conversation.item.input_audio_transcription.completed",
          "item_id": "item_user",
          "content_index": 0,
          "transcript": "Check MRI coverage for Jordan Lee."
        }
        """

        expect(
            RealtimeEventParser.inputAudioTranscript(from: raw) == "Check MRI coverage for Jordan Lee.",
            "parser should extract committed user audio transcription when Realtime emits it"
        )
    }

    private static func realtimeParserDetectsInputSpeechStart() {
        let raw = """
        {
          "type": "input_audio_buffer.speech_started",
          "audio_start_ms": 128,
          "item_id": "item_user"
        }
        """

        expect(RealtimeEventParser.isInputSpeechStarted(raw), "speech_started should be detected as an interruption signal")
    }

    private static func realtimeParserDetectsInputSpeechStopAndCommit() {
        let stopped = """
        {
          "type": "input_audio_buffer.speech_stopped",
          "audio_end_ms": 1940,
          "item_id": "item_user"
        }
        """
        let committed = """
        {
          "type": "input_audio_buffer.committed",
          "item_id": "item_user"
        }
        """

        expect(RealtimeEventParser.isInputSpeechStopped(stopped), "speech_stopped should be detected so the UI can show that Realtime heard the user")
        expect(RealtimeEventParser.isInputAudioCommitted(committed), "input_audio_buffer.committed should be detected so the UI can show that audio was sent into a turn")
    }

    private static func realtimeParserDetectsOutputAudioDone() {
        let raw = """
        {
          "type": "response.output_audio.done",
          "response_id": "resp_123",
          "item_id": "item_assistant",
          "output_index": 0,
          "content_index": 0
        }
        """

        expect(RealtimeEventParser.isOutputAudioDone(raw), "output_audio.done should be detected before reopening the mic after playback drains")
    }

    private static func realtimeParserDetectsResponseLifecycle() {
        let created = """
        {
          "type": "response.created",
          "response": {
            "id": "resp_123",
            "status": "in_progress"
          }
        }
        """
        let done = """
        {
          "type": "response.done",
          "response": {
            "id": "resp_123",
            "status": "completed",
            "output": []
          }
        }
        """

        expect(RealtimeEventParser.isResponseStarted(created), "response.created should mark the assistant response as cancellable")
        expect(RealtimeEventParser.isResponseDone(done), "response.done should clear the assistant response active marker")
    }

    private static func realtimeTruncateEventUsesAssistantAudioCursor() {
        let interruption = RealtimeOutputAudioInterruption(
            itemID: "item_assistant",
            contentIndex: 0,
            audioEndMilliseconds: 320
        )

        guard let event = interruption.truncateEvent().objectValue else {
            expect(false, "truncate interruption should produce a JSON object")
            return
        }

        expect(event["type"] == .string("conversation.item.truncate"), "interruptions should truncate unplayed assistant audio")
        expect(event["item_id"] == .string("item_assistant"), "truncate event should target the assistant item id")
        expect(event["content_index"] == .number(0), "truncate event should target content index 0")
        expect(event["audio_end_ms"] == .number(320), "truncate event should report played audio duration")
    }

    private static func realtimeAudioPlaybackTrackerReportsPlayedDurationOnInterrupt() {
        var tracker = RealtimeOutputAudioPlaybackTracker(sampleRate: 24_000)
        let start = Date(timeIntervalSince1970: 1_000)
        let oneSecondPCM16 = Data(count: 24_000 * MemoryLayout<Int16>.size)
        let chunk = RealtimeOutputAudioChunk(itemID: "item_assistant", contentIndex: 0, data: oneSecondPCM16)

        tracker.noteOutputAudioChunk(chunk)
        tracker.markPlaybackStarted(at: start)

        let interruption = tracker.interruption(at: start.addingTimeInterval(0.25))
        expect(interruption?.itemID == "item_assistant", "tracker should keep the current assistant audio item id")
        expect(interruption?.contentIndex == 0, "tracker should keep the current assistant audio content index")
        expect(interruption?.audioEndMilliseconds == 250, "tracker should truncate at played duration, not full queued audio")
        expect(tracker.interruption(at: start.addingTimeInterval(0.50)) == nil, "tracker should reset after reporting an interruption")
    }

    private static func realtimeMicStatsReportEarlyDigitalSilenceForFallback() {
        let firstSilent = RealtimeMicrophoneChunkStats(
            chunkIndex: 1,
            byteCount: 4_440,
            peakLevel: 0,
            rmsLevel: 0
        )
        expect(firstSilent.isDigitalSilence, "zero-level mic stats should be classified as digital silence")
        expect(firstSilent.shouldReportForDiagnostics, "first silent chunk should be reported to the store")

        let tenthSilent = RealtimeMicrophoneChunkStats(
            chunkIndex: 10,
            byteCount: 4_440,
            peakLevel: 0,
            rmsLevel: 0
        )
        expect(tenthSilent.shouldReportForDiagnostics, "early silent chunks should be reported so fallback can happen quickly")

        let ordinarySilent = RealtimeMicrophoneChunkStats(
            chunkIndex: 11,
            byteCount: 4_440,
            peakLevel: 0,
            rmsLevel: 0
        )
        expect(!ordinarySilent.shouldReportForDiagnostics, "ordinary silent chunks should not spam diagnostics after the early fallback window")

        let periodicSilent = RealtimeMicrophoneChunkStats(
            chunkIndex: 25,
            byteCount: 4_440,
            peakLevel: 0,
            rmsLevel: 0
        )
        expect(periodicSilent.shouldReportForDiagnostics, "periodic silent chunks should still refresh diagnostics")
    }

    private static func realtimeMicUplinkPolicySuppressesNormalCaptureDuringAssistantOutput() {
        expect(
            RealtimeMicUplinkPolicy(
                voiceProcessingEnabled: true,
                assistantOutputActive: true
            ).shouldSendMicChunk,
            "voice-processed capture should keep duplex mic uplink active during assistant audio"
        )
        expect(
            !RealtimeMicUplinkPolicy(
                voiceProcessingEnabled: false,
                assistantOutputActive: true
            ).shouldSendMicChunk,
            "normal capture should suppress mic uplink during assistant audio so speaker echo cannot cancel the response"
        )
        expect(
            RealtimeMicUplinkPolicy(
                voiceProcessingEnabled: false,
                assistantOutputActive: false
            ).shouldSendMicChunk,
            "normal capture should send mic audio again once assistant playback has drained"
        )
    }

    private static func realtimeNormalCaptureDoesNotExposeAmplitudeBargeIn() {
        let gate = RealtimeMicUplinkGate()
        gate.setVoiceProcessingEnabled(false)
        gate.setAssistantOutputActive(true)
        expect(!gate.shouldSendMicChunk(), "normal capture gate should start closed during assistant playback")
        expect(
            !readRepositoryFile("Sources/BenefitVoiceNavigatorCore/Services/RealtimeAudioBridge.swift").contains("openForLocalBargeInIfNeeded"),
            "normal capture should not expose an amplitude-only API that reopens the mic gate during assistant playback"
        )
        expect(!gate.shouldSendMicChunk(), "mic gate should stay closed until assistant playback drains")
    }

    private static func realtimeAudioSendPipelinePreservesMicChunkOrder() async {
        let pipeline = RealtimeAudioSendPipeline(bufferingNewest: 3)
        let chunks = [Data([0x01]), Data([0x02]), Data([0x03])]

        chunks.forEach { pipeline.enqueue($0) }
        pipeline.finish()

        var received: [Data] = []
        for await chunk in pipeline.chunks {
            received.append(chunk)
        }

        expect(received == chunks, "mic audio send pipeline should preserve FIFO chunk order")
    }

    private static func realtimeAudioSendPipelineBoundsBacklogToNewestChunks() async {
        let pipeline = RealtimeAudioSendPipeline(bufferingNewest: 2)

        pipeline.enqueue(Data([0x01]))
        pipeline.enqueue(Data([0x02]))
        pipeline.enqueue(Data([0x03]))
        pipeline.finish()

        var received: [Data] = []
        for await chunk in pipeline.chunks {
            received.append(chunk)
        }

        expect(received == [Data([0x02]), Data([0x03])], "mic audio send pipeline should drop stale chunks when the WebSocket sender falls behind")
    }

    private static func speechFormatterReadsIdentifiersConservatively() {
        expect(SpeechFormatter.readDigits("HCSC-782") == "H C S C dash 7 8 2", "speech formatter should spell identifiers conservatively")
        expect(SpeechFormatter.compactIdentifier(" hcsc 782 ") == "HCSC782", "identifier formatter should compact whitespace")
    }

    @MainActor
    private static func routedCallTriageSurfacesScenarioPosture() {
        let store = NavigatorStore()
        let triageByMember = Dictionary(uniqueKeysWithValues: store.members.map { ($0.id, store.routedCallTriage(for: $0)) })

        expect(triageByMember["member_maria"]?.serviceCode == "73721", "Maria sidebar triage should show knee MRI CPT")
        expect(triageByMember["member_maria"]?.coverageStatus == .conditional, "Maria sidebar triage should show conditional posture")
        expect(triageByMember["member_jordan"]?.serviceCode == "95810", "Jordan sidebar triage should show sleep study CPT")
        expect(triageByMember["member_jordan"]?.coverageStatus == .conditional, "Jordan sidebar triage should show conditional posture")
        expect(triageByMember["member_devon"]?.serviceCode == "81479", "Devon sidebar triage should show genetic panel CPT")
        expect(triageByMember["member_devon"]?.coverageStatus == .excluded, "Devon sidebar triage should flag excluded posture")
        expect(triageByMember["member_devon"]?.serviceName.contains("molecular pathology") == true, "Devon sidebar triage should keep procedure name context")
    }

    @MainActor
    private static func routedCallSelectionLoadsScenarioProcedure() {
        let store = NavigatorStore()

        store.selectMember("member_jordan")
        expect(store.selectedMember?.id == "member_jordan", "Jordan routed call should become selected")
        expect(store.selectedProcedure?.code == "95810", "Jordan routed call should load the sleep study procedure")
        expect(store.coverageResult == nil, "routed call selection should clear stale coverage")

        store.selectMember("member_devon")
        expect(store.selectedMember?.id == "member_devon", "Devon routed call should become selected")
        expect(store.selectedProcedure?.code == "81479", "Devon routed call should load the genetic panel procedure")
    }

    @MainActor
    private static func routedProcedureRestoreRecoversFromExploratorySelection() {
        let store = NavigatorStore()

        store.selectMember("member_devon")
        expect(store.routedProcedureCode == "81479", "Devon routed procedure should be genetic panel CPT")
        expect(store.selectedProcedureMatchesRoutedCall, "routed procedure should start matched after routed call selection")

        store.selectProcedure("97161")
        store.searchText = "physical"
        store.callNoteDraft = "stale draft"
        _ = store.appendConfirmedCallNote()

        expect(!store.selectedProcedureMatchesRoutedCall, "exploratory procedure selection should drift from the routed CPT")
        let restored = store.restoreRoutedProcedure()

        expect(restored, "restore should report that it recovered the routed procedure")
        expect(store.selectedProcedure?.code == "81479", "restore should return to the routed CPT")
        expect(store.selectedProcedureMatchesRoutedCall, "restored procedure should match the routed call")
        expect(store.searchText.isEmpty, "restore should clear exploratory search text")
        expect(store.coverageResult == nil, "restore should clear stale coverage")
        expect(store.callNoteDraft.isEmpty, "restore should clear stale draft note")
        expect(store.appendedCallNotes.isEmpty, "restore should clear stale appended notes")
        expect(store.transcript.count == 1, "restore should reset the voice console context")
        expect(store.transcript.first?.text.contains("Devon Chen's CPT 81479") == true, "restore voice prompt should name the routed CPT")
        expect(store.auditEvents.first?.title == "Routed service restored", "restore should leave a clear audit event")
        expect(!store.restoreRoutedProcedure(), "restore should be a no-op once the routed CPT is already selected")
    }

    @MainActor
    private static func procedureSearchQueryStateSupportsRecovery() {
        let store = NavigatorStore()

        expect(!store.hasProcedureSearchQuery, "empty procedure search should not count as an active query")
        expect(store.filteredProcedures.count == SampleData.procedures.count, "empty search should show all procedures")

        store.searchText = "   "
        expect(!store.hasProcedureSearchQuery, "whitespace-only search should not count as active")

        store.searchText = "bloodwork"
        expect(store.hasProcedureSearchQuery, "non-empty procedure search should count as active")
        expect(store.filteredProcedures.isEmpty, "unmatched caller phrase should produce zero procedure results")

        store.clearProcedureSearch()

        expect(store.searchText.isEmpty, "clear procedure search should reset query text")
        expect(!store.hasProcedureSearchQuery, "clear procedure search should remove active query state")
        expect(store.filteredProcedures.count == SampleData.procedures.count, "clear procedure search should restore the full result set")
        expect(store.selectedProcedure?.code == "73721", "clear procedure search should not disturb the selected routed CPT")
    }

    @MainActor
    private static func routedCallNavigationCyclesScenarioQueue() {
        let store = NavigatorStore()

        store.callNoteDraft = "stale note"
        _ = store.appendConfirmedCallNote()
        store.selectNextRoutedCall()
        expect(store.selectedMember?.id == "member_jordan", "next routed call should advance from Maria to Jordan")
        expect(store.selectedProcedure?.code == "95810", "next routed call should load Jordan's sleep study scenario")
        expect(store.coverageResult == nil, "next routed call should clear stale coverage")
        expect(store.callNoteDraft.isEmpty, "next routed call should clear stale note draft")
        expect(store.appendedCallNotes.isEmpty, "next routed call should clear stale appended note")

        store.selectNextRoutedCall()
        expect(store.selectedMember?.id == "member_devon", "next routed call should advance from Jordan to Devon")
        expect(store.selectedProcedure?.code == "81479", "Devon routed call should load genetic panel scenario")

        store.selectNextRoutedCall()
        expect(store.selectedMember?.id == "member_maria", "next routed call should wrap from Devon to Maria")

        store.selectPreviousRoutedCall()
        expect(store.selectedMember?.id == "member_devon", "previous routed call should wrap from Maria to Devon")
    }

    @MainActor
    private static func realtimeToolSelectsRoutedCallByNameAndDirection() {
        let store = NavigatorStore()
        store.callNoteDraft = "stale note"
        _ = store.appendConfirmedCallNote()

        let jordan = store.executeTool(name: NavigatorToolName.selectRoutedCall.rawValue, arguments: [
            "member_query": .string("Jordan")
        ])
        expect(jordan.ok, "voice navigation should select a routed profile by first name")
        expect(store.selectedMember?.id == "member_jordan", "Jordan voice navigation should switch the visible profile")
        expect(store.selectedProcedure?.code == "95810", "Jordan voice navigation should load the routed sleep study CPT")
        expect(store.callNoteDraft.isEmpty, "voice navigation should clear stale drafts")
        expect(store.appendedCallNotes.isEmpty, "voice navigation should clear stale appended notes")
        expect(jordan.data["member_id"] == .string("member_jordan"), "voice navigation output should return selected member id")
        expect(jordan.data["procedure_code"] == .string("95810"), "voice navigation output should return selected routed CPT")

        let next = store.executeTool(name: NavigatorToolName.selectRoutedCall.rawValue, arguments: [
            "direction": .string("next")
        ])
        expect(next.ok, "voice navigation should support next routed profile")
        expect(store.selectedMember?.id == "member_devon", "next voice navigation should advance from Jordan to Devon")
        expect(store.selectedProcedure?.code == "81479", "next voice navigation should load Devon's genetic panel CPT")

        let unknown = store.executeTool(name: NavigatorToolName.selectRoutedCall.rawValue, arguments: [
            "member_query": .string("Unknown Person")
        ])
        expect(!unknown.ok, "unknown voice profile selection should be blocked")
        expect(unknown.responseText.contains("Available profiles"), "blocked profile selection should list available routed profiles")
    }

    @MainActor
    private static func routedCallQueueContextTracksCurrentAndNextCall() {
        let store = NavigatorStore()

        expect(store.selectedRoutedCallIndex == 0, "initial queue index should point to the first routed call")
        expect(store.routedCallQueuePosition == "1 of 3", "initial queue position should be advocate-readable")
        expect(store.routedCallQueueHeaderSummary == "1 of 3 · 3 open", "header queue summary should include position and open count")
        expect(store.routedCallQueueProgressSummary == "3 open · 0 closed", "initial queue progress should expose open and closed counts")
        expect(store.routedCallQueueProgressItems.map(\.position) == [1, 2, 3], "queue progress rail should preserve routed-call order")
        expect(store.routedCallQueueProgressItems.first?.isSelected == true, "queue progress rail should mark the selected call")
        expect(store.currentRoutedCallSummaryTitle == "Current", "initial current chip title should present the selected open call")
        expect(store.currentRoutedCallSummaryIcon == "person.crop.circle", "initial current chip should use the active member icon")
        expect(store.currentRoutedCallSummary == "Maria Alvarez · CPT 73721 · Conditional", "current queue summary should include member, CPT, and posture")
        expect(store.nextRoutedMember?.id == "member_jordan", "initial next call should be Jordan")
        expect(store.nextRoutedCallSummary == "Jordan Brooks · CPT 95810 · Conditional", "next queue summary should include Jordan's CPT and posture")

        store.selectNextRoutedCall()
        expect(store.routedCallQueuePosition == "2 of 3", "queue position should advance with next routed call")
        expect(store.routedCallQueueHeaderSummary == "2 of 3 · 3 open", "header queue summary should follow selected routed call")
        expect(store.routedCallQueueProgressItems[1].isSelected, "queue progress rail should move selected state to Jordan")
        expect(store.currentRoutedCallSummary == "Jordan Brooks · CPT 95810 · Conditional", "current summary should follow selected routed call")
        expect(store.nextRoutedCallSummary == "Devon Chen · CPT 81479 · Excluded", "next summary should flag Devon's excluded posture")

        store.selectNextRoutedCall()
        expect(store.routedCallQueuePosition == "3 of 3", "queue position should identify final visible queued call")
        expect(store.routedCallQueueHeaderSummary == "3 of 3 · 3 open", "header queue summary should identify final visible queued call")
        expect(store.nextRoutedCallSummary == "Maria Alvarez · CPT 73721 · Conditional", "next summary should wrap back to Maria")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])
        _ = store.queueRecommendedEscalation()
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        _ = store.appendConfirmedCallNote()
        expect(store.caseActionDetail.contains("Next: Maria Alvarez · CPT 73721"), "completed final case should name the wrapped next call")
        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "completed final case should expose packet before closed summary")
            return
        }
        store.markWrapUpPacketCopied(packet)
        expect(store.currentRoutedCallSummaryTitle == "Closed Case", "closed selected call should stop presenting as the active current call")
        expect(store.currentRoutedCallSummaryIcon == "checkmark.circle.fill", "closed selected call should use a completed icon")
        expect(store.currentRoutedCallSummary == "Devon Chen · CPT 81479 · Closed", "closed current summary should show closure instead of the old coverage posture")
    }

    @MainActor
    private static func routedCallProgressSelectionOpensRoutedCases() {
        let store = NavigatorStore()

        let progressItems = store.routedCallQueueProgressItems
        expect(progressItems.count == 3, "progress rail should expose all routed calls")
        expect(store.selectRoutedCallProgressItem(progressItems[1].id), "progress rail should select Jordan")
        expect(store.selectedMember?.id == "member_jordan", "progress rail selection should open Jordan")
        expect(store.selectedProcedure?.code == "95810", "progress rail selection should load Jordan's routed service")
        expect(store.routedCallQueueProgressItems[1].isSelected, "progress rail should mark Jordan selected")
        expect(!store.selectRoutedCallProgressItem("missing_member"), "unknown progress rail selection should be ignored")
        expect(store.selectedMember?.id == "member_jordan", "unknown progress rail selection should preserve the current call")

        store.selectMember("member_maria")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        _ = store.appendConfirmedCallNote()

        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "completed Maria case should expose a packet before progress rail closeout")
            return
        }

        store.markWrapUpPacketCopied(packet)
        expect(store.routedCallQueueProgressItems[0].isClosed, "closed Maria should be reflected in the progress rail")
        store.selectMember("member_devon")

        expect(store.selectRoutedCallProgressItem("member_maria"), "progress rail should reopen a closed case for review")
        expect(store.selectedMember?.id == "member_maria", "closed progress rail selection should select Maria")
        expect(store.caseMilestone == .closed, "closed progress rail selection should restore the closed case milestone")
        expect(store.coverageResult?.status == .conditional, "closed progress rail selection should restore sourced coverage")
        expect(store.auditEvents.first?.title == "Closed routed call selected", "closed progress rail selection should be explicit in audit")
    }

    @MainActor
    private static func routedCallQueueBadgesTrackClosedCases() {
        let store = NavigatorStore()
        let maria = SampleData.members[0]

        var badge = store.routedCallQueueBadge(for: maria)
        expect(badge.title == "Conditional", "initial Maria queue badge should show triage posture")
        expect(!badge.isClosed, "initial Maria queue badge should not be closed")
        expect(store.openRoutedCallCount == 3, "initial open routed-call count should include the full queue")
        expect(store.closedRoutedCallCount == 0, "initial closed routed-call count should be zero")
        expect(store.routedCallQueueProgressSummary == "3 open · 0 closed", "initial queue progress should show all routed calls open")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        _ = store.appendConfirmedCallNote()

        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "completed Maria case should expose a wrap-up packet")
            return
        }

        store.markWrapUpPacketCopied(packet)
        badge = store.routedCallQueueBadge(for: maria)
        expect(badge.title == "Closed", "copied packet should mark the routed call closed")
        expect(badge.isClosed, "closed queue badge should expose closed state")
        expect(store.isRoutedCallClosed(maria), "store should remember Maria as closed after packet copy")
        expect(store.openRoutedCallCount == 2, "closed routed call should reduce open queue count")
        expect(store.closedRoutedCallCount == 1, "closed routed call should increase closed queue count")
        expect(store.routedCallQueueHeaderSummary == "1 of 3 · 2 open", "header queue summary should keep position and reflect remaining open calls")
        expect(store.routedCallQueueProgressSummary == "2 open · 1 closed", "queue progress should show remaining open and closed calls")
        expect(store.routedCallQueueProgressItems.first?.isClosed == true, "queue progress rail should mark Maria closed")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        badge = store.routedCallQueueBadge(for: maria)
        expect(badge.title == "Conditional", "fresh coverage lookup should reopen the routed call badge")
        expect(!store.isRoutedCallClosed(maria), "fresh coverage lookup should clear stale closure state")
        expect(store.routedCallQueueProgressSummary == "3 open · 0 closed", "fresh coverage lookup should restore Maria to the open queue")

        store.markWrapUpPacketCopied("stale packet")
        expect(!store.isRoutedCallClosed(maria), "invalid packet copy should not close the routed call")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        _ = store.appendConfirmedCallNote()
        guard let reopenedPacket = store.wrapUpPacketForCopy else {
            expect(false, "reopened Maria case should expose a second wrap-up packet")
            return
        }
        store.markWrapUpPacketCopied(reopenedPacket)
        expect(store.isRoutedCallClosed(maria), "second valid packet copy should close the routed call again")
        expect(store.routedCallQueueProgressSummary == "2 open · 1 closed", "second valid packet copy should restore closed progress state")

        store.selectMember("member_devon")
        expect(store.nextRoutedMember?.id == "member_jordan", "next routed member should skip closed Maria when open calls remain")
        store.selectNextRoutedCall()
        expect(store.selectedMember?.id == "member_jordan", "next routed call should advance to the next open call instead of reopening closed Maria")
        expect(store.isRoutedCallClosed(maria), "skipping a closed call should preserve its closed state")

        store.selectNextRoutedCall()
        expect(store.isRoutedCallClosed(maria), "advancing to the next call should preserve prior closed queue state")
        store.selectMember(maria.id)
        expect(store.isRoutedCallClosed(maria), "selecting a closed routed call should preserve its closed state for review")
        expect(store.caseMilestone == .closed, "selected closed routed call should restore the closed milestone")
        expect(store.coverageResult?.status == .conditional, "selected closed routed call should restore sourced coverage")
        expect(store.talkTrackForCopy?.contains("Case closeout cue") == true, "selected closed routed call should restore closeout script copy")
        expect(store.auditEvents.first?.title == "Closed routed call selected", "closed case review should be explicit in the audit trail")
        expect(store.routedCallQueueProgressSummary == "2 open · 1 closed", "reviewing a closed case should not reopen the queue")

        store.reopenRoutedCall(maria.id)
        expect(!store.isRoutedCallClosed(maria), "explicit reopen should clear the closed state")
        expect(store.auditEvents.first?.title == "Routed call reopened", "explicit reopen should be recorded in the audit trail")
        expect(store.routedCallQueueBadge(for: maria).title == "Conditional", "reopened routed call should return to triage badge")
        expect(store.routedCallQueueProgressSummary == "3 open · 0 closed", "explicit reopen should restore the full open queue")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        _ = store.appendConfirmedCallNote()
        guard let procedureChangePacket = store.wrapUpPacketForCopy else {
            expect(false, "procedure-change reopen path should expose a wrap-up packet")
            return
        }
        store.markWrapUpPacketCopied(procedureChangePacket)
        store.selectProcedure("97161")
        expect(!store.isRoutedCallClosed(maria), "changing procedure on a closed case should reopen the routed call")
        expect(store.auditEvents.first?.title == "Routed call reopened", "procedure change should make reopening explicit")
        expect(store.routedCallQueueProgressSummary == "3 open · 0 closed", "procedure change should restore the selected case to the open queue")

        store.resetDemo()
        expect(!store.isRoutedCallClosed(maria), "reset should clear closed routed call memory")
        expect(store.routedCallQueueProgressSummary == "3 open · 0 closed", "reset should restore queue progress")
    }

    @MainActor
    private static func routedCallSelectionResetsVoiceConsoleContext() async {
        let store = NavigatorStore()
        await store.runDemoScenario()
        expect(store.transcript.contains { $0.text.contains("knee MRI") }, "setup should create the first case transcript")
        expect(store.auditEvents.contains { $0.detail.contains("MRI") || $0.detail.contains("Maria") }, "setup should create first case audit context")

        store.selectMember("member_jordan")

        expect(store.selectedMember?.id == "member_jordan", "Jordan should be selected after routed call change")
        expect(store.coverageResult == nil, "routed call change should clear sourced coverage")
        expect(store.callNoteDraft.isEmpty, "routed call change should clear drafted notes")
        expect(store.transcript.count == 1, "routed call change should reset voice transcript context")
        expect(store.transcript.first?.text.contains("Jordan Brooks") == true, "new voice transcript should name the selected routed call")
        expect(!store.transcript.contains { $0.text.contains("knee MRI") || $0.text.contains("I drafted the call note") }, "new routed call should not show prior case transcript")
        expect(store.auditEvents.count == 1, "routed call change should reset audit context")
        expect(store.auditEvents.first?.title == "Routed call selected", "new audit context should record the routed call selection")
        expect(store.auditEvents.first?.detail.contains("Jordan Brooks") == true, "new audit context should name the selected routed call")

        store.selectProcedure("81479")

        expect(store.transcript.count == 1, "procedure change should reset voice transcript context")
        expect(store.transcript.first?.text.contains("CPT 81479") == true, "procedure change should refresh the visible case prompt")
        expect(store.auditEvents.first?.title == "Procedure selected", "procedure change should reset audit context")
    }

    @MainActor
    private static func benefitsCheckActionLabelsFollowWorkflowState() {
        let store = NavigatorStore()
        expect(store.benefitsCheckActionTitle == "Run Benefits Check", "initial check action should be customer-facing")
        expect(store.benefitsCheckActionIcon == "play.fill", "initial check action should use play icon")

        _ = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-782-441-009")
        ])
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        expect(store.benefitsCheckActionTitle == "Refresh Benefits Check", "loaded coverage should offer refresh")

        store.callNoteDraft = "Synthetic note"
        _ = store.appendConfirmedCallNote()
        expect(store.benefitsCheckActionTitle == "Run Another Check", "appended case should offer another check")
        expect(store.benefitsCheckActionIcon == "arrow.clockwise", "appended case should use refresh icon")
    }

    @MainActor
    private static func primaryCaseActionFollowsWorkflowState() async {
        let store = NavigatorStore()
        expect(store.primaryCaseActionKind == .runBenefitsCheck, "initial primary action should run the benefits check")
        expect(store.primaryCaseActionTitle == "Run Benefits Check", "initial primary action title should be run check")
        expect(store.primaryCaseActionIcon == "play.fill", "initial primary action should use play icon")
        expect(store.primaryCaseActionHelp.contains("Run the selected"), "initial primary action help should describe benefits check")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])

        expect(store.primaryCaseActionKind == .appendNote, "drafted routine case should make append the primary action")
        expect(store.primaryCaseActionTitle == "Append Note", "drafted routine case should label the primary action as append")
        expect(store.primaryCaseActionIcon == "tray.and.arrow.down", "drafted routine case should use append icon")
        expect(store.primaryCaseActionHelp.contains("Append the confirmed"), "drafted routine case should describe append")
        await store.performPrimaryCaseAction()
        expect(!store.appendedCallNotes.isEmpty, "primary append action should save the note")
        expect(store.primaryCaseActionKind == .nextRoutedCall, "appended case should advance the routed call queue")
        expect(store.primaryCaseActionTitle == "Next Routed Call", "appended case should offer the next routed call")
        expect(store.primaryCaseActionIcon == "arrow.right.square", "appended case should use a forward navigation icon")
        expect(store.primaryCaseActionHelp.contains("Copy the final wrap-up packet"), "appended case should explain packet copy blocks queue advancement")
        expect(store.requiresWrapUpPacketCopy, "appended case should require packet copy before queue advancement")
        expect(!store.canAdvanceRoutedCall, "appended case should block routed-call advancement before packet copy")
        expect(!store.canPerformPrimaryCaseAction, "primary next-call action should disable before packet copy")
        await store.performPrimaryCaseAction()
        expect(store.selectedMember?.id == "member_maria", "blocked next-call action should keep Maria selected before packet copy")
        expect(!store.selectNextRoutedCall(), "direct routed-call command should also wait for packet copy")
        expect(store.selectedMember?.id == "member_maria", "blocked direct next-call command should keep Maria selected")
        guard let routinePacket = store.wrapUpPacketForCopy else {
            expect(false, "appended routine case should expose packet before queue advancement")
            return
        }
        store.markWrapUpPacketCopied(routinePacket)
        expect(!store.requiresWrapUpPacketCopy, "copied packet should clear the advancement blocker")
        expect(store.canAdvanceRoutedCall, "copied packet should unlock routed-call advancement")
        expect(store.canPerformPrimaryCaseAction, "copied packet should re-enable the primary next-call action")
        await store.performPrimaryCaseAction()
        expect(store.selectedMember?.id == "member_jordan", "next-call primary action should advance from Maria to Jordan")
        expect(store.selectedProcedure?.code == "95810", "next-call primary action should load Jordan's routed service")
        expect(store.coverageResult == nil, "next-call primary action should clear completed coverage")
        expect(store.appendedCallNotes.isEmpty, "next-call primary action should clear completed note state")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])

        expect(store.primaryCaseActionKind == .queueReview, "excluded case should make review queueing the primary action")
        expect(store.primaryCaseActionTitle == "Queue Review", "excluded case should label the primary action as queue review")
        expect(store.primaryCaseActionIcon == "person.crop.circle.badge.exclamationmark", "excluded case should use review icon")
        expect(store.primaryCaseActionHelp.contains("specialist review"), "excluded case should describe review queueing")
        expect(!store.canAppendCallNote, "excluded case should not allow note append before review is queued")
        let prematureAppend = store.appendConfirmedCallNote()
        expect(!prematureAppend.ok, "excluded case should block premature note append")
        expect(store.appendedCallNotes.isEmpty, "blocked excluded append should not persist the note")
        await store.performPrimaryCaseAction()
        expect(store.queuedEscalationReason != nil, "primary queue action should persist the escalation reason")
        expect(store.primaryCaseActionKind == .appendNote, "queued excluded case should make note append the next primary action")
        expect(store.canAppendCallNote, "queued excluded case should allow note append")

        await store.performPrimaryCaseAction()
        expect(!store.appendedCallNotes.isEmpty, "primary append action should save the queued excluded note")
        expect(store.primaryCaseActionKind == .nextRoutedCall, "finished excluded case should advance the routed queue")
        expect(store.primaryCaseActionTitle == "Next Routed Call", "finished excluded case should offer the next routed call")
        expect(store.requiresWrapUpPacketCopy, "finished excluded case should require packet copy before advancing")
        expect(!store.canPerformPrimaryCaseAction, "finished excluded case should disable next-call action before packet copy")
        await store.performPrimaryCaseAction()
        expect(store.selectedMember?.id == "member_devon", "blocked excluded next-call action should keep Devon selected before packet copy")
        guard let excludedPacket = store.wrapUpPacketForCopy else {
            expect(false, "queued excluded case should expose packet before queue advancement")
            return
        }
        store.markWrapUpPacketCopied(excludedPacket)
        expect(store.canPerformPrimaryCaseAction, "copied excluded packet should unlock next-call action")
        await store.performPrimaryCaseAction()
        expect(store.selectedMember?.id == "member_jordan", "next-call primary action should move from Devon to the next open routed call")
    }

    @MainActor
    private static func navigatorCommandAvailabilityFollowsWorkflowState() {
        let store = NavigatorStore()

        expect(store.canPerformPrimaryCaseAction, "primary command should start enabled")
        expect(store.canRehearsePrimaryVoicePrompt, "voice rehearsal command should start enabled")
        expect(!store.canAppendCallNote, "append command should start disabled")
        expect(!store.canQueueEscalation, "review command should start disabled")
        expect(!store.canCopyEscalationHandoff, "specialist handoff copy command should start disabled")
        expect(!store.canCopyMemberAnswer, "member answer copy command should start disabled")
        expect(!store.canCopyCallNote, "call note copy command should start disabled")
        expect(!store.canCopyTalkTrack, "talk track copy state should start disabled")
        expect(!store.canCopyWrapUpPacket, "packet copy command should start disabled")

        store.isRunningDemo = true
        expect(!store.canPerformPrimaryCaseAction, "primary command should disable while the demo workflow is running")
        store.isRunningDemo = false

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        expect(store.canCopyMemberAnswer, "member answer copy command should enable after coverage lookup")
        expect(store.canCopyTalkTrack, "talk track copy state should enable after coverage lookup")
        expect(!store.canAppendCallNote, "append command should wait for a draft")
        expect(!store.canCopyCallNote, "call note copy command should wait for a draft")
        expect(!store.canCopyEscalationHandoff, "conditional coverage should not enable specialist handoff copy")
        expect(!store.canCopyWrapUpPacket, "packet copy command should wait for note append")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])

        expect(store.canAppendCallNote, "append command should enable for drafted notes")
        expect(store.canCopyCallNote, "call note copy command should enable for drafted notes")
        expect(!store.canCopyWrapUpPacket, "packet copy command should still wait for append")

        _ = store.appendConfirmedCallNote()

        expect(!store.canAppendCallNote, "append command should disable after note writeback")
        expect(store.canCopyCallNote, "call note copy command should still allow copied appended note")
        expect(store.canCopyWrapUpPacket, "packet copy command should enable after wrap-up is complete")
        expect(!store.canAdvanceRoutedCall, "routed-call advancement should wait for packet copy after note writeback")
        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "appended command-availability path should expose packet")
            return
        }
        store.markWrapUpPacketCopied(packet)
        expect(store.canAdvanceRoutedCall, "copied packet should enable routed-call advancement")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])

        expect(store.canQueueEscalation, "excluded coverage should enable review queueing")
        expect(store.canCopyEscalationHandoff, "excluded coverage should enable specialist handoff copy")
        expect(!store.canCopyWrapUpPacket, "excluded packet should stay disabled before review and append")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        expect(!store.canAppendCallNote, "excluded draft should wait for review queueing before append")
        let blockedAppend = store.appendConfirmedCallNote()
        expect(!blockedAppend.ok, "direct append should be blocked while review queueing is pending")
        expect(blockedAppend.responseText.contains("Queue Clinical Review"), "blocked append should tell the advocate to queue review first")
        expect(store.appendedCallNotes.isEmpty, "blocked review-first append should not persist a note")

        _ = store.queueRecommendedEscalation()
        expect(!store.canQueueEscalation, "queued review should disable duplicate review command")
        expect(store.canCopyEscalationHandoff, "queued review should keep specialist handoff copy available")
        expect(store.canAppendCallNote, "queued review should unlock drafted note append")
    }

    @MainActor
    private static func caseActionReceiptTracksWorkflowState() {
        let store = NavigatorStore()

        var receipts = Dictionary(uniqueKeysWithValues: store.caseActionReceiptItems.map { ($0.id, $0) })
        expect(receipts["member"]?.status == .ready, "initial receipt should confirm member context")
        expect(receipts["service"]?.detail.contains("CPT 73721") == true, "initial receipt should identify the routed service")
        expect(receipts["coverage"]?.status == .pending, "initial receipt should show coverage as pending")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        receipts = Dictionary(uniqueKeysWithValues: store.caseActionReceiptItems.map { ($0.id, $0) })
        expect(receipts["coverage"]?.status == .ready, "conditional sourced coverage should be ready in the command receipt")
        expect(receipts["coverage"]?.detail == "Prior auth required", "coverage receipt should keep authorization visible")
        expect(receipts["source"]?.detail.contains("Imaging Services") == true, "sourced receipt should show compact policy source")
        expect(receipts["note"]?.status == .pending, "sourced receipt should show the note as the next unfinished item")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        receipts = Dictionary(uniqueKeysWithValues: store.caseActionReceiptItems.map { ($0.id, $0) })
        expect(receipts["review"]?.status == .ready, "routine drafted case should show review path as clear")
        expect(receipts["note"]?.status == .attention, "drafted case should make note append actionable")

        _ = store.appendConfirmedCallNote()
        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "appended case should expose a wrap-up packet")
            return
        }

        receipts = Dictionary(uniqueKeysWithValues: store.caseActionReceiptItems.map { ($0.id, $0) })
        expect(receipts["packet"]?.status == .attention, "appended case should make packet copy the remaining command receipt action")

        store.markWrapUpPacketCopied(packet)
        receipts = Dictionary(uniqueKeysWithValues: store.caseActionReceiptItems.map { ($0.id, $0) })
        expect(receipts["packet"]?.status == .ready, "copied packet should mark wrap-up as ready")
        expect(receipts["queue"]?.detail.contains("Jordan Brooks") == true, "copied receipt should identify the next routed call")
        expect(receipts["case"]?.status == .ready, "copied receipt should show case closure")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])

        receipts = Dictionary(uniqueKeysWithValues: store.caseActionReceiptItems.map { ($0.id, $0) })
        expect(receipts["coverage"]?.status == .attention, "excluded coverage should require cautious handling in the receipt")
        expect(receipts["review"]?.detail == "Clinical Review", "excluded receipt should name the review route")
        expect(receipts["source"]?.status == .ready, "excluded receipt should still show the source as anchored")

        _ = store.queueRecommendedEscalation()
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        receipts = Dictionary(uniqueKeysWithValues: store.caseActionReceiptItems.map { ($0.id, $0) })
        expect(receipts["review"]?.status == .ready, "queued excluded receipt should mark review as ready")
        expect(receipts["note"]?.status == .attention, "queued excluded receipt should still ask for note append")
    }

    @MainActor
    private static func callControlSignalsTrackWorkflowState() {
        let store = NavigatorStore()

        var signals = Dictionary(uniqueKeysWithValues: store.callControlSignals.map { ($0.id, $0) })
        expect(store.callControlSignals.map(\.id) == ["coverage", "risk", "closeout"], "call control signals should keep coverage, risk, and closeout order")
        expect(signals["coverage"]?.value == "Pending", "initial call control should show coverage as pending")
        expect(signals["risk"]?.value == "Unscored", "initial call control should show risk as unscored")
        expect(signals["closeout"]?.value == "Run check", "initial call control should route the advocate to coverage lookup")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        signals = Dictionary(uniqueKeysWithValues: store.callControlSignals.map { ($0.id, $0) })
        expect(signals["coverage"]?.value == "Conditional", "sourced call control should show coverage posture")
        expect(signals["coverage"]?.status == .ready, "conditional coverage should be sourced even with auth caution")
        expect(signals["risk"]?.value == "Prior auth", "sourced conditional call control should surface authorization risk")
        expect(signals["risk"]?.status == .attention, "prior authorization should be attention-worthy")
        expect(signals["closeout"]?.value == "Draft note", "sourced call control should route to note drafting when no draft exists")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        signals = Dictionary(uniqueKeysWithValues: store.callControlSignals.map { ($0.id, $0) })
        expect(signals["closeout"]?.value == "Append note", "drafted call control should route to note append")
        expect(signals["closeout"]?.status == .attention, "drafted note should be actionable")

        _ = store.appendConfirmedCallNote()
        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "appended call control should expose wrap-up packet")
            return
        }

        signals = Dictionary(uniqueKeysWithValues: store.callControlSignals.map { ($0.id, $0) })
        expect(signals["closeout"]?.value == "Copy packet", "appended call control should require packet copy before queue advance")
        expect(signals["closeout"]?.status == .attention, "packet copy should stay actionable")

        store.markWrapUpPacketCopied(packet)
        signals = Dictionary(uniqueKeysWithValues: store.callControlSignals.map { ($0.id, $0) })
        expect(signals["closeout"]?.value == "Advance queue", "copied packet should make queue advance the closeout signal")
        expect(signals["closeout"]?.detail.contains("Jordan Brooks") == true, "queue advance signal should name the next routed call")
        expect(signals["closeout"]?.status == .ready, "copied packet should mark closeout ready")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])

        signals = Dictionary(uniqueKeysWithValues: store.callControlSignals.map { ($0.id, $0) })
        expect(signals["coverage"]?.value == "Excluded", "excluded call control should show coverage posture")
        expect(signals["coverage"]?.status == .attention, "excluded coverage should be attention-worthy")
        expect(signals["risk"]?.value == "Review", "excluded call control should surface review risk")
        expect(signals["risk"]?.detail == "Clinical Review", "excluded call control should name the review route")
        expect(signals["closeout"]?.value == "Queue review", "excluded closeout should route to review queueing before note work")

        _ = store.queueRecommendedEscalation()
        signals = Dictionary(uniqueKeysWithValues: store.callControlSignals.map { ($0.id, $0) })
        expect(signals["risk"]?.value == "Review queued", "queued review should resolve the risk signal")
        expect(signals["risk"]?.status == .ready, "queued review should mark risk ready")
        expect(signals["closeout"]?.value == "Draft note", "queued review should route the advocate back to record completion")
    }

    @MainActor
    private static func callDispositionSummarizesOutcomeAndRecordState() {
        let store = NavigatorStore()
        expect(store.callDispositionItems.isEmpty, "call disposition should stay hidden before coverage is sourced")
        expect(store.primaryCallDispositionItem == nil, "primary call disposition should stay hidden before coverage is sourced")
        expect(store.supportingCallDispositionItems.isEmpty, "supporting call disposition should stay hidden before coverage is sourced")
        expect(store.callDispositionActionSummary == "Ready path", "empty disposition should have a calm summary")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        var disposition = Dictionary(uniqueKeysWithValues: store.callDispositionItems.map { ($0.id, $0) })
        expect(store.callDispositionItems.count == 4, "sourced coverage should expose four disposition segments")
        expect(store.primaryCallDispositionItem?.id == "coverage", "primary disposition should be the caller-facing coverage answer")
        expect(store.supportingCallDispositionItems.map(\.id) == ["authorization", "review", "record"], "supporting disposition should preserve auth, review, and record order")
        expect(store.callDispositionActionSummary == "1 action", "sourced prior-auth case should count authorization as the only immediate action")
        expect(disposition["coverage"]?.value == "Conditional", "conditional disposition should preserve coverage posture")
        expect(disposition["coverage"]?.status == .ready, "conditional coverage should be sourced even when authorization is needed")
        expect(disposition["authorization"]?.value == "Prior auth required", "conditional disposition should keep prior auth visible")
        expect(disposition["authorization"]?.status == .attention, "prior auth should make the auth segment actionable")
        expect(disposition["review"]?.value == "No handoff", "routine conditional case should show no specialist handoff")
        expect(disposition["record"]?.value == "Note pending", "sourced case should show the record still needs a draft")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        disposition = Dictionary(uniqueKeysWithValues: store.callDispositionItems.map { ($0.id, $0) })
        expect(store.callDispositionActionSummary == "2 actions", "drafted prior-auth case should count auth and record actions")
        expect(disposition["record"]?.value == "Draft ready", "drafted case should show the record is ready to append")
        expect(disposition["record"]?.status == .attention, "drafted record should require append action")

        _ = store.appendConfirmedCallNote()
        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "appended routine case should expose a wrap-up packet")
            return
        }

        disposition = Dictionary(uniqueKeysWithValues: store.callDispositionItems.map { ($0.id, $0) })
        expect(disposition["record"]?.value == "Packet ready", "appended case should show final packet availability")
        expect(disposition["record"]?.status == .attention, "uncopied packet should remain actionable")

        store.markWrapUpPacketCopied(packet)
        disposition = Dictionary(uniqueKeysWithValues: store.callDispositionItems.map { ($0.id, $0) })
        expect(store.callDispositionActionSummary == "1 action", "copied prior-auth case should leave only authorization attention")
        expect(disposition["record"]?.value == "Packet copied", "copied packet should complete the disposition record")
        expect(disposition["record"]?.status == .ready, "copied packet should mark the record segment ready")
        expect(disposition["record"]?.detail.contains("Jordan Brooks") == true, "copied packet disposition should name the next routed call")

        store.selectProcedure("97161")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("97161")
        ])

        disposition = Dictionary(uniqueKeysWithValues: store.callDispositionItems.map { ($0.id, $0) })
        expect(store.callDispositionActionSummary == "Ready path", "covered no-auth case should show a ready path")
        expect(disposition["coverage"]?.value == "Covered", "covered disposition should reflect covered posture")
        expect(disposition["authorization"]?.value == "No prior auth", "covered disposition should show no authorization gate")
        expect(disposition["authorization"]?.status == .ready, "no-auth disposition should be ready")
        expect(disposition["review"]?.value == "Routine", "covered disposition should identify routine path")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])

        disposition = Dictionary(uniqueKeysWithValues: store.callDispositionItems.map { ($0.id, $0) })
        expect(store.callDispositionActionSummary == "3 actions", "excluded case should count coverage caution, authorization, and review queueing")
        expect(disposition["coverage"]?.value == "Excluded", "excluded disposition should preserve excluded posture")
        expect(disposition["coverage"]?.status == .attention, "excluded coverage should require cautious handling")
        expect(disposition["review"]?.value == "Queue review", "excluded disposition should require review queueing")
        expect(disposition["review"]?.detail == "Clinical Review", "excluded disposition should name the review route")
        expect(disposition["record"]?.value == "Review first", "excluded disposition should defer writeback until review is queued")

        _ = store.queueRecommendedEscalation()
        disposition = Dictionary(uniqueKeysWithValues: store.callDispositionItems.map { ($0.id, $0) })
        expect(store.callDispositionActionSummary == "2 actions", "queued excluded case should leave coverage caution and authorization active")
        expect(disposition["review"]?.value == "Queued", "queued excluded case should mark review path ready")
        expect(disposition["review"]?.status == .ready, "queued review path should be ready")
        expect(disposition["record"]?.value == "Note pending", "queued excluded case should move back to note drafting")
    }

    @MainActor
    private static func caseBriefingTracksWorkflowState() {
        let store = NavigatorStore()

        var briefing = Dictionary(uniqueKeysWithValues: store.caseBriefingItems.map { ($0.id, $0) })
        expect(store.caseBriefingItems.count == 3, "case briefing should stay compact")
        expect(briefing["caller"]?.detail.contains("knee MRI") == true, "initial briefing should expose caller intent")
        expect(briefing["coverage"]?.title == "Coverage Pending", "initial briefing should show coverage as pending")
        expect(briefing["coverage"]?.tone == .source, "pending coverage should use source tone")
        expect(briefing["next_move"]?.title == "Run Benefits Check", "initial briefing should point to benefits check")
        expect(briefing["next_move"]?.detail.contains("CPT 73721") == true, "initial next move should include routed CPT")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        briefing = Dictionary(uniqueKeysWithValues: store.caseBriefingItems.map { ($0.id, $0) })
        expect(briefing["coverage"]?.title == "Conditional Coverage", "sourced briefing should name conditional coverage")
        expect(briefing["coverage"]?.detail.contains("Prior auth required") == true, "conditional briefing should keep auth visible")
        expect(briefing["coverage"]?.tone == .attention, "conditional coverage should use attention tone")
        expect(briefing["next_move"]?.title == "Draft Case Note", "sourced routine case should point to note drafting")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        briefing = Dictionary(uniqueKeysWithValues: store.caseBriefingItems.map { ($0.id, $0) })
        expect(briefing["next_move"]?.title == "Append Note", "drafted briefing should point to note append")
        expect(briefing["next_move"]?.tone == .attention, "append-needed briefing should use attention tone")

        _ = store.appendConfirmedCallNote()
        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "appended briefing path should expose wrap-up packet")
            return
        }

        briefing = Dictionary(uniqueKeysWithValues: store.caseBriefingItems.map { ($0.id, $0) })
        expect(briefing["next_move"]?.title == "Copy Wrap-Up", "appended briefing should ask for packet copy")
        expect(briefing["next_move"]?.tone == .attention, "uncopied packet briefing should stay actionable")

        store.markWrapUpPacketCopied(packet)
        briefing = Dictionary(uniqueKeysWithValues: store.caseBriefingItems.map { ($0.id, $0) })
        expect(briefing["next_move"]?.title == "Advance Queue", "copied packet briefing should point to queue advancement")
        expect(briefing["next_move"]?.detail.contains("Jordan Brooks") == true, "advance briefing should name the next routed call")
        expect(briefing["next_move"]?.tone == .positive, "copied packet briefing should use positive tone")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])

        briefing = Dictionary(uniqueKeysWithValues: store.caseBriefingItems.map { ($0.id, $0) })
        expect(briefing["coverage"]?.title == "Excluded Coverage", "excluded briefing should name excluded coverage")
        expect(briefing["coverage"]?.tone == .critical, "excluded coverage should use critical tone")
        expect(briefing["next_move"]?.title == "Queue Review", "excluded briefing should prioritize review queueing")
        expect(briefing["next_move"]?.detail.contains("Clinical Review") == true, "review briefing should name the route")
        expect(briefing["next_move"]?.tone == .critical, "review queueing should use critical tone")
    }

    @MainActor
    private static func caseJourneyStepsTrackCloseoutPath() {
        let store = NavigatorStore()

        expect(store.caseJourneySteps.map(\.id) == ["member", "service", "coverage", "review", "note", "packet", "queue"], "case journey should show the full closeout path")
        var steps = Dictionary(uniqueKeysWithValues: store.caseJourneySteps.map { ($0.id, $0) })
        expect(steps["member"]?.isComplete == true, "initial journey should verify the routed member")
        expect(steps["service"]?.isComplete == true, "initial journey should match the routed service")
        expect(steps["coverage"]?.isActive == true, "initial journey should make coverage the active step")
        expect(steps["review"]?.detail == "After coverage", "review step should wait for sourced coverage")
        expect(steps["packet"]?.detail == "After note", "packet step should wait for note writeback")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])

        steps = Dictionary(uniqueKeysWithValues: store.caseJourneySteps.map { ($0.id, $0) })
        expect(steps["coverage"]?.isComplete == true, "sourced journey should complete coverage")
        expect(steps["review"]?.isComplete == true, "routine journey should clear review")
        expect(steps["review"]?.detail == "No handoff", "routine journey should label review as clear")
        expect(steps["note"]?.isActive == true, "drafted journey should make note append active")
        expect(steps["note"]?.detail == "Append note", "drafted journey should tell the advocate to append")

        _ = store.appendConfirmedCallNote()
        steps = Dictionary(uniqueKeysWithValues: store.caseJourneySteps.map { ($0.id, $0) })
        expect(steps["note"]?.isComplete == true, "appended journey should complete note")
        expect(steps["packet"]?.isActive == true, "appended journey should make packet copy active")
        expect(steps["packet"]?.detail == "Copy packet", "appended journey should call out packet copy")
        expect(steps["queue"]?.isActive == false, "uncopied packet should not activate next call")

        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "appended journey should expose wrap-up packet")
            return
        }

        store.markWrapUpPacketCopied(packet)
        steps = Dictionary(uniqueKeysWithValues: store.caseJourneySteps.map { ($0.id, $0) })
        expect(steps["packet"]?.isComplete == true, "copied packet should complete packet step")
        expect(steps["packet"]?.detail == "Copied", "copied packet step should avoid stale copy language")
        expect(steps["queue"]?.isActive == true, "copied packet should activate next-call advancement")
        expect(steps["queue"]?.detail.contains("Jordan Brooks") == true, "next-call step should name the next routed call")

        expect(store.selectNextRoutedCall(), "next-call command should advance after packet copy")
        steps = Dictionary(uniqueKeysWithValues: store.caseJourneySteps.map { ($0.id, $0) })
        expect(store.selectedMember?.id == "member_jordan", "queue advancement should select Jordan")
        expect(steps["coverage"]?.isActive == true, "new routed call should reset journey to coverage check")
        expect(steps["packet"]?.detail == "After note", "new routed call should clear stale packet state")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])

        steps = Dictionary(uniqueKeysWithValues: store.caseJourneySteps.map { ($0.id, $0) })
        expect(steps["review"]?.isActive == true, "excluded journey should make review active")
        expect(steps["review"]?.detail == "Clinical Review", "excluded journey should name the review route")
        expect(steps["note"]?.isActive == false, "excluded journey should hold note append before review")
        expect(steps["note"]?.detail == "Queue Clinical Review", "held note should explain the review gate")

        _ = store.queueRecommendedEscalation()
        steps = Dictionary(uniqueKeysWithValues: store.caseJourneySteps.map { ($0.id, $0) })
        expect(steps["review"]?.isComplete == true, "queued review should complete the review step")
        expect(steps["review"]?.detail == "Queued", "queued review should show queued state")
        expect(steps["note"]?.isActive == true, "queued review should release note append")
    }

    @MainActor
    private static func caseJourneyStepFocusMovesRelevantSections() {
        let store = NavigatorStore()

        expect(store.focusCaseJourneyStep("member") == .eligibility, "member journey focus should open eligibility details")
        expect(store.activeSection == .eligibility, "member journey focus should update the visible section")
        expect(store.focusCaseJourneyStep("service") == .overview, "service journey focus should return to caller and selected-service overview")
        expect(store.focusCaseJourneyStep("coverage") == .coverage, "coverage journey focus should open coverage details")
        expect(store.focusCaseJourneyStep("note") == .notes, "note journey focus should open notes")
        expect(store.focusCaseJourneyStep("packet") == .notes, "packet journey focus should keep wrap-up near the notes section")
        expect(store.focusCaseJourneyStep("queue") == .overview, "queue journey focus should return to routed-call context")

        store.activeSection = .overview
        expect(store.focusCaseJourneyStep("unknown") == nil, "unknown journey focus should be ignored")
        expect(store.activeSection == .overview, "unknown journey focus should not mutate the active section")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        expect(store.focusCaseJourneyStep("review") == .coverage, "routine review focus should keep the advocate near coverage evidence")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])
        expect(store.focusCaseJourneyStep("review") == .exclusions, "excluded review focus should jump to exclusion and review evidence")
    }

    @MainActor
    private static func voiceIntentSummariesFollowWorkflowState() {
        let store = NavigatorStore()

        var intents = Dictionary(uniqueKeysWithValues: store.voiceIntentSummaries.map { ($0.id, $0) })
        expect(intents["coverage"]?.status == .ready, "voice coverage intent should start ready")
        expect(intents["coverage"]?.detail.contains("CPT 73721") == true, "voice coverage intent should name the selected routed service")
        expect(intents["review"]?.status == .waiting, "voice review intent should wait for coverage")
        expect(intents["note"]?.status == .waiting, "voice note intent should wait for coverage")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])

        intents = Dictionary(uniqueKeysWithValues: store.voiceIntentSummaries.map { ($0.id, $0) })
        expect(intents["coverage"]?.status == .done, "voice coverage intent should finish after coverage lookup")
        expect(intents["coverage"]?.detail.contains("Excluded") == true, "voice coverage intent should include coverage posture")
        expect(intents["review"]?.status == .actionNeeded, "excluded case should make review intent actionable")
        expect(intents["review"]?.detail == "Clinical Review", "review intent should name the handoff route")
        expect(intents["note"]?.title == "Case note held", "excluded draft should make clear the note already exists but is gated")
        expect(intents["note"]?.status == .blocked, "excluded draft should be held until review before note append")
        expect(intents["note"]?.detail.contains("Clinical Review") == true, "blocked note intent should name the required review route")

        _ = store.queueRecommendedEscalation()
        intents = Dictionary(uniqueKeysWithValues: store.voiceIntentSummaries.map { ($0.id, $0) })
        expect(intents["review"]?.status == .done, "queued handoff should complete review intent")
        expect(intents["note"]?.status == .actionNeeded, "queued handoff should leave note append actionable")

        _ = store.appendConfirmedCallNote()
        intents = Dictionary(uniqueKeysWithValues: store.voiceIntentSummaries.map { ($0.id, $0) })
        expect(intents["note"]?.status == .done, "appended note should complete note intent")
        expect(intents["note"]?.detail == "Ready for wrap-up", "completed note intent should tell the advocate the case can wrap")

        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "appended voice intent path should expose packet before closure")
            return
        }
        store.markWrapUpPacketCopied(packet)
        intents = Dictionary(uniqueKeysWithValues: store.voiceIntentSummaries.map { ($0.id, $0) })
        expect(intents["note"]?.title == "Case closed", "copied packet voice intent should present the case as closed")
        expect(intents["note"]?.detail == "Packet copied", "copied packet voice intent should not keep stale wrap-up copy")
    }

    @MainActor
    private static func voicePromptSuggestionsFollowWorkflowState() {
        let store = NavigatorStore()

        var suggestions = Dictionary(uniqueKeysWithValues: store.voicePromptSuggestions.map { ($0.id, $0) })
        expect(suggestions["check_coverage"]?.isPrimary == true, "initial voice prompt should prioritize coverage lookup")
        expect(suggestions["check_coverage"]?.phrase.contains("Maria Alvarez") == true, "initial voice prompt should name the selected routed call")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        suggestions = Dictionary(uniqueKeysWithValues: store.voicePromptSuggestions.map { ($0.id, $0) })
        expect(suggestions["draft_note"]?.isPrimary == true, "sourced case should prompt note drafting")
        expect(suggestions["explain_answer"]?.phrase.contains("plain language") == true, "sourced case should offer answer explanation")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])

        suggestions = Dictionary(uniqueKeysWithValues: store.voicePromptSuggestions.map { ($0.id, $0) })
        expect(suggestions["append_note"]?.isPrimary == true, "drafted case should prompt note append")
        expect(suggestions["read_answer"]?.phrase.contains("prior authorization") == true, "drafted case should keep authorization visible")

        _ = store.appendConfirmedCallNote()
        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "completed conditional case should expose wrap-up packet for prompt suggestions")
            return
        }

        suggestions = Dictionary(uniqueKeysWithValues: store.voicePromptSuggestions.map { ($0.id, $0) })
        expect(suggestions["copy_packet"]?.isPrimary == true, "completed case should prompt packet copying")

        store.markWrapUpPacketCopied(packet)
        suggestions = Dictionary(uniqueKeysWithValues: store.voicePromptSuggestions.map { ($0.id, $0) })
        expect(suggestions["next_call"]?.isPrimary == true, "copied packet should prompt queue advancement")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])

        suggestions = Dictionary(uniqueKeysWithValues: store.voicePromptSuggestions.map { ($0.id, $0) })
        expect(suggestions["queue_review"]?.isPrimary == true, "excluded case should prioritize review queueing prompt")
        expect(suggestions["queue_review"]?.phrase.contains("Clinical Review") == true, "review prompt should name the handoff route")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        suggestions = Dictionary(uniqueKeysWithValues: store.voicePromptSuggestions.map { ($0.id, $0) })
        expect(suggestions["held_note"]?.title == "Review held note", "excluded drafted case should stop prompting another note draft")
        expect(suggestions["held_note"]?.phrase.contains("Clinical Review") == true, "held note prompt should name the blocking review route")

        _ = store.queueRecommendedEscalation()
        _ = store.appendConfirmedCallNote()
        suggestions = Dictionary(uniqueKeysWithValues: store.voicePromptSuggestions.map { ($0.id, $0) })
        expect(suggestions["copy_packet"]?.isPrimary == true, "queued excluded case should still prioritize packet copy before advancing")
        expect(suggestions["confirm_handoff"]?.title == "Confirm handoff", "queued excluded packet prompt should emphasize the handoff instead of generic source confirmation")
        expect(suggestions["confirm_handoff"]?.phrase.contains("Clinical Review") == true, "queued excluded packet prompt should name Clinical Review before wrap-up")
    }

    @MainActor
    private static func voicePromptRehearsalExecutesSuggestedActions() {
        let store = NavigatorStore()

        guard let checkCoverage = store.voicePromptSuggestions.first(where: { $0.id == "check_coverage" }) else {
            expect(false, "initial voice prompts should include check coverage")
            return
        }
        expect(store.primaryVoicePromptSuggestion?.id == "check_coverage", "initial primary voice prompt should be check coverage")

        guard var result = store.rehearsePrimaryVoicePromptSuggestion() else {
            expect(false, "primary voice prompt rehearsal should return a result")
            return
        }
        expect(result.ok, "check coverage rehearsal should run the synthetic voice workflow")
        expect(store.coverageResult?.status == .conditional, "check coverage rehearsal should source Maria's conditional coverage")
        expect(!store.callNoteDraft.isEmpty, "check coverage rehearsal should draft the call note")
        expect(store.transcript.contains { $0.text == checkCoverage.phrase }, "rehearsal should add the suggested utterance to the transcript")
        expect(store.transcript.contains { $0.text.contains("I checked coverage") }, "rehearsal should add an assistant summary")
        expect(store.lastVoicePromptRehearsal?.title == checkCoverage.title, "rehearsal receipt should keep the prompt title visible")
        expect(store.lastVoicePromptRehearsal?.phrase == checkCoverage.phrase, "rehearsal receipt should keep the utterance visible")
        expect(store.lastVoicePromptRehearsal?.responseText.contains("I checked coverage") == true, "rehearsal receipt should summarize the action result")
        expect(store.lastVoicePromptRehearsal?.ok == true, "successful rehearsal should mark receipt as ok")

        guard let appendNote = store.voicePromptSuggestions.first(where: { $0.id == "append_note" }) else {
            expect(false, "drafted voice prompts should include append note")
            return
        }
        expect(store.primaryVoicePromptSuggestion?.id == "append_note", "drafted case should make append note the primary voice prompt")

        result = store.rehearseVoicePromptSuggestion(appendNote)
        expect(result.ok, "append note rehearsal should execute the note append action")
        expect(!store.appendedCallNotes.isEmpty, "append note rehearsal should save the call note")

        guard let copyPacket = store.voicePromptSuggestions.first(where: { $0.id == "copy_packet" }) else {
            expect(false, "appended voice prompts should include copy packet")
            return
        }

        result = store.rehearseVoicePromptSuggestion(copyPacket)
        expect(result.ok, "copy packet rehearsal should prepare packet text")
        expect(result.pasteboardString == store.wrapUpPacketForCopy, "copy packet rehearsal should return the current wrap-up packet for the view pasteboard")
        expect(store.lastVoicePromptRehearsal?.title == "Copy packet", "copy packet rehearsal should update the visible receipt title")
        if let pasteboardString = result.pasteboardString {
            store.markWrapUpPacketCopied(pasteboardString)
        }

        guard let nextCall = store.voicePromptSuggestions.first(where: { $0.id == "next_call" }) else {
            expect(false, "copied packet voice prompts should include next call")
            return
        }

        result = store.rehearseVoicePromptSuggestion(nextCall)
        expect(result.ok, "next call rehearsal should advance the routed queue")
        expect(store.selectedMember?.id == "member_jordan", "next call rehearsal should select Jordan")
        expect(store.selectedProcedure?.code == "95810", "next call rehearsal should load Jordan's routed service")
        expect(store.lastVoicePromptRehearsal?.title == "Advance queue", "queue advancement rehearsal should leave a fresh receipt on the new call")
        expect(store.lastVoicePromptRehearsal?.responseText.contains("Jordan Brooks") == true, "queue advancement receipt should name the new routed call")

        store.selectMember("member_devon")
        expect(store.lastVoicePromptRehearsal == nil, "routed call selection should keep stale rehearsal receipt cleared")
        guard let devonCheckCoverage = store.voicePromptSuggestions.first(where: { $0.id == "check_coverage" }) else {
            expect(false, "Devon initial voice prompts should include check coverage")
            return
        }

        result = store.rehearseVoicePromptSuggestion(devonCheckCoverage)
        expect(result.ok, "Devon check coverage rehearsal should complete the synthetic workflow")
        expect(store.coverageResult?.status == .excluded, "Devon rehearsal should source excluded coverage")

        guard let heldNote = store.voicePromptSuggestions.first(where: { $0.id == "held_note" }) else {
            expect(false, "excluded drafted voice prompts should include held note review")
            return
        }

        result = store.rehearseVoicePromptSuggestion(heldNote)
        expect(result.ok, "held note rehearsal should summarize the drafted blocked note")
        expect(result.responseText.contains("not appendable until Clinical Review is queued"), "held note rehearsal should explain the review-first gate")
        expect(result.responseText.contains("Member HCSC-944-019-771"), "held note rehearsal should include the drafted call note content")

        guard let queueReview = store.voicePromptSuggestions.first(where: { $0.id == "queue_review" }) else {
            expect(false, "excluded voice prompts should include queue review")
            return
        }

        result = store.rehearseVoicePromptSuggestion(queueReview)
        expect(result.ok, "queue review rehearsal should queue the recommended review")
        expect(store.queuedEscalationReason?.contains("medical policy exception review") == true, "queue review rehearsal should persist the review reason")

        guard let devonAppendNote = store.voicePromptSuggestions.first(where: { $0.id == "append_note" }) else {
            expect(false, "queued excluded voice prompts should include append note")
            return
        }

        result = store.rehearseVoicePromptSuggestion(devonAppendNote)
        expect(result.ok, "queued excluded append rehearsal should save the call note")

        guard let confirmHandoff = store.voicePromptSuggestions.first(where: { $0.id == "confirm_handoff" }) else {
            expect(false, "queued excluded packet prompts should include handoff confirmation")
            return
        }

        result = store.rehearseVoicePromptSuggestion(confirmHandoff)
        expect(result.ok, "confirm handoff rehearsal should produce the handoff readout")
        expect(result.responseText.contains("Clinical Review handoff"), "confirm handoff rehearsal should include the handoff packet")
        expect(result.responseText.contains("Guardrail:"), "confirm handoff rehearsal should include the member-facing guardrail")
    }

    @MainActor
    private static func mainVoiceShortcutTracksPrimaryPrompt() {
        let store = NavigatorStore()

        guard let initialPrompt = store.primaryVoicePromptSuggestion else {
            expect(false, "main voice shortcut should have an initial primary prompt")
            return
        }

        expect(initialPrompt.id == "check_coverage", "main voice shortcut should start with coverage checking")
        expect(initialPrompt.phrase.contains("Maria Alvarez"), "main voice shortcut should keep routed caller context visible")

        guard let result = store.rehearsePrimaryVoicePromptSuggestion() else {
            expect(false, "main voice shortcut rehearsal should return a result")
            return
        }

        expect(result.ok, "main voice shortcut should execute the primary voice workflow")
        expect(store.lastVoicePromptRehearsal?.phrase == initialPrompt.phrase, "main voice shortcut should leave a visible rehearsal receipt")
        expect(store.lastVoicePromptRehearsal?.responseText.contains("I checked coverage") == true, "main voice shortcut receipt should summarize the tool outcome")
        expect(store.primaryVoicePromptSuggestion?.id == "append_note", "main voice shortcut should advance to append after drafting")

        _ = store.rehearsePrimaryVoicePromptSuggestion()

        expect(!store.appendedCallNotes.isEmpty, "second main voice shortcut rehearsal should append the drafted note")
        expect(store.primaryVoicePromptSuggestion?.id == "copy_packet", "main voice shortcut should advance to packet copy after append")
    }

    @MainActor
    private static func caseMilestoneFollowsWorkflowState() {
        let store = NavigatorStore()
        expect(store.caseMilestone == .ready, "initial synthetic case should be ready for coverage")
        expect(store.caseActionTitle == "Ready for coverage check", "ready case should make the next action explicit")
        expect(store.workspaceHeaderSubtitle == "CPT 73721 coverage workspace", "ready case header should present coverage workspace context")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        expect(store.caseMilestone == .sourced, "coverage lookup should move the case to sourced")
        expect(store.caseActionTitle == "Review authorization requirements", "conditional sourced result should point to authorization")
        expect(store.shouldShowHeaderCoverageBadge, "sourced open case should keep the coverage posture visible in the header")

        store.callNoteDraft = "Synthetic note"
        expect(store.caseMilestone == .noteReady, "drafted note should move the case to note-ready")
        expect(store.caseActionTitle == "Call note ready for confirmation", "drafted note should make confirmation the next action")

        _ = store.appendConfirmedCallNote()
        expect(store.caseMilestone == .appended, "appended note should complete the case milestone")
        expect(store.caseActionTitle == "Wrap-up packet ready", "appended case should make packet copying the next action")
        expect(store.caseActionDetail.contains("Next: Jordan Brooks · CPT 95810"), "appended case should name the next routed call")
        expect(store.callNoteReceiptTitle == "Saved to synthetic case", "appended case receipt should still describe writeback")
        expect(store.callNoteReceiptDetail.contains("Ready for wrap-up"), "appended case receipt should tell the advocate the packet still needs wrap-up")
        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "appended case should expose packet before closure milestone")
            return
        }
        store.markWrapUpPacketCopied(packet)
        expect(store.caseMilestone == .closed, "copied packet should move the selected case to a closed milestone")
        expect(store.caseActionTitle == "Case closed", "closed case should present completion before queue advancement")
        expect(store.caseActionDetail.contains("Packet copied"), "closed case detail should confirm the packet is handled")
        expect(store.workspaceHeaderSubtitle == "CPT 73721 closed case review", "closed case header should stop presenting an active coverage workspace")
        expect(!store.shouldShowHeaderCoverageBadge, "closed case header should not lead with the stale coverage posture badge")
        expect(store.callNoteReceiptTitle == "Saved to closed case", "closed case receipt should describe final case state")
        expect(store.callNoteReceiptDetail.contains("Packet copied"), "closed case receipt should confirm packet copy instead of saying ready for wrap-up")
    }

    @MainActor
    private static func caseSummaryStringsStayAdvocateReady() {
        let store = NavigatorStore()
        expect(store.selectedServiceSummary.contains("CPT 73721"), "selected service summary should include code system and CPT")
        expect(store.selectedServiceCodeSummary == "CPT 73721", "service code summary should keep dashboard service chips compact")
        expect(store.selectedServiceContextSummary == "Diagnostic imaging", "service context should give dashboard chips a compact category")
        expect(store.authorizationSummary == "Authorization pending", "authorization summary should start pending")
        expect(store.authorizationCompactSummary == "Auth pending", "authorization compact summary should start pending")
        expect(store.authorizationContextSummary == "Run check", "authorization context should prompt the next source action")
        expect(store.sourceReviewSummary == "Source pending", "source summary should start pending")
        expect(store.sourceCompactSummary == "Source pending", "source compact summary should start pending")
        expect(store.voiceSnapshotStatusSummary == "Pending", "voice snapshot should start with a pending status")
        expect(store.voiceSnapshotAnswerSummary == nil, "voice snapshot answer should stay hidden before coverage lookup")
        expect(store.voiceSnapshotGuardrailSummary == nil, "voice snapshot guardrail should stay hidden before coverage lookup")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        expect(store.authorizationSummary == "Prior authorization required", "conditional result should surface authorization requirement")
        expect(store.authorizationCompactSummary == "Prior auth required", "conditional result should expose compact auth wording")
        expect(store.authorizationContextSummary == "Before service", "conditional result should explain when auth is needed")
        expect(store.sourceReviewSummary.contains("reviewed 2026-05-17"), "source summary should include review date")
        expect(store.sourceCompactSummary == "Imaging Services, section 4.2 · reviewed 2026-05-17", "source compact summary should trim the long plan title")
        expect(store.voiceSnapshotStatusSummary == "Conditional", "voice snapshot should reflect sourced coverage status after lookup")
        expect(store.voiceSnapshotAnswerSummary?.contains("knee MRI can be covered") == true, "voice snapshot answer should use concise member-facing language")
        expect(store.voiceSnapshotGuardrailSummary?.contains("scheduling should wait") == true, "voice snapshot guardrail should use the live-call next step")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        _ = store.appendConfirmedCallNote()
        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "completed case summary path should expose wrap-up packet")
            return
        }
        store.markWrapUpPacketCopied(packet)
        expect(store.voiceSnapshotStatusSummary == "Closed", "voice snapshot should show closed after packet copy")
    }

    @MainActor
    private static func caseEvidenceChecksTrackReviewAndWriteback() {
        let store = NavigatorStore()
        expect(store.caseEvidenceChecks.isEmpty, "case evidence should stay hidden until coverage is sourced")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        let sourcedChecks = Dictionary(uniqueKeysWithValues: store.caseEvidenceChecks.map { ($0.id, $0) })
        expect(sourcedChecks["eligibility"]?.status == .ready, "eligibility evidence should be ready after lookup")
        expect(sourcedChecks["authorization"]?.status == .attention, "prior authorization evidence should require attention")
        expect(sourcedChecks["source"]?.detail.contains("reviewed 2026-05-17") == true, "source evidence should include review date")
        expect(sourcedChecks["source"]?.detail.contains("Imaging Services, section 4.2") == true, "source evidence should keep the policy subsection")
        expect(sourcedChecks["writeback"]?.status == .pending, "writeback evidence should remain pending before a draft")

        store.callNoteDraft = "Synthetic note"
        expect(store.caseEvidenceChecks.first { $0.id == "writeback" }?.status == .attention, "drafted note should move writeback evidence to attention")

        _ = store.appendConfirmedCallNote()
        expect(store.caseEvidenceChecks.first { $0.id == "writeback" }?.status == .ready, "appended note should clear writeback evidence")
    }

    @MainActor
    private static func wrapUpReadinessTracksCaseClosure() {
        let store = NavigatorStore()
        expect(store.wrapUpReadinessTitle == "Run Benefits Check", "initial wrap-up state should tell advocate to run the check")
        expect(store.wrapUpReadinessReadyCount == 0, "initial wrap-up state should not mark any closure items ready")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        expect(store.wrapUpReadinessReadyCount == 3, "sourced conditional result should ready coverage, answer, and review path")
        expect(store.wrapUpReadinessTitle == "Wrap-Up In Progress", "sourced conditional result should wait for call note")
        expect(store.wrapUpReadinessItems.first { $0.id == "call_note" }?.status == .pending, "call note should stay pending before draft")
        let answer = store.memberAnswerText ?? ""
        store.markMemberAnswerCopied(answer)
        expect(store.wrapUpReadinessItems.first { $0.id == "answer" }?.detail == "Answer copied to pasteboard.", "copied answer readiness should confirm pasteboard state")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        expect(store.wrapUpReadinessTitle == "1 Action Before Wrap-Up", "draft note should require append before wrap-up")
        expect(store.wrapUpReadinessDetail.contains("Case Note"), "wrap-up detail should name the blocking case note")

        _ = store.appendConfirmedCallNote()
        expect(store.wrapUpReadinessReadyCount == store.wrapUpReadinessItems.count, "appended conditional case should mark all wrap-up items ready")
        expect(store.wrapUpReadinessTitle == "Ready For Wrap-Up", "appended conditional case should be ready for wrap-up")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])

        expect(store.wrapUpReadinessTitle == "2 Actions Before Wrap-Up", "excluded case should require review handoff and note append")
        expect(store.wrapUpReadinessDetail.contains("Review Path and Case Note"), "excluded wrap-up detail should name both blockers")
        expect(store.wrapUpReadinessItems.first { $0.id == "coverage" }?.status == .ready, "excluded coverage should count as sourced")
        expect(store.wrapUpReadinessItems.first { $0.id == "handoff" }?.status == .actionNeeded, "excluded case should require review handoff")
        expect(store.wrapUpReadinessItems.first { $0.id == "call_note" }?.detail.contains("Queue Clinical Review") == true, "excluded case note readiness should explain the review-first gate")
        if let handoff = store.escalationHandoffForCopy {
            store.markEscalationHandoffCopied(handoff)
        }
        expect(store.wrapUpReadinessItems.first { $0.id == "handoff" }?.detail.contains("Handoff copied") == true, "copied handoff readiness should confirm copy but still require queueing")

        _ = store.queueRecommendedEscalation()
        expect(store.wrapUpReadinessTitle == "1 Action Before Wrap-Up", "queued excluded case should only require note append")
        expect(store.wrapUpReadinessItems.first { $0.id == "handoff" }?.status == .ready, "queued review handoff should be ready")
        expect(store.wrapUpReadinessItems.first { $0.id == "handoff" }?.detail.contains("handoff copied") == true, "queued copied handoff should preserve copy confirmation")

        _ = store.appendConfirmedCallNote()
        expect(store.wrapUpReadinessTitle == "Ready For Wrap-Up", "queued and appended excluded case should be ready for wrap-up")
    }

    @MainActor
    private static func wrapUpPacketCopiedStateFollowsCaseLifecycle() {
        let store = NavigatorStore()
        expect(store.wrapUpPacketForCopy == nil, "wrap-up packet should start hidden")
        expect(!store.canCopyWrapUpPacket, "packet copy command should start disabled")
        expect(store.wrapUpPacketActionTitle == "Copy Packet", "packet copy command should have a stable unavailable title")
        expect(store.wrapUpPacketActionIcon == "doc.on.doc", "packet copy command should use copy icon before availability")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        expect(store.wrapUpPacketForCopy == nil, "wrap-up packet should wait for note append")

        _ = store.appendConfirmedCallNote()
        guard let packet = store.wrapUpPacketForCopy else {
            expect(false, "appended conditional case should expose a wrap-up packet")
            return
        }

        expect(packet.contains("Benefit Voice Navigator wrap-up"), "packet should include a clear title")
        expect(packet.contains("Member: Maria Alvarez"), "packet should identify the member")
        expect(packet.contains("Service: CPT 73721 - MRI lower extremity joint without contrast"), "packet should include service details")
        expect(packet.contains("Coverage: Conditional"), "packet should include coverage status")
        expect(packet.contains("Authorization: Prior authorization required"), "packet should include authorization status")
        expect(packet.contains("Review path: No specialist handoff recommended."), "routine packet should include review-path disposition")
        expect(packet.contains("Member-facing answer:"), "packet should include member-facing language")
        expect(packet.contains("Call note:"), "packet should include the appended note")
        expect(store.caseActionTitle == "Wrap-up packet ready", "completed case should prioritize packet copying before queue advancement")
        expect(store.caseActionDetail.contains("Copy the final packet"), "completed case detail should direct advocates to copy the packet first")
        expect(store.canCopyWrapUpPacket, "completed case should enable packet copy commands")
        expect(store.wrapUpPacketActionTitle == "Copy Packet", "completed case should label packet command for copying")
        expect(store.wrapUpPacketActionIcon == "doc.on.doc", "completed case should use copy icon")
        expect(store.wrapUpPacketActionHelp == "Copy the final wrap-up packet", "packet command help should describe the generated packet")

        store.markWrapUpPacketCopied(packet)
        expect(store.copiedWrapUpPacket == packet, "copy confirmation should track the current wrap-up packet")
        expect(store.caseActionTitle == "Case closed", "copied packet should present the selected case as closed")
        expect(store.caseActionDetail.contains("Packet copied"), "copied packet detail should confirm the final packet is handled")
        expect(store.wrapUpPacketActionTitle == "Copied", "copied packet command should confirm completion")
        expect(store.wrapUpPacketActionIcon == "checkmark.circle.fill", "copied packet command should use success icon")

        store.markWrapUpPacketCopied("stale packet")
        expect(store.copiedWrapUpPacket == nil, "copy confirmation should reject stale wrap-up text")
        expect(store.wrapUpPacketActionTitle == "Copy Packet", "stale packet rejection should restore copy command title")

        store.markWrapUpPacketCopied(packet)
        store.selectMember("member_jordan")
        expect(store.wrapUpPacketForCopy == nil, "member changes should clear the wrap-up packet")
        expect(store.copiedWrapUpPacket == nil, "member changes should clear wrap-up copy confirmation")
        expect(!store.canCopyWrapUpPacket, "member changes should disable packet copy command")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])
        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        expect(store.wrapUpPacketForCopy == nil, "excluded packet should wait for queued clinical review")

        _ = store.queueRecommendedEscalation()
        expect(store.wrapUpPacketForCopy == nil, "excluded packet should still wait for note append after review is queued")

        _ = store.appendConfirmedCallNote()
        guard let excludedPacket = store.wrapUpPacketForCopy else {
            expect(false, "queued and appended excluded case should expose a wrap-up packet")
            return
        }

        expect(excludedPacket.contains("Coverage: Excluded"), "excluded packet should include excluded status")
        expect(excludedPacket.contains("Review path: Clinical Review queued."), "excluded packet should include queued review path")
        expect(excludedPacket.contains("medical policy exception review"), "excluded packet should include the review reason")
    }

    @MainActor
    private static func advocateGuidanceTracksCoveragePosture() {
        let store = NavigatorStore()
        expect(store.advocateGuidanceItems.isEmpty, "advocate guidance should stay hidden until coverage is sourced")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        let conditionalItems = Dictionary(uniqueKeysWithValues: store.advocateGuidanceItems.map { ($0.id, $0) })
        expect(conditionalItems["coverage_language"]?.tone == .attention, "conditional coverage language should require attention")
        expect(conditionalItems["authorization_guardrail"]?.tone == .attention, "prior auth should require an authorization guardrail")
        expect(conditionalItems["authorization_guardrail"]?.detail.contains("Do not tell the caller they can schedule") == true, "prior auth guidance should avoid premature scheduling")
        expect(conditionalItems["source_anchor"]?.detail.contains("reviewed 2026-05-17") == true, "guidance source anchor should include review date")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("97161")
        ])

        let coveredItems = Dictionary(uniqueKeysWithValues: store.advocateGuidanceItems.map { ($0.id, $0) })
        expect(coveredItems["coverage_language"]?.tone == .positive, "covered result should use positive coverage language")
        expect(coveredItems["authorization_guardrail"]?.tone == .positive, "no prior auth should use positive authorization guidance")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])

        let excludedItems = Dictionary(uniqueKeysWithValues: store.advocateGuidanceItems.map { ($0.id, $0) })
        expect(excludedItems["coverage_language"]?.tone == .critical, "excluded result should use critical coverage language")
        expect(excludedItems["review_path"]?.detail.contains("Do not give a final denial script") == true, "excluded result should surface the review path guardrail")
        expect(excludedItems["source_anchor"]?.detail.contains("Molecular Pathology, section 9.4") == true, "excluded source should preserve the policy subsection")
    }

    @MainActor
    private static func advocateTalkTrackTranslatesCoverageIntoLiveCallLanguage() {
        let store = NavigatorStore()
        expect(store.advocateTalkTrack == nil, "talk track should stay hidden until coverage is sourced")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        guard let conditionalTrack = store.advocateTalkTrack else {
            expect(false, "conditional coverage should create a talk track")
            return
        }
        expect(conditionalTrack.status == .conditional, "conditional talk track should preserve coverage posture")
        expect(conditionalTrack.openingLine.contains("CPT 73721"), "conditional talk track should include the CPT code")
        expect(conditionalTrack.confirmationLine.contains("prior authorization"), "conditional talk track should name prior authorization")
        expect(conditionalTrack.nextStepLine.contains("scheduling should wait"), "conditional talk track should prevent premature scheduling")
        expect(conditionalTrack.copyActionTitle == "Copy Script", "active caller talk track should keep script copy label")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("97161")
        ])

        guard let coveredTrack = store.advocateTalkTrack else {
            expect(false, "covered result should create a talk track")
            return
        }
        expect(coveredTrack.status == .covered, "covered talk track should preserve covered posture")
        expect(coveredTrack.confirmationLine.contains("No prior authorization"), "covered talk track should surface the no-auth path")
        expect(coveredTrack.nextStepLine.contains("Document the source"), "covered talk track should still preserve source documentation")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])

        guard let excludedTrack = store.advocateTalkTrack else {
            expect(false, "excluded result should create a talk track")
            return
        }
        expect(excludedTrack.status == .excluded, "excluded talk track should preserve excluded posture")
        expect(excludedTrack.title == "Exception review script", "excluded talk track should use exception-review framing")
        expect(excludedTrack.openingLine.contains("usually not covered"), "excluded talk track should use member-facing exclusion language")
        expect(excludedTrack.confirmationLine.contains("Do not give final denial"), "excluded talk track should block final denial language before review")
        expect(excludedTrack.nextStepLine.contains("Clinical Review"), "excluded talk track should route to clinical review")
        expect(excludedTrack.nextStepLine.contains("before giving final denial"), "excluded talk track should avoid premature denial language")

        _ = store.queueRecommendedEscalation()
        guard let queuedExcludedTrack = store.advocateTalkTrack else {
            expect(false, "queued excluded result should keep a talk track")
            return
        }
        expect(queuedExcludedTrack.title == "Exception review queued script", "queued excluded talk track should reflect queued review state")
        expect(queuedExcludedTrack.confirmationLine.contains("Clinical Review is queued"), "queued excluded talk track should confirm the queued route")
        expect(queuedExcludedTrack.nextStepLine.contains("Append the note"), "queued excluded talk track should move the advocate to note append")
        expect(!queuedExcludedTrack.nextStepLine.contains("before giving final denial"), "queued excluded talk track should not keep stale queue-review instruction")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        _ = store.appendConfirmedCallNote()
        guard let excludedPacket = store.wrapUpPacketForCopy else {
            expect(false, "queued excluded talk track should expose packet before closeout")
            return
        }
        store.markWrapUpPacketCopied(excludedPacket)
        guard let closedTrack = store.advocateTalkTrack else {
            expect(false, "closed excluded case should keep a closeout cue")
            return
        }
        expect(closedTrack.isCloseout, "closed excluded talk track should switch to closeout mode")
        expect(closedTrack.title == "Case closeout cue", "closed excluded talk track should use closeout framing")
        expect(closedTrack.openingLine.contains("case is closed"), "closed excluded talk track should not keep the active caller script as the primary line")
        expect(closedTrack.confirmationLine.contains("Source and call note are preserved"), "closed excluded talk track should confirm the record is preserved")
        expect(closedTrack.nextStepLine.contains("Advance to"), "closed excluded talk track should move the advocate to queue advancement")
        expect(closedTrack.copyActionTitle == "Copy Recap", "closed talk track should use recap copy label")
    }

    @MainActor
    private static func talkTrackCopiedStateFollowsCaseLifecycle() {
        let store = NavigatorStore()
        expect(store.talkTrackForCopy == nil, "talk track copy text should start hidden")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        guard let talkTrack = store.talkTrackForCopy else {
            expect(false, "coverage should create copy-ready talk track text")
            return
        }

        expect(talkTrack.contains("Conditional coverage script"), "copy text should include the script title")
        expect(talkTrack.contains("Say: CPT 73721"), "copy text should include the Say line")
        expect(talkTrack.contains("Confirm: Confirm prior authorization"), "copy text should include the Confirm line")
        expect(talkTrack.contains("Next:"), "copy text should include the Next line")

        store.markTalkTrackCopied(talkTrack)
        expect(store.copiedTalkTrack == talkTrack, "copy confirmation should track the current talk track")

        store.markTalkTrackCopied("stale script")
        expect(store.copiedTalkTrack == nil, "copy confirmation should reject stale talk track text")

        store.markTalkTrackCopied(talkTrack)
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("97161")
        ])

        expect(store.copiedTalkTrack == nil, "coverage changes should clear stale talk track copy confirmation")
        expect(store.talkTrackForCopy?.contains("Covered service script") == true, "new coverage should expose the new talk track")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])
        let preQueueScript = store.talkTrackForCopy ?? ""
        expect(preQueueScript.contains("Exception review script"), "excluded copy text should start with review-pending script")
        expect(preQueueScript.contains("Do not give final denial"), "excluded copy text should include the denial-language guardrail")
        _ = store.queueRecommendedEscalation()
        let queuedScript = store.talkTrackForCopy ?? ""
        expect(queuedScript.contains("Exception review queued script"), "queued excluded copy text should update its title")
        expect(queuedScript.contains("Append the note"), "queued excluded copy text should move to note append")
        expect(!queuedScript.contains("Next: Queue Clinical Review"), "queued excluded copy text should drop the stale queue-review next step")

        _ = store.executeTool(name: NavigatorToolName.draftCallNote.rawValue, arguments: [:])
        _ = store.appendConfirmedCallNote()
        let appendedScript = store.talkTrackForCopy ?? ""
        expect(appendedScript.contains("Copy the final wrap-up packet before advancing"), "appended excluded copy text should move to packet copy before advance")
        expect(!appendedScript.contains("Append the note"), "appended excluded copy text should drop the stale note-append next step")

        guard let excludedPacket = store.wrapUpPacketForCopy else {
            expect(false, "queued and appended excluded case should expose a wrap-up packet")
            return
        }
        store.markWrapUpPacketCopied(excludedPacket)
        let copiedPacketScript = store.talkTrackForCopy ?? ""
        expect(copiedPacketScript.contains("Case closeout cue"), "copied-packet talk track should use closeout script title")
        expect(copiedPacketScript.contains("case is closed"), "copied-packet talk track copy should confirm closure")
        expect(copiedPacketScript.contains("Advance to"), "copied-packet talk track should move to the next routed call")
        expect(!copiedPacketScript.contains("Copy the final wrap-up packet"), "copied-packet talk track should not keep stale packet-copy instruction")
    }

    @MainActor
    private static func escalationRecommendationFollowsHighRiskCases() {
        let store = NavigatorStore()
        expect(store.escalationRecommendation == nil, "escalation recommendation should start hidden")
        expect(!store.canQueueEscalation, "escalation action should start disabled")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        expect(store.escalationRecommendation == nil, "conditional prior-auth result should not automatically require specialist review")
        expect(!store.canQueueEscalation, "conditional prior-auth result should not enable specialist review")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("97161")
        ])
        expect(store.escalationRecommendation == nil, "covered result should not recommend escalation")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])

        guard let recommendation = store.escalationRecommendation else {
            expect(false, "excluded result should recommend specialist review")
            return
        }

        expect(recommendation.route == "Clinical Review", "excluded review should route to clinical review")
        expect(store.canQueueEscalation, "excluded review should enable queue action before handoff")
        expect(store.caseActionTitle == "Clinical review recommended", "excluded case should make review the next best action")

        let transcriptCount = store.transcript.count
        let queued = store.queueRecommendedEscalation()
        expect(queued.ok, "recommended escalation should queue successfully")
        expect(queued.data["already_queued"]?.boolValue == false, "first escalation should not be marked already queued")
        expect(store.queuedEscalationReason == recommendation.reason, "queued escalation should persist the recommendation reason")
        expect(!store.canQueueEscalation, "queued escalation should disable duplicate queue action")
        expect(store.transcript.count == transcriptCount + 1, "queued escalation should append a handoff transcript line")
        expect(store.transcript.last?.text.contains("benefits specialist") == true, "handoff transcript should name the specialist connection")
        expect(store.auditEvents.first?.title == NavigatorToolName.escalateToHuman.rawValue, "queued escalation should be audited")
        expect(store.caseActionDetail.contains("handoff is queued"), "queued case should tell the advocate what remains")

        let repeated = store.queueRecommendedEscalation()
        expect(repeated.ok, "repeated escalation should remain safe")
        expect(repeated.data["already_queued"]?.boolValue == true, "repeated escalation should be idempotent")
        expect(store.transcript.count == transcriptCount + 1, "repeated escalation should not duplicate transcript handoff")

        store.selectProcedure("73721")
        expect(store.queuedEscalationReason == nil, "procedure changes should clear queued escalation")
        expect(store.escalationRecommendation == nil, "procedure changes should clear recommendation")
    }

    @MainActor
    private static func escalationHandoffCopiedStateFollowsCaseLifecycle() {
        let store = NavigatorStore()
        expect(store.escalationHandoffForCopy == nil, "handoff copy text should start hidden")
        expect(!store.canCopyEscalationHandoff, "handoff copy affordance should start disabled")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        expect(store.escalationHandoffForCopy == nil, "conditional prior-auth result should not expose a specialist handoff packet")
        expect(!store.canCopyEscalationHandoff, "conditional prior-auth result should keep handoff copy affordance disabled")

        store.selectMember("member_devon")
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])

        guard let handoff = store.escalationHandoffForCopy else {
            expect(false, "excluded result should expose a copy-ready specialist handoff packet")
            return
        }

        expect(handoff.contains("Clinical Review handoff"), "handoff should name the review route")
        expect(handoff.contains("Devon Chen"), "handoff should include the selected member")
        expect(handoff.contains("HCSC-944-019-771"), "handoff should include the synthetic member number")
        expect(handoff.contains("CPT 81479"), "handoff should include the selected service")
        expect(handoff.contains("Coverage: Excluded"), "handoff should include the coverage posture")
        expect(handoff.contains("Source:"), "handoff should include the source anchor")
        expect(handoff.contains("Guardrail: Do not give a final denial script"), "handoff should include the denial-language guardrail")
        expect(store.canCopyEscalationHandoff, "excluded result should enable handoff copy affordance")

        store.markEscalationHandoffCopied(handoff)
        expect(store.copiedEscalationHandoff == handoff, "copy confirmation should track the current handoff packet")
        expect(store.canCopyEscalationHandoff, "copied handoff should remain available while the review case is active")

        store.markEscalationHandoffCopied("stale handoff")
        expect(store.copiedEscalationHandoff == nil, "copy confirmation should reject stale handoff text")

        store.markEscalationHandoffCopied(handoff)
        store.selectProcedure("73721")
        expect(store.copiedEscalationHandoff == nil, "procedure changes should clear stale handoff copy confirmation")
        expect(store.escalationHandoffForCopy == nil, "routine coverage should hide the specialist handoff packet")
        expect(!store.canCopyEscalationHandoff, "routine coverage should disable handoff copy affordance")
    }

    @MainActor
    private static func memberAnswerSummarizesConditionalCoverage() {
        let store = NavigatorStore()
        _ = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-782-441-009")
        ])
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        let answer = store.memberAnswerText ?? ""
        expect(answer.contains("CPT 73721"), "member answer should include selected CPT code")
        expect(answer.contains("prior authorization"), "conditional member answer should mention prior authorization")
        expect(answer.contains("Source reviewed:"), "member answer should include source review language")
    }

    @MainActor
    private static func memberAnswerSummarizesExcludedCoverage() {
        let store = NavigatorStore()
        _ = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-944-019-771")
        ])
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("81479")
        ])

        let answer = store.memberAnswerText ?? ""
        expect(answer.contains("CPT 81479"), "excluded member answer should include selected CPT code")
        expect(answer.contains("usually not covered"), "excluded member answer should use member-facing coverage language")
        expect(answer.contains("medical policy exception"), "excluded member answer should mention the exception review path")
        expect(answer.contains("clinical review"), "excluded member answer should mention clinical review")
        expect(!answer.contains("Confirm prior authorization before the service date."), "excluded member answer should not sound like a routine prior-auth approval path")
        expect(answer.contains("Source reviewed:"), "excluded member answer should include source review language")
    }

    @MainActor
    private static func memberAnswerClearsWhenCaseResets() {
        let store = NavigatorStore()
        _ = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-782-441-009")
        ])
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        expect(store.memberAnswerText != nil, "member answer should exist after coverage lookup")

        store.resetDemo()
        expect(store.memberAnswerText == nil, "member answer should clear when demo resets")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        expect(store.memberAnswerText != nil, "member answer should return after a fresh coverage lookup")

        store.selectMember("member_jordan")
        expect(store.memberAnswerText == nil, "member answer should clear when routed call changes")
    }

    @MainActor
    private static func memberAnswerCopiedStateFollowsCaseLifecycle() {
        let store = NavigatorStore()
        expect(!store.canCopyMemberAnswer, "member answer copy affordance should start disabled")

        _ = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-782-441-009")
        ])
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])

        guard let answer = store.memberAnswerText else {
            expect(false, "member answer should exist before copy confirmation")
            return
        }
        expect(store.canCopyMemberAnswer, "member answer copy affordance should enable after coverage lookup")

        store.markMemberAnswerCopied(answer)
        expect(store.copiedMemberAnswer == answer, "copy confirmation should track the current answer")
        expect(store.canCopyMemberAnswer, "copied member answer should remain available while the same answer is active")

        store.markMemberAnswerCopied("stale answer")
        expect(store.copiedMemberAnswer == nil, "copy confirmation should reject stale answer text")

        store.markMemberAnswerCopied(answer)
        store.selectProcedure("97161")
        expect(store.copiedMemberAnswer == nil, "copy confirmation should clear when selected procedure changes")
        expect(!store.canCopyMemberAnswer, "member answer copy affordance should disable when selected procedure changes")
    }

    @MainActor
    private static func callNoteCopiedStateFollowsCaseLifecycle() {
        let store = NavigatorStore()
        expect(store.callNoteForCopy == nil, "call note copy target should start empty")

        store.callNoteDraft = "Synthetic draft note"
        expect(store.callNoteForCopy == "Synthetic draft note", "draft note should be available for copying")

        store.markCallNoteCopied("Synthetic draft note")
        expect(store.copiedCallNote == "Synthetic draft note", "copy confirmation should track the current draft note")

        store.markCallNoteCopied("Stale note")
        expect(store.copiedCallNote == nil, "copy confirmation should reject stale call note text")

        store.markCallNoteCopied("Synthetic draft note")
        _ = store.appendConfirmedCallNote()
        expect(store.callNoteForCopy == "Synthetic draft note", "appended note should become the canonical copy target")
        expect(store.copiedCallNote == "Synthetic draft note", "copy confirmation should survive append when the note text is unchanged")

        store.selectMember("member_jordan")
        expect(store.callNoteForCopy == nil, "member changes should clear call note copy target")
        expect(store.copiedCallNote == nil, "member changes should clear call note copy confirmation")
    }

    @MainActor
    private static func coverageLookupClearsStaleCallNote() {
        let store = NavigatorStore()
        _ = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-782-441-009")
        ])
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        store.callNoteDraft = "Stale MRI note"
        _ = store.appendConfirmedCallNote()
        store.markCallNoteCopied("Stale MRI note")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("97161")
        ])

        expect(store.coverageResult?.status == .covered, "fresh coverage lookup should still load the new coverage result")
        expect(store.callNoteDraft.isEmpty, "fresh coverage lookup should clear stale draft note")
        expect(store.appendedCallNotes.isEmpty, "fresh coverage lookup should clear stale appended note")
        expect(store.copiedCallNote == nil, "fresh coverage lookup should clear stale copied note confirmation")
    }

    @MainActor
    private static func toolLookupsClearStaleCaseState() {
        let store = NavigatorStore()
        _ = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-782-441-009")
        ])
        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("73721")
        ])
        store.callNoteDraft = "Synthetic note"
        _ = store.appendConfirmedCallNote()
        if let answer = store.memberAnswerText {
            store.markMemberAnswerCopied(answer)
        }
        if let note = store.callNoteForCopy {
            store.markCallNoteCopied(note)
        }

        _ = store.executeTool(name: NavigatorToolName.lookupMember.rawValue, arguments: [
            "member_number": .string("HCSC-551-220-114")
        ])

        expect(store.coverageResult == nil, "member lookup tool should clear stale coverage")
        expect(store.callNoteDraft.isEmpty, "member lookup tool should clear stale draft")
        expect(store.appendedCallNotes.isEmpty, "member lookup tool should clear stale appended notes")
        expect(store.copiedMemberAnswer == nil, "member lookup tool should clear stale copy confirmation")
        expect(store.copiedCallNote == nil, "member lookup tool should clear stale call note copy confirmation")

        _ = store.executeTool(name: NavigatorToolName.lookupCoverage.rawValue, arguments: [
            "procedure_code": .string("95810")
        ])
        store.callNoteDraft = "Synthetic note"
        _ = store.appendConfirmedCallNote()
        if let note = store.callNoteForCopy {
            store.markCallNoteCopied(note)
        }
        _ = store.executeTool(name: NavigatorToolName.searchProcedure.rawValue, arguments: [
            "query": .string("sleep study")
        ])

        expect(store.coverageResult == nil, "procedure search tool should clear stale coverage")
        expect(store.callNoteDraft.isEmpty, "procedure search tool should clear stale draft")
        expect(store.appendedCallNotes.isEmpty, "procedure search tool should clear stale appended notes")
        expect(store.copiedCallNote == nil, "procedure search tool should clear stale call note copy confirmation")
    }

    @MainActor
    private static func demoProgressStageRunsDuringScenario() async {
        let store = NavigatorStore()
        expect(store.demoStage == .idle, "demo stage should start idle")

        let task = Task {
            await store.runDemoScenario()
        }
        try? await Task.sleep(nanoseconds: 80_000_000)

        expect(store.isRunningDemo, "demo should expose running state while tool sequence is active")
        expect(store.demoStage != .idle && store.demoStage != .done, "demo stage should expose an in-progress tool phase")
        expect(store.caseActionTitle == store.demoStage.title, "case action should mirror active demo stage while running")

        await task.value

        expect(!store.isRunningDemo, "demo should clear running state after completion")
        expect(store.demoStage == .done, "demo stage should finish at done")
        expect(store.caseActionTitle == "Call note ready for confirmation", "completed demo should return to note confirmation action")

        store.selectMember("member_jordan")
        expect(store.demoStage == .idle, "changing routed call should reset demo stage")
    }

    @MainActor
    private static func demoScenarioUsesSelectedJordanCall() async {
        let store = NavigatorStore()
        store.selectMember("member_jordan")

        await store.runDemoScenario()

        expect(store.selectedMember?.id == "member_jordan", "Jordan demo should keep Jordan selected")
        expect(store.selectedProcedure?.code == "95810", "Jordan demo should select sleep study CPT 95810")
        expect(store.coverageResult?.procedureCode == "95810", "Jordan demo should load sleep study coverage")
        expect(store.callNoteDraft.contains("HCSC-551-220-114"), "Jordan note should use Jordan member number")
        expect(store.transcript.contains { $0.text.contains("overnight sleep study") }, "Jordan transcript should use sleep study caller line")
    }

    @MainActor
    private static func demoScenarioUsesSelectedDevonCall() async {
        let store = NavigatorStore()
        store.selectMember("member_devon")

        await store.runDemoScenario()

        expect(store.selectedMember?.id == "member_devon", "Devon demo should keep Devon selected")
        expect(store.selectedProcedure?.code == "81479", "Devon demo should select genetic panel CPT 81479")
        expect(store.coverageResult?.status == .excluded, "Devon demo should load excluded genetic panel result")
        expect(store.callNoteDraft.contains("HCSC-944-019-771"), "Devon note should use Devon member number")
        expect(store.callNoteDraft.contains("Clinical Review recommended"), "Devon note should preserve the clinical review path")
        expect(store.transcript.contains { $0.text.contains("broad genetic panel") }, "Devon transcript should use genetic panel caller line")
    }

    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        guard condition() else {
            fputs("Validation failed: \(message)\n", stderr)
            Foundation.exit(1)
        }
    }

    private static func readRepositoryFile(_ relativePath: String) -> String {
        let validationSource = URL(fileURLWithPath: #filePath)
        let repositoryRoot = validationSource
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let fileURL = repositoryRoot.appendingPathComponent(relativePath)

        do {
            return try String(contentsOf: fileURL, encoding: .utf8)
        } catch {
            fputs("Validation failed: could not read \(relativePath): \(error.localizedDescription)\n", stderr)
            Foundation.exit(1)
        }
    }
}
