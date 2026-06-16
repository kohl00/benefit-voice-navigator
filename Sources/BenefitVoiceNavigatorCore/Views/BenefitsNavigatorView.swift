import AppKit
import SwiftUI

struct BenefitsNavigatorView: View {
    @ObservedObject var store: NavigatorStore

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Color.clear
                            .frame(height: 0)
                            .id(JourneyAnchor.top)
                        caseSummary
                            .id(JourneyAnchor.caseSummary)
                        caseBriefingPanel
                            .id(JourneyAnchor.caseBriefing)
                        liveCallScriptPanel
                            .id(JourneyAnchor.workflow)
                        callDispositionPanel
                        workflowStrip(proxy: proxy)
                        caseCommandCenter
                            .id(JourneyAnchor.commandCenter)
                        memberAnswerPanel
                            .id(JourneyAnchor.memberAnswer)
                        wrapUpReadinessPanel
                            .id(JourneyAnchor.wrapUpReadiness)
                        evidenceChecklist
                            .id(JourneyAnchor.evidence)
                        advocateGuidancePanel
                            .id(JourneyAnchor.guidance)
                        escalationHandoffPanel
                            .id(JourneyAnchor.escalation)
                        sectionPicker(proxy: proxy)
                        procedureContext(proxy: proxy)
                            .id(JourneyAnchor.procedureSearch)
                        sectionContent
                            .id(JourneyAnchor.sectionContent)
                    }
                    .padding(20)
                }
                .onChange(of: store.appNavigationRequest?.id) { _, _ in
                    guard let request = store.appNavigationRequest,
                          let anchor = anchor(for: request.target)
                    else { return }
                    withAnimation(.easeInOut(duration: 0.22)) {
                        proxy.scrollTo(anchor, anchor: .top)
                    }
                }
            }
        }
        .background {
            LinearGradient(
                colors: [
                    Color(nsColor: .windowBackgroundColor),
                    Color.accentColor.opacity(0.035)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.accentColor.opacity(0.12))
                Image(systemName: "building.columns.fill")
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text("Benefits Navigator")
                    .font(.title2.weight(.semibold))
                Text(headerSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if store.shouldShowHeaderCoverageBadge, let result = store.coverageResult {
                CoverageBadge(status: result.status)
            }
            HeaderStatusPill(title: "Queue", value: store.routedCallQueueHeaderSummary, color: .blue)
            HeaderStatusPill(title: "Case", value: store.caseMilestone.title, color: milestoneColor)
            HeaderStatusPill(title: "Voice", value: store.voiceStatus.title, color: voiceStatusColor)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var caseSummary: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(store.selectedMember?.displayName ?? "No member selected")
                        .font(.title2.weight(.semibold))
                    Text(store.selectedMember?.memberNumber ?? "Select a routed call")
                        .font(.callout.monospaced())
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if let member = store.selectedMember {
                    StatusDotLabel(title: member.status, detail: "Effective \(member.effectiveDate)", color: .green)
                }
            }

            Divider()

            HStack(spacing: 10) {
                QueueStatusChip(
                    title: store.currentRoutedCallSummaryTitle,
                    value: store.currentRoutedCallSummary,
                    systemImage: store.currentRoutedCallSummaryIcon,
                    color: currentRoutedCallColor
                )

                QueueStatusChip(
                    title: "Up Next",
                    value: store.nextRoutedCallSummary,
                    systemImage: "arrow.right.circle",
                    color: nextRoutedCallColor
                )
            }

            RoutedQueueProgressStrip(
                summary: store.routedCallQueueProgressSummary,
                items: store.routedCallQueueProgressItems,
                onSelect: { item in
                    store.selectRoutedCallProgressItem(item.id)
                }
            )

            if let member = store.selectedMember {
                Divider()
                HStack(alignment: .top, spacing: 18) {
                    MetricBlock(title: "Plan", value: member.planName)
                    Divider()
                    MetricBlock(title: "Group", value: member.groupNumber)
                    Divider()
                    MetricBlock(title: "Relationship", value: member.relationship)
                    Divider()
                    MetricBlock(title: "Synthetic DOB", value: member.syntheticDOB)
                }
                .font(.subheadline)

            }
        }
        .padding(18)
        .panelStyle()
    }

    private var caseBriefingPanel: some View {
        CaseBriefingPanel(items: store.caseBriefingItems)
    }

    private func workflowStrip(proxy: ScrollViewProxy) -> some View {
        let steps = store.caseJourneySteps
        let columns = [
            GridItem(.adaptive(minimum: 118), spacing: 10, alignment: .leading)
        ]

        return LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
            ForEach(steps) { step in
                WorkflowStepView(step: step) {
                    focusJourneyStep(step, proxy: proxy)
                }
            }
        }
        .padding(14)
        .panelStyle()
    }

    private var caseCommandCenter: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(commandCenterColor.opacity(0.13))
                    Image(systemName: commandCenterIcon)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(commandCenterColor)
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Next Best Action")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(store.caseActionTitle)
                        .font(.title3.weight(.semibold))
                    Text(store.caseActionDetail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 10) {
                    HStack(spacing: 8) {
                        CaseFactPill(
                            title: "Service",
                            value: store.selectedServiceCodeSummary,
                            detail: store.selectedServiceContextSummary,
                            systemImage: "cross.case",
                            helpText: store.selectedServiceSummary
                        )
                        CaseFactPill(
                            title: "Auth",
                            value: store.authorizationCompactSummary,
                            detail: store.authorizationContextSummary,
                            systemImage: "signature",
                            helpText: store.authorizationSummary
                        )
                    }

                    if store.coverageResult != nil {
                        CaseFactPill(
                            title: "Source",
                            value: store.sourceCompactSummary,
                            detail: "Reviewed policy",
                            systemImage: "doc.text.magnifyingglass",
                            helpText: store.sourceReviewSummary
                        )
                    }

                    commandCenterActions
                }
            }

            CallControlSignalStrip(signals: store.callControlSignals)

            if let primaryVoicePrompt = store.primaryVoicePromptSuggestion {
                Divider()
                    .opacity(0.7)

                PrimaryVoiceCommandStrip(
                    suggestion: primaryVoicePrompt,
                    receipt: store.lastVoicePromptRehearsal,
                    isRunningDemo: store.isRunningDemo,
                    onRehearse: rehearsePrimaryVoicePrompt
                )
            }

            CaseActionReceiptStrip(items: store.caseActionReceiptItems)
        }
        .padding(16)
        .panelStyle()
    }

    @ViewBuilder
    private var commandCenterActions: some View {
        if let packet = store.wrapUpPacketForCopy {
            let isCopied = store.copiedWrapUpPacket == packet
            HStack(spacing: 8) {
                Button {
                    copyWrapUpPacket(packet)
                } label: {
                    Label(
                        isCopied ? "Copied" : "Copy Packet",
                        systemImage: isCopied ? "checkmark.circle.fill" : "doc.on.doc"
                    )
                    .frame(minWidth: 124)
                }
                .buttonStyle(.borderedProminent)
                .tint(isCopied ? .green : .accentColor)
                .help("Copy the final wrap-up packet")
                .accessibilityLabel(isCopied ? "Copied" : "Copy Packet")
                .accessibilityIdentifier("commandCenterCopyPacketButton")

                Button {
                    Task { await store.performPrimaryCaseAction() }
                } label: {
                    Label("Next Routed Call", systemImage: "arrow.right.square")
                        .frame(minWidth: 132)
                }
                .buttonStyle(.bordered)
                .disabled(!store.canAdvanceRoutedCall)
                .help(store.primaryCaseActionHelp)
            }
        } else if let handoff = store.escalationHandoffForCopy {
            let isCopied = store.copiedEscalationHandoff == handoff
            HStack(spacing: 8) {
                Button {
                    Task { await store.performPrimaryCaseAction() }
                } label: {
                    Label(store.primaryCaseActionTitle, systemImage: store.primaryCaseActionIcon)
                        .frame(minWidth: 136)
                }
                .buttonStyle(.borderedProminent)
                .tint(primaryCaseActionTint)
                .disabled(store.isRunningDemo)
                .help(store.primaryCaseActionHelp)

                Button {
                    copyEscalationHandoff(handoff)
                } label: {
                    Label(
                        isCopied ? "Copied" : "Copy Handoff",
                        systemImage: isCopied ? "checkmark.circle.fill" : "doc.on.doc"
                    )
                    .frame(minWidth: 124)
                }
                .buttonStyle(.bordered)
                .tint(isCopied ? .green : .accentColor)
                .help("Copy the specialist handoff packet")
                .accessibilityLabel(isCopied ? "Copied" : "Copy Handoff")
                .accessibilityIdentifier("commandCenterCopyHandoffButton")
            }
        } else if let answer = store.memberAnswerText {
            let isCopied = store.copiedMemberAnswer == answer
            HStack(spacing: 8) {
                Button {
                    Task { await store.performPrimaryCaseAction() }
                } label: {
                    Label(store.primaryCaseActionTitle, systemImage: store.primaryCaseActionIcon)
                        .frame(minWidth: 136)
                }
                .buttonStyle(.borderedProminent)
                .tint(primaryCaseActionTint)
                .disabled(store.isRunningDemo)
                .help(store.primaryCaseActionHelp)

                Button {
                    copyAnswer(answer)
                } label: {
                    Label(
                        isCopied ? "Copied" : "Copy Answer",
                        systemImage: isCopied ? "checkmark.circle.fill" : "doc.on.doc"
                    )
                    .frame(minWidth: 124)
                }
                .buttonStyle(.bordered)
                .tint(isCopied ? .green : .accentColor)
                .help("Copy the member-facing answer")
                .accessibilityLabel(isCopied ? "Copied" : "Copy Answer")
                .accessibilityIdentifier("commandCenterCopyAnswerButton")
            }
        } else {
            Button {
                Task { await store.performPrimaryCaseAction() }
            } label: {
                Label(store.primaryCaseActionTitle, systemImage: store.primaryCaseActionIcon)
                    .frame(minWidth: 148)
            }
            .buttonStyle(.borderedProminent)
            .tint(primaryCaseActionTint)
            .disabled(store.isRunningDemo)
            .help(store.primaryCaseActionHelp)
        }
    }

    private var wrapUpReadinessPanel: some View {
        let packet = store.wrapUpPacketForCopy
        return WrapUpReadinessPanel(
            title: store.wrapUpReadinessTitle,
            detail: store.wrapUpReadinessDetail,
            readyCount: store.wrapUpReadinessReadyCount,
            items: store.wrapUpReadinessItems,
            packet: packet,
            isPacketCopied: packet != nil && store.copiedWrapUpPacket == packet,
            onCopyPacket: copyWrapUpPacket
        )
    }

    @ViewBuilder
    private var callDispositionPanel: some View {
        if let primaryItem = store.primaryCallDispositionItem {
            CallDispositionPanel(
                primaryItem: primaryItem,
                supportingItems: store.supportingCallDispositionItems,
                summary: store.callDispositionActionSummary
            )
        }
    }

    @ViewBuilder
    private var evidenceChecklist: some View {
        let checks = store.caseEvidenceChecks
        if !checks.isEmpty {
            EvidenceChecklistPanel(checks: checks)
        }
    }

    @ViewBuilder
    private var advocateGuidancePanel: some View {
        let items = store.advocateGuidanceItems
        if !items.isEmpty {
            AdvocateGuidancePanel(items: items)
        }
    }

    @ViewBuilder
    private var escalationHandoffPanel: some View {
        if let recommendation = store.escalationRecommendation,
           let handoff = store.escalationHandoffForCopy {
            EscalationHandoffPanel(
                recommendation: recommendation,
                isQueued: store.queuedEscalationReason != nil,
                isCopied: store.copiedEscalationHandoff == handoff,
                onQueue: {
                    store.queueRecommendedEscalation()
                },
                onCopy: {
                    copyEscalationHandoff(handoff)
                }
            )
        }
    }

    @ViewBuilder
    private var memberAnswerPanel: some View {
        if let answer = store.memberAnswerText,
           let result = store.coverageResult {
            MemberAnswerCard(
                answer: answer,
                status: result.status,
                authorizationSummary: store.authorizationSummary,
                authorizationDisplay: store.authorizationCompactSummary,
                priorAuthorizationRequired: result.priorAuthorizationRequired,
                isCopied: store.copiedMemberAnswer == answer,
                onCopy: {
                    copyAnswer(answer)
                }
            )
        }
    }

    @ViewBuilder
    private var liveCallScriptPanel: some View {
        if let talkTrack = store.advocateTalkTrack,
           let copyText = store.talkTrackForCopy {
            LiveCallScriptPanel(
                talkTrack: talkTrack,
                isCopied: store.copiedTalkTrack == copyText,
                nextActionDetail: store.caseActionDetail,
                nextActionSystemImage: contextualNextActionSystemImage,
                nextActionColor: contextualNextActionTint,
                nextActionButtonTitle: liveCallScriptNextActionButtonTitle,
                isNextActionDisabled: isContextualNextActionDisabled,
                onNextAction: performContextualNextAction,
                onCopy: {
                    copyTalkTrack(copyText)
                }
            )
        }
    }

    private func sectionPicker(proxy: ScrollViewProxy) -> some View {
        Picker(
            "Section",
            selection: Binding(
                get: { store.activeSection },
                set: { section in
                    store.activeSection = section
                    withAnimation(.easeInOut(duration: 0.22)) {
                        proxy.scrollTo(JourneyAnchor.sectionContent, anchor: .top)
                    }
                }
            )
        ) {
            ForEach(BenefitSection.allCases) { section in
                Label(section.title, systemImage: section.systemImage)
                    .tag(section)
            }
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder
    private func procedureContext(proxy: ScrollViewProxy) -> some View {
        if store.activeSection == .overview || store.activeSection == .eligibility {
            procedureSearch
        } else if let procedure = store.selectedProcedure {
            SelectedServiceContextPanel(
                procedure: procedure,
                routedProcedure: store.routedProcedure,
                isMatched: store.selectedProcedureMatchesRoutedCall,
                onShowSearch: {
                    store.activeSection = .overview
                    withAnimation(.easeInOut(duration: 0.22)) {
                        proxy.scrollTo(JourneyAnchor.procedureSearch, anchor: .top)
                    }
                },
                onRestore: {
                    store.restoreRoutedProcedure()
                }
            )
        } else {
            procedureSearch
        }
    }

    private var procedureSearch: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Procedure Search", systemImage: "magnifyingglass")
                    .font(.headline)
                Spacer()
                Text("\(store.filteredProcedures.count) matches")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                if store.hasProcedureSearchQuery {
                    Button {
                        store.clearProcedureSearch()
                    } label: {
                        Label("Clear", systemImage: "xmark.circle")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Clear procedure search")
                }
                if let procedure = store.selectedProcedure {
                    Text("\(procedure.codeSystem) \(procedure.code)")
                        .font(.callout.monospaced().weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.secondary.opacity(0.10)))
                }
            }

            TextField("Search by CPT, procedure name, or caller phrase", text: $store.searchText)
                .textFieldStyle(.roundedBorder)

            if let routedProcedure = store.routedProcedure {
                RoutedProcedureBar(
                    procedure: routedProcedure,
                    isMatched: store.selectedProcedureMatchesRoutedCall,
                    onRestore: {
                        store.restoreRoutedProcedure()
                    }
                )
            }

            if store.filteredProcedures.isEmpty {
                ProcedureSearchEmptyState(
                    query: store.searchText,
                    routedProcedure: store.routedProcedure,
                    onClear: {
                        store.clearProcedureSearch()
                    },
                    onRestore: {
                        store.restoreRoutedProcedure()
                    }
                )
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 10)], spacing: 10) {
                    ForEach(store.filteredProcedures) { procedure in
                        Button {
                            store.selectProcedure(procedure.code)
                        } label: {
                            ProcedureCard(
                                procedure: procedure,
                                isSelected: store.selectedProcedureCode == procedure.code
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(16)
        .panelStyle()
    }

    @ViewBuilder
    private var sectionContent: some View {
        switch store.activeSection {
        case .overview:
            overviewContent
        case .eligibility:
            eligibilityContent
        case .coverage:
            coverageContent
        case .exclusions:
            inclusionsExclusionsContent
        case .notes:
            notesContent
        case .authorization:
            authorizationContent
        }
    }

    private var overviewContent: some View {
        DetailPanel(title: "Advocate Brief", systemImage: "target") {
            Text(store.selectedMember?.callReason ?? "Select a routed call.")
                .font(.body)
            if let procedure = store.selectedProcedure {
                Text("Selected service: \(procedure.codeSystem) \(procedure.code), \(procedure.name).")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var eligibilityContent: some View {
        DetailPanel(title: "Eligibility", systemImage: "person.text.rectangle") {
            if let member = store.selectedMember {
                Text("\(member.displayName) is active on \(member.planName).")
                Text("Member number: \(member.memberNumber)")
                    .font(.body.monospaced())
                    .foregroundStyle(.secondary)
            } else {
                Text("No member selected.")
            }
        }
    }

    private var coverageContent: some View {
        DetailPanel(title: "Coverage Result", systemImage: "checklist.checked") {
            if let result = store.coverageResult {
                CoverageDecisionCard(result: result)
                SourceLine(result: result)
                sectionActionTray
            } else {
                Text("Run a coverage lookup to populate this section.")
                    .foregroundStyle(.secondary)
                sectionActionTray
            }
        }
    }

    private var inclusionsExclusionsContent: some View {
        DetailPanel(title: "Inclusions And Exclusions", systemImage: "nosign") {
            if let result = store.coverageResult {
                TwoColumnBullets(leftTitle: "Included", leftItems: result.inclusions, rightTitle: "Excluded", rightItems: result.exclusions)
                SourceLine(result: result)
                sectionActionTray
            } else {
                Text("No coverage result is loaded.")
                    .foregroundStyle(.secondary)
                sectionActionTray
            }
        }
    }

    private var notesContent: some View {
        DetailPanel(title: "Plan Notes", systemImage: "note.text") {
            if let result = store.coverageResult {
                BulletList(items: result.notes)
                SourceLine(result: result)
                if !store.callNoteDraft.isEmpty {
                    Divider()
                    HStack {
                        Text(store.appendedCallNotes.isEmpty ? "Draft Call Note" : "Call Note")
                            .font(.headline)
                        Spacer()
                        if let note = store.callNoteForCopy {
                            Button {
                                copyCallNote(note)
                            } label: {
                                Label(store.copiedCallNote == note ? "Copied" : "Copy", systemImage: store.copiedCallNote == note ? "checkmark.circle.fill" : "doc.on.doc")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .tint(store.copiedCallNote == note ? .green : .accentColor)
                        }
                    }
                    Text(store.callNoteDraft)
                        .font(.body.monospaced())
                        .textSelection(.enabled)
                    sectionActionTray
                } else {
                    sectionActionTray
                }
            } else {
                Text("Plan notes appear after a coverage lookup.")
                    .foregroundStyle(.secondary)
                sectionActionTray
            }
        }
    }

    private var authorizationContent: some View {
        DetailPanel(title: "Authorization", systemImage: "signature") {
            if let result = store.coverageResult {
                StatusDotLabel(
                    title: result.priorAuthorizationRequired ? "Prior authorization required" : "Prior authorization not required",
                    detail: result.priorAuthorizationRequired ? "Provider authorization must be confirmed before scheduling." : "No authorization gate is present for the selected service.",
                    color: result.priorAuthorizationRequired ? .orange : .green
                )
                BulletList(items: result.notes)
                sectionActionTray
            } else {
                Text("Authorization details appear after coverage lookup.")
                    .foregroundStyle(.secondary)
                sectionActionTray
            }
        }
    }

    private var headerSubtitle: String {
        store.workspaceHeaderSubtitle
    }

    private var milestoneColor: Color {
        store.caseMilestone.color
    }

    private var commandCenterColor: Color {
        if store.canQueueEscalation { return .red }
        if store.queuedEscalationReason != nil { return .green }
        return store.isRunningDemo ? .blue : milestoneColor
    }

    private var commandCenterIcon: String {
        if store.canQueueEscalation {
            return store.escalationRecommendation?.systemImage ?? "person.crop.circle.badge.exclamationmark"
        }
        if store.queuedEscalationReason != nil { return "checkmark.seal.fill" }
        return store.isRunningDemo ? store.demoStage.systemImage : store.caseMilestone.systemImage
    }

    private var primaryCaseActionTint: Color {
        switch store.primaryCaseActionKind {
        case .queueReview: .red
        case .appendNote: .green
        case .nextRoutedCall: .blue
        case .runBenefitsCheck: .accentColor
        }
    }

    private var pendingContextualWrapUpPacket: String? {
        guard let packet = store.wrapUpPacketForCopy,
              store.copiedWrapUpPacket != packet else {
            return nil
        }
        return packet
    }

    private var contextualNextActionSystemImage: String {
        pendingContextualWrapUpPacket == nil ? store.primaryCaseActionIcon : store.wrapUpPacketActionIcon
    }

    private var contextualNextActionTint: Color {
        pendingContextualWrapUpPacket == nil ? primaryCaseActionTint : .accentColor
    }

    private var sectionActionButtonTitle: String {
        pendingContextualWrapUpPacket == nil ? store.primaryCaseActionTitle : store.wrapUpPacketActionTitle
    }

    private var liveCallScriptNextActionButtonTitle: String? {
        if pendingContextualWrapUpPacket != nil {
            return store.wrapUpPacketActionTitle
        }
        switch store.primaryCaseActionKind {
        case .queueReview, .appendNote, .nextRoutedCall:
            return store.primaryCaseActionTitle
        case .runBenefitsCheck:
            return nil
        }
    }

    private var isContextualNextActionDisabled: Bool {
        if pendingContextualWrapUpPacket != nil {
            return store.isRunningDemo
        }
        return !store.canPerformPrimaryCaseAction
    }

    private var sectionActionTray: some View {
        ContextualActionTray(
            title: store.caseActionTitle,
            detail: store.caseActionDetail,
            systemImage: contextualNextActionSystemImage,
            color: contextualNextActionTint,
            buttonTitle: sectionActionButtonTitle,
            isDisabled: isContextualNextActionDisabled,
            help: pendingContextualWrapUpPacket == nil ? store.primaryCaseActionHelp : store.wrapUpPacketActionHelp,
            onAction: performContextualNextAction
        )
    }

    private func focusJourneyStep(_ step: CaseJourneyStep, proxy: ScrollViewProxy) {
        _ = store.focusCaseJourneyStep(step.id)
        withAnimation(.easeInOut(duration: 0.22)) {
            proxy.scrollTo(anchor(for: step.id), anchor: .top)
        }
    }

    private func anchor(for stepID: String) -> JourneyAnchor {
        switch stepID {
        case "member", "queue":
            return .caseSummary
        case "service":
            return .procedureSearch
        case "review", "packet":
            return .wrapUpReadiness
        case "coverage", "note":
            return .sectionContent
        default:
            return .commandCenter
        }
    }

    private func anchor(for target: AppNavigationTarget) -> JourneyAnchor? {
        switch target {
        case .top:
            return .top
        case .caseSummary:
            return .caseSummary
        case .caseBriefing:
            return .caseBriefing
        case .workflow:
            return .workflow
        case .commandCenter:
            return .commandCenter
        case .memberAnswer:
            return .memberAnswer
        case .wrapUp:
            return .wrapUpReadiness
        case .evidence:
            return .evidence
        case .guidance:
            return .guidance
        case .escalation:
            return .escalation
        case .procedureSearch:
            return .procedureSearch
        case .sectionContent:
            return .sectionContent
        case .transcript, .audit:
            return nil
        }
    }

    private var voiceStatusColor: Color {
        switch store.voiceStatus {
        case .idle: .secondary
        case .mock: .blue
        case .connecting: .orange
        case .live: .green
        case .failed: .red
        }
    }

    private var nextRoutedCallColor: Color {
        guard let nextMember = store.nextRoutedMember else {
            return .secondary
        }
        return store.routedCallTriage(for: nextMember).coverageStatus?.color ?? .secondary
    }

    private var currentRoutedCallColor: Color {
        guard let selectedMember = store.selectedMember else {
            return .secondary
        }
        return store.isRoutedCallClosed(selectedMember) ? .green : .accentColor
    }

    private func performContextualNextAction() {
        if let packet = pendingContextualWrapUpPacket {
            copyWrapUpPacket(packet)
            return
        }
        Task { await store.performPrimaryCaseAction() }
    }

    private func copyAnswer(_ answer: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(answer, forType: .string)
        store.markMemberAnswerCopied(answer)
    }

    private func copyCallNote(_ note: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(note, forType: .string)
        store.markCallNoteCopied(note)
    }

    private func copyTalkTrack(_ talkTrack: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(talkTrack, forType: .string)
        store.markTalkTrackCopied(talkTrack)
    }

    private func copyEscalationHandoff(_ handoff: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(handoff, forType: .string)
        store.markEscalationHandoffCopied(handoff)
    }

    private func copyWrapUpPacket(_ packet: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(packet, forType: .string)
        store.markWrapUpPacketCopied(packet)
    }

    private func rehearsePrimaryVoicePrompt() {
        guard let result = store.rehearsePrimaryVoicePromptSuggestion() else { return }
        if let pasteboardString = result.pasteboardString {
            copyWrapUpPacket(pasteboardString)
        }
    }
}

private enum JourneyAnchor: Hashable {
    case top
    case caseSummary
    case caseBriefing
    case workflow
    case commandCenter
    case memberAnswer
    case wrapUpReadiness
    case evidence
    case guidance
    case escalation
    case procedureSearch
    case sectionContent
}

private struct HeaderStatusPill: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            VStack(alignment: .leading, spacing: 1) {
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.caption.weight(.semibold))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Capsule().fill(.thinMaterial))
        .overlay(Capsule().stroke(Color.secondary.opacity(0.14)))
    }
}

private struct CaseFactPill: View {
    let title: String
    let value: String
    let detail: String
    let systemImage: String
    let helpText: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 14)
            VStack(alignment: .leading, spacing: 1) {
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(width: 168, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.12))
        )
        .help(helpText)
    }
}

private struct PrimaryVoiceCommandStrip: View {
    let suggestion: VoicePromptSuggestion
    let receipt: VoicePromptRehearsalReceipt?
    let isRunningDemo: Bool
    let onRehearse: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.accentColor.opacity(0.12))
                Image(systemName: suggestion.systemImage)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Voice Shortcut")
                        .font(.caption.weight(.semibold))
                    Text(suggestion.title.uppercased())
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }

                Text("\"\(suggestion.phrase)\"")
                    .font(.callout)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                if let receipt {
                    Label(
                        receipt.responseText,
                        systemImage: receipt.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                    )
                    .font(.caption)
                    .foregroundStyle(receipt.ok ? .green : .orange)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 10)

            Button {
                onRehearse()
            } label: {
                Label("Test Command", systemImage: "play.circle.fill")
                    .frame(minWidth: 116)
            }
            .buttonStyle(.bordered)
            .disabled(isRunningDemo)
            .help("Test this suggested voice command with mock Benefits Navigator tools")
            .accessibilityLabel("Test primary voice command")
        }
        .accessibilityElement(children: .contain)
    }
}

private struct CallControlSignalStrip: View {
    let signals: [CallControlSignal]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(signals.indices, id: \.self) { index in
                CallControlSignalCell(signal: signals[index])
                    .frame(maxWidth: .infinity, alignment: .leading)

                if index < signals.count - 1 {
                    Divider()
                        .padding(.vertical, 4)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.12))
        )
        .accessibilityElement(children: .contain)
    }
}

private struct CallControlSignalCell: View {
    let signal: CallControlSignal

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .fill(signal.status.color.opacity(0.13))
                Image(systemName: signal.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(signal.status.color)
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(signal.title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(signal.value)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(signal.status.color)
                    .lineLimit(1)

                Text(signal.detail)
                    .font(.caption2)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 8)
        .help("\(signal.title): \(signal.value). \(signal.detail)")
    }
}

private struct CaseBriefingPanel: View {
    let items: [CaseBriefingItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label("Case Briefing", systemImage: "person.text.rectangle")
                    .font(.headline)
            }

            HStack(alignment: .top, spacing: 0) {
                ForEach(items.indices, id: \.self) { index in
                    let item = items[index]
                    CaseBriefingSegment(item: item)
                        .frame(maxWidth: .infinity, alignment: .topLeading)

                    if index < items.count - 1 {
                        Divider()
                            .frame(height: 76)
                            .padding(.horizontal, 12)
                    }
                }
            }
        }
        .padding(16)
        .panelStyle()
    }
}

private struct CaseBriefingSegment: View {
    let item: CaseBriefingItem

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(item.tone.color.opacity(0.13))
                Image(systemName: item.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(item.tone.color)
            }
            .frame(width: 30, height: 30)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(item.tone.color)
                    .lineLimit(1)

                Text(item.detail)
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .help("\(item.title): \(item.detail)")
    }
}

private struct CaseActionReceiptStrip: View {
    let items: [CaseActionReceiptItem]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(items) { item in
                CaseActionReceiptPill(item: item)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

private struct CaseActionReceiptPill: View {
    let item: CaseActionReceiptItem

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .fill(item.status.color.opacity(0.12))
                Image(systemName: item.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(item.status.color)
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(item.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Text(item.status.title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(item.status.color)
                        .lineLimit(1)
                }

                Text(item.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 50, alignment: .topLeading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(item.status.color.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(item.status.color.opacity(0.16))
        )
        .help("\(item.title): \(item.detail)")
    }
}

private struct QueueStatusChip: View {
    let title: String
    let value: String
    let systemImage: String
    let color: Color

    var body: some View {
        HStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .fill(color.opacity(0.12))
                Image(systemName: systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(color.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(color.opacity(0.16))
        )
    }
}

private struct RoutedQueueProgressStrip: View {
    let summary: String
    let items: [RoutedCallQueueProgressItem]
    let onSelect: (RoutedCallQueueProgressItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Label("Queue Progress", systemImage: "list.bullet.rectangle.portrait")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(summary)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
            }

            HStack(spacing: 5) {
                ForEach(items) { item in
                    RoutedQueueProgressSegment(
                        item: item,
                        color: segmentColor(for: item),
                        helpText: segmentHelp(for: item),
                        onSelect: {
                            onSelect(item)
                        }
                    )
                }
            }
            .accessibilityLabel("Queue progress \(summary)")
        }
    }

    private func segmentColor(for item: RoutedCallQueueProgressItem) -> Color {
        if item.isClosed {
            return .green
        }
        return item.isSelected ? Color.accentColor : .secondary
    }

    private func segmentHelp(for item: RoutedCallQueueProgressItem) -> String {
        let state = item.isClosed ? "closed" : "open"
        return "\(item.position). \(item.memberName), \(state)"
    }
}

private struct RoutedQueueProgressSegment: View {
    let item: RoutedCallQueueProgressItem
    let color: Color
    let helpText: String
    let onSelect: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: onSelect) {
            RoundedRectangle(cornerRadius: 4)
                .fill(color.opacity(segmentOpacity))
                .frame(maxWidth: .infinity, minHeight: 9, maxHeight: 9)
                .overlay {
                    if item.isSelected {
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color.accentColor, lineWidth: 1.5)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
        .padding(.vertical, 3)
        .onHover { isHovering = $0 }
        .help("Show \(helpText)")
        .accessibilityLabel("Show routed call \(helpText)")
    }

    private var segmentOpacity: Double {
        if isHovering { return item.isClosed ? 0.88 : 0.68 }
        return item.isClosed ? 0.72 : 0.48
    }
}

private struct EvidenceChecklistPanel: View {
    let checks: [CaseEvidenceCheck]

    private let columns = [
        GridItem(.adaptive(minimum: 150), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label("Case Evidence", systemImage: "checklist.checked")
                    .font(.headline)
                Spacer()
                Text("\(readyCount) of \(checks.count) clear")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(checks) { check in
                    EvidenceCheckCard(check: check)
                }
            }
        }
        .padding(16)
        .panelStyle()
    }

    private var readyCount: Int {
        checks.filter { $0.status == .ready }.count
    }
}

private struct WrapUpReadinessPanel: View {
    let title: String
    let detail: String
    let readyCount: Int
    let items: [WrapUpReadinessItem]
    let packet: String?
    let isPacketCopied: Bool
    let onCopyPacket: (String) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 162), spacing: 12)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(primaryColor.opacity(0.13))
                    Image(systemName: primaryIcon)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(primaryColor)
                }
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline)
                    Text(detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 12)

                HStack(spacing: 8) {
                    if let packet {
                        Button {
                            onCopyPacket(packet)
                        } label: {
                            Label(
                                isPacketCopied ? "Copied" : "Copy Packet",
                                systemImage: isPacketCopied ? "checkmark.circle.fill" : "doc.on.doc"
                            )
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(isPacketCopied ? .green : .accentColor)
                        .help("Copy the final wrap-up packet")
                        .accessibilityLabel(isPacketCopied ? "Copied" : "Copy Packet")
                        .accessibilityIdentifier("wrapUpReadinessCopyPacketButton")
                    }

                    Text("\(readyCount)/\(items.count) ready")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(primaryColor)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(primaryColor.opacity(0.12)))
                }
            }

            HStack(spacing: 4) {
                ForEach(items) { item in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(item.status.color)
                        .frame(height: 5)
                        .accessibilityLabel("\(item.title): \(item.status.title)")
                }
            }

            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(items) { item in
                    WrapUpReadinessRow(item: item)
                }
            }
        }
        .padding(16)
        .panelStyle()
    }

    private var primaryColor: Color {
        if items.contains(where: { $0.status == .actionNeeded }) { return .orange }
        if items.allSatisfy({ $0.status == .ready }) { return .green }
        return .blue
    }

    private var primaryIcon: String {
        if items.contains(where: { $0.status == .actionNeeded }) { return "exclamationmark.triangle.fill" }
        if items.allSatisfy({ $0.status == .ready }) { return "checkmark.seal.fill" }
        return "arrow.right.circle.fill"
    }
}

private struct CallDispositionPanel: View {
    let primaryItem: CallDispositionItem
    let supportingItems: [CallDispositionItem]
    let summary: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label("Call Disposition", systemImage: "checklist.checked")
                    .font(.headline)
                Spacer()
                Text(summary)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            HStack(alignment: .top, spacing: 14) {
                CallDispositionAnswerBlock(item: primaryItem)
                    .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)

                if !supportingItems.isEmpty {
                    Divider()
                        .frame(height: 116)

                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(supportingItems.indices, id: \.self) { index in
                            let item = supportingItems[index]
                            CallDispositionStatusRow(item: item)

                            if index < supportingItems.count - 1 {
                                Divider()
                                    .opacity(0.7)
                            }
                        }
                    }
                    .frame(width: 250, alignment: .topLeading)
                }
            }
        }
        .padding(16)
        .panelStyle()
    }
}

private struct CallDispositionAnswerBlock: View {
    let item: CallDispositionItem

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(item.status.color.opacity(0.13))
                Image(systemName: item.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(item.status.color)
            }
            .frame(width: 30, height: 30)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(item.value)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(item.status.color)
                    .lineLimit(1)

                Text(item.detail)
                    .font(.callout)
                    .foregroundStyle(.primary)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .help("\(item.title): \(item.value). \(item.detail)")
    }
}

private struct CallDispositionStatusRow: View {
    let item: CallDispositionItem

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: item.systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(item.status.color)
                .frame(width: 16, height: 16)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(item.title.uppercased())
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Text(item.value)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(item.status.color)
                        .lineLimit(1)
                }

                Text(item.detail)
                    .font(.caption2)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .help("\(item.title): \(item.value). \(item.detail)")
    }
}

private struct WrapUpReadinessRow: View {
    let item: WrapUpReadinessItem

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            ZStack {
                Circle()
                    .fill(item.status.color.opacity(0.13))
                Image(systemName: item.status.icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(item.status.color)
            }
            .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(item.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    Text(item.status.title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(item.status.color)
                        .lineLimit(1)
                }

                Text(item.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
    }
}

private struct EvidenceCheckCard: View {
    let check: CaseEvidenceCheck

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .fill(check.status.color.opacity(0.12))
                Image(systemName: check.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(check.status.color)
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 3) {
                Text(check.title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Text(check.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 66, alignment: .topLeading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(check.status.color.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(check.status.color.opacity(0.16))
        )
    }
}

private struct AdvocateGuidancePanel: View {
    let items: [AdvocateGuidanceItem]

    private let columns = [
        GridItem(.adaptive(minimum: 180), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Label("Advocate Guidance", systemImage: "person.badge.shield.checkmark")
                    .font(.headline)
                Spacer()
                Text("\(items.count) points")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(items) { item in
                    AdvocateGuidanceCard(item: item)
                }
            }
        }
        .padding(16)
        .panelStyle()
    }
}

private struct AdvocateGuidanceCard: View {
    let item: AdvocateGuidanceItem

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(item.tone.color.opacity(0.13))
                    Image(systemName: item.systemImage)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(item.tone.color)
                }
                .frame(width: 28, height: 28)

                Text(item.title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }

            Text(item.detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(item.tone.color.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(item.tone.color.opacity(0.18))
        )
    }
}

private struct EscalationHandoffPanel: View {
    let recommendation: EscalationRecommendation
    let isQueued: Bool
    let isCopied: Bool
    let onQueue: () -> Void
    let onCopy: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(statusColor.opacity(0.13))
                Image(systemName: isQueued ? "checkmark.seal.fill" : recommendation.systemImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(statusColor)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 5) {
                Text(isQueued ? "Review handoff queued" : recommendation.title)
                    .font(.headline)
                Text(isQueued ? "The synthetic case is ready for specialist follow-up after note append." : recommendation.detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            VStack(alignment: .trailing, spacing: 8) {
                Label(recommendation.route, systemImage: "arrow.triangle.branch")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(statusColor.opacity(0.12)))

                HStack(spacing: 8) {
                    Button {
                        onCopy()
                    } label: {
                        Label(isCopied ? "Copied" : "Copy Handoff", systemImage: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                    .tint(isCopied ? .green : statusColor)

                    Button {
                        onQueue()
                    } label: {
                        Label(isQueued ? "Queued" : "Queue Review", systemImage: isQueued ? "checkmark.circle.fill" : "person.crop.circle.badge.plus")
                            .frame(minWidth: 126)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(statusColor)
                    .disabled(isQueued)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(statusColor.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(statusColor.opacity(0.18))
        )
    }

    private var statusColor: Color {
        isQueued ? .green : .red
    }
}

private struct MetricBlock: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct StatusDotLabel: View {
    let title: String
    let detail: String
    let color: Color

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(color)
                .frame(width: 9, height: 9)
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct WorkflowStepView: View {
    let step: CaseJourneyStep
    let onSelect: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: onSelect) {
            HStack(alignment: .top, spacing: 8) {
                ZStack {
                    Circle()
                        .fill(stepFillColor)
                    if step.isActive {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.62)
                    } else {
                        Image(systemName: step.isComplete ? "checkmark" : step.systemImage)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(step.isComplete ? .green : .secondary)
                    }
                }
                .frame(width: 28, height: 28)
                .overlay(
                    Circle()
                        .stroke(step.isActive ? Color.accentColor.opacity(0.45) : Color.clear, lineWidth: 1)
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(step.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(step.isActive ? Color.accentColor : Color.primary)
                        .lineLimit(1)
                    Text(step.detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, minHeight: 46, alignment: .topLeading)
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isHovering ? stepHoverSurfaceColor : stepSurfaceColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(stepStrokeColor)
        )
        .help("Show \(step.title.lowercased()) evidence: \(step.detail)")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Show \(step.title): \(step.detail)")
    }

    private var stepFillColor: Color {
        if step.isActive { return Color.accentColor.opacity(0.13) }
        if step.isComplete { return Color.green.opacity(0.16) }
        return Color.secondary.opacity(0.10)
    }

    private var stepSurfaceColor: Color {
        if step.isActive { return Color.accentColor.opacity(0.055) }
        if step.isComplete { return Color.green.opacity(0.045) }
        return Color.secondary.opacity(0.035)
    }

    private var stepHoverSurfaceColor: Color {
        if step.isActive { return Color.accentColor.opacity(0.090) }
        if step.isComplete { return Color.green.opacity(0.070) }
        return Color.secondary.opacity(0.065)
    }

    private var stepStrokeColor: Color {
        if step.isActive { return Color.accentColor.opacity(0.18) }
        if step.isComplete { return Color.green.opacity(0.14) }
        return Color.secondary.opacity(0.10)
    }
}

private struct MemberAnswerCard: View {
    let answer: String
    let status: CoverageStatus
    let authorizationSummary: String
    let authorizationDisplay: String
    let priorAuthorizationRequired: Bool
    let isCopied: Bool
    let onCopy: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(status.color.opacity(0.14))
                    Image(systemName: "quote.bubble.fill")
                        .font(.headline)
                        .foregroundStyle(status.color)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Member-Facing Answer")
                        .font(.headline)
                    Text("Source-aligned language for the current call.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 8) {
                    CoverageBadge(status: status)
                        .controlSize(.small)
                    Text(authorizationDisplay)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(authorizationColor)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(authorizationColor.opacity(0.11)))
                        .help(authorizationSummary)
                }

                Button {
                    onCopy()
                } label: {
                    Label(isCopied ? "Copied" : "Copy", systemImage: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                }
                .buttonStyle(.bordered)
                .tint(isCopied ? .green : status.color)
            }

            Text(answer)
                .font(.callout)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(status.color.opacity(0.07))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(status.color.opacity(0.20))
                )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .panelStyle()
    }

    private var authorizationColor: Color {
        priorAuthorizationRequired ? .orange : .green
    }
}

private struct LiveCallScriptPanel: View {
    let talkTrack: AdvocateTalkTrack
    let isCopied: Bool
    let nextActionDetail: String
    let nextActionSystemImage: String
    let nextActionColor: Color
    let nextActionButtonTitle: String?
    let isNextActionDisabled: Bool
    let onNextAction: () -> Void
    let onCopy: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(talkTrackAccentColor.opacity(0.13))
                    Image(systemName: talkTrack.isCloseout ? talkTrack.systemImage : "quote.bubble.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(talkTrackAccentColor)
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: 3) {
                    Text(talkTrack.isCloseout ? "Call Closeout" : "Caller Talk Track")
                        .font(.headline)
                    Text(talkTrack.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(talkTrackAccentColor)
                }

                Spacer()

                HStack(spacing: 8) {
                    if let nextActionButtonTitle {
                        Button {
                            onNextAction()
                        } label: {
                            Label(nextActionButtonTitle, systemImage: nextActionSystemImage)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .tint(nextActionColor)
                        .disabled(isNextActionDisabled)
                        .help(nextActionDetail)
                    }

                    Button {
                        onCopy()
                    } label: {
                        Label(isCopied ? "Copied" : talkTrack.copyActionTitle, systemImage: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(isCopied ? .green : talkTrackAccentColor)
                }
            }

            TalkTrackPrimaryLine(
                title: "Say",
                text: talkTrack.openingLine,
                color: talkTrackAccentColor,
                systemImage: "quote.opening"
            )

            HStack(alignment: .top, spacing: 10) {
                TalkTrackLine(
                    title: "Confirm",
                    text: talkTrack.confirmationLine,
                    color: talkTrack.isCloseout ? .green : .orange,
                    systemImage: "checkmark.shield"
                )
                TalkTrackLine(
                    title: "Next",
                    text: talkTrack.nextStepLine,
                    color: talkTrackAccentColor,
                    systemImage: "arrow.right.circle"
                )
            }
            .textSelection(.enabled)
        }
        .padding(16)
        .panelStyle()
    }

    private var talkTrackAccentColor: Color {
        talkTrack.isCloseout ? .green : talkTrack.status.color
    }
}

private struct TalkTrackPrimaryLine: View {
    let title: String
    let text: String
    let color: Color
    let systemImage: String

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(color.opacity(0.13))
                Image(systemName: systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
            }
            .frame(width: 30, height: 30)

            VStack(alignment: .leading, spacing: 4) {
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(color)
                Text(text)
                    .font(.body.weight(.medium))
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(color.opacity(0.065))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(color.opacity(0.18))
        )
        .help("\(title): \(text)")
    }
}

private struct TalkTrackLine: View {
    let title: String
    let text: String
    let color: Color
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
                    .frame(width: 16)

                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Text(text)
                .font(.callout)
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .topLeading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(color.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(color.opacity(0.16))
        )
    }
}

private struct ProcedureSearchEmptyState: View {
    let query: String
    let routedProcedure: Procedure?
    let onClear: () -> Void
    let onRestore: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.orange.opacity(0.12))
                Image(systemName: "magnifyingglass")
                    .font(.headline)
                    .foregroundStyle(.orange)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 3) {
                Text("No Procedure Matches")
                    .font(.subheadline.weight(.semibold))
                Text(emptyDetail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button {
                onClear()
            } label: {
                Label("Clear", systemImage: "xmark.circle")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            if routedProcedure != nil {
                Button {
                    onRestore()
                    onClear()
                } label: {
                    Label("Use Routed CPT", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(.orange)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.orange.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.orange.opacity(0.18))
        )
    }

    private var emptyDetail: String {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if let routedProcedure {
            return "\"\(trimmedQuery)\" did not match a synthetic procedure. Routed service remains \(routedProcedure.codeSystem) \(routedProcedure.code)."
        }
        return "\"\(trimmedQuery)\" did not match a synthetic procedure."
    }
}

private struct RoutedProcedureBar: View {
    let procedure: Procedure
    let isMatched: Bool
    let onRestore: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Label("Routed \(procedure.codeSystem) \(procedure.code)", systemImage: isMatched ? "checkmark.circle.fill" : "arrow.triangle.branch")
                .font(.caption.weight(.semibold))
                .foregroundStyle(statusColor)

            Text(procedure.name)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer(minLength: 8)

            if !isMatched {
                Button {
                    onRestore()
                } label: {
                    Label("Restore", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(statusColor)
                .help("Restore the procedure from the selected routed call")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(statusColor.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(statusColor.opacity(0.18))
        )
    }

    private var statusColor: Color {
        isMatched ? .green : .orange
    }
}

private struct SelectedServiceContextPanel: View {
    let procedure: Procedure
    let routedProcedure: Procedure?
    let isMatched: Bool
    let onShowSearch: () -> Void
    let onRestore: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(statusColor.opacity(0.12))
                Image(systemName: isMatched ? "cross.case.fill" : "arrow.triangle.branch")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(statusColor)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("Selected Service")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text("\(procedure.codeSystem) \(procedure.code)")
                        .font(.subheadline.monospaced().weight(.semibold))
                    Text(isMatched ? "Routed match" : "Exploratory")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(statusColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(statusColor.opacity(0.12)))
                }

                Text(procedure.name)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)

                Text(serviceContextDetail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 12)

            HStack(spacing: 8) {
                if !isMatched, routedProcedure != nil {
                    Button {
                        onRestore()
                    } label: {
                        Label("Restore Routed CPT", systemImage: "arrow.uturn.backward")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(statusColor)
                    .help("Restore the procedure from the selected routed call")
                }

                Button {
                    onShowSearch()
                } label: {
                    Label("Change Service", systemImage: "magnifyingglass")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Open procedure search")
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(statusColor.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(statusColor.opacity(0.18))
        )
        .accessibilityIdentifier("selectedServiceContextPanel")
    }

    private var serviceContextDetail: String {
        if let routedProcedure {
            return isMatched
                ? "\(procedure.category) · routed service"
                : "\(procedure.category) · routed service is \(routedProcedure.codeSystem) \(routedProcedure.code)"
        }
        return procedure.category
    }

    private var statusColor: Color {
        isMatched ? .green : .orange
    }
}

private struct ProcedureCard: View {
    let procedure: Procedure
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("\(procedure.codeSystem) \(procedure.code)")
                    .font(.subheadline.monospaced().weight(.semibold))
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                }
            }
            Text(procedure.name)
                .font(.caption)
                .foregroundStyle(.primary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(procedure.category)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.secondary.opacity(0.10)))
        }
        .frame(maxWidth: .infinity, minHeight: 94, alignment: .topLeading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.accentColor.opacity(0.55) : Color.secondary.opacity(0.12), lineWidth: isSelected ? 1.5 : 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 8))
    }
}

private struct CoverageDecisionCard: View {
    let result: CoverageRule

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                CoverageBadge(status: result.status)
                Spacer()
                Text(result.priorAuthorizationRequired ? "Prior auth required" : "No prior auth")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(result.priorAuthorizationRequired ? .orange : .green)
            }

            Text(result.memberFacingSummary)
                .font(.body.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)

            Text(result.summary)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(result.status.color.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(result.status.color.opacity(0.28))
        )
    }
}

private struct CoverageBadge: View {
    let status: CoverageStatus

    var body: some View {
        Label(status.title, systemImage: status.systemImage)
            .font(.callout.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(color.opacity(0.14)))
            .foregroundStyle(color)
    }

    private var color: Color {
        status.color
    }
}

private struct FieldLabel: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
    }
}

private struct DetailPanel<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.headline)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .panelStyle()
    }
}

private struct ContextualActionTray: View {
    let title: String
    let detail: String
    let systemImage: String
    let color: Color
    let buttonTitle: String
    let isDisabled: Bool
    let help: String
    let onAction: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Divider()

            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(color.opacity(0.12))
                    Image(systemName: systemImage)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(color)
                }
                .frame(width: 32, height: 32)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 12)

                Button(action: onAction) {
                    Label(buttonTitle, systemImage: systemImage)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(color)
                .disabled(isDisabled)
                .help(help)
                .accessibilityIdentifier("sectionContextualActionButton")
            }
        }
    }
}

private struct BulletList: View {
    let items: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ForEach(items, id: \.self) { item in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "smallcircle.filled.circle")
                        .font(.system(size: 7))
                        .padding(.top, 6)
                        .foregroundStyle(.secondary)
                    Text(item)
                }
            }
        }
    }
}

private struct TwoColumnBullets: View {
    let leftTitle: String
    let leftItems: [String]
    let rightTitle: String
    let rightItems: [String]

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 20, verticalSpacing: 8) {
            GridRow {
                Text(leftTitle)
                    .font(.subheadline.weight(.semibold))
                Text(rightTitle)
                    .font(.subheadline.weight(.semibold))
            }
            GridRow {
                BulletList(items: leftItems)
                BulletList(items: rightItems)
            }
        }
    }
}

private struct SourceLine: View {
    let result: CoverageRule

    var body: some View {
        Label("\(result.sourceDocument) - reviewed \(result.lastReviewed)", systemImage: "doc.text.magnifyingglass")
            .font(.caption)
            .foregroundStyle(.secondary)
            .textSelection(.enabled)
    }
}

extension View {
    func panelStyle() -> some View {
        background(
            RoundedRectangle(cornerRadius: 8)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.18))
        )
    }
}

private extension CoverageStatus {
    var color: Color {
        switch self {
        case .covered: .green
        case .conditional: .orange
        case .excluded: .red
        case .needsReview: .purple
        }
    }
}

private extension CaseMilestone {
    var color: Color {
        switch self {
        case .queued: .secondary
        case .ready: .blue
        case .sourced: .orange
        case .noteReady: .indigo
        case .appended: .green
        case .closed: .green
        }
    }
}

private extension CaseEvidenceStatus {
    var title: String {
        switch self {
        case .ready: "Ready"
        case .attention: "Action"
        case .pending: "Pending"
        }
    }

    var color: Color {
        switch self {
        case .ready: .green
        case .attention: .orange
        case .pending: .secondary
        }
    }
}

private extension WrapUpReadinessStatus {
    var color: Color {
        switch self {
        case .ready: .green
        case .actionNeeded: .orange
        case .pending: .secondary
        }
    }

    var icon: String {
        switch self {
        case .ready: "checkmark"
        case .actionNeeded: "exclamationmark"
        case .pending: "ellipsis"
        }
    }
}

private extension AdvocateGuidanceTone {
    var color: Color {
        switch self {
        case .positive: .green
        case .attention: .orange
        case .critical: .red
        case .source: .blue
        }
    }
}

private extension CaseBriefingTone {
    var color: Color {
        switch self {
        case .neutral: .secondary
        case .positive: .green
        case .attention: .orange
        case .critical: .red
        case .source: .blue
        }
    }
}
