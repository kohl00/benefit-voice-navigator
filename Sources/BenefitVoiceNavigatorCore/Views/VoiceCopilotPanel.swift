import AppKit
import SwiftUI

struct VoiceCopilotPanel: View {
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
                            .id(VoicePanelAnchor.top)
                        statusPanel
                        transcriptPanel
                            .id(VoicePanelAnchor.transcript)
                        callNotePanel
                        auditPanel
                            .id(VoicePanelAnchor.audit)
                    }
                    .padding(18)
                }
                .onAppear {
                    resetVoicePanelScroll(proxy, animated: false)
                }
                .onChange(of: voicePanelFocusToken) { _, _ in
                    resetVoicePanelScroll(proxy, animated: true)
                }
                .onChange(of: store.appNavigationRequest?.id) { _, _ in
                    guard let request = store.appNavigationRequest,
                          let anchor = voiceAnchor(for: request.target)
                    else { return }
                    withAnimation(.easeInOut(duration: 0.20)) {
                        proxy.scrollTo(anchor, anchor: .top)
                    }
                }
            }
        }
        .background {
            LinearGradient(
                colors: [
                    Color(nsColor: .controlBackgroundColor),
                    Color.accentColor.opacity(0.045)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(statusColor.opacity(0.12))
                Image(systemName: statusIcon)
                    .font(.headline)
                    .foregroundStyle(statusColor)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text("Voice Copilot")
                    .font(.title3.weight(.semibold))
                Text("\(RealtimeSessionFactory.modelID) · \(store.openAIKeySource.title)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            SettingsLink {
                Image(systemName: "gearshape")
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.bordered)
            .help("Open voice settings")

            Button {
                Task { await store.toggleVoiceSession() }
            } label: {
                Image(systemName: store.voiceStatus == .live ? "mic.fill" : "mic")
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.bordered)
            .tint(statusColor)
            .help("Start or stop the Realtime session")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private var statusPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Realtime Console")
                        .font(.headline)
                    Text(statusText)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                if store.isRunningDemo {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text(store.voiceStatus.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(statusColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(statusColor.opacity(0.12)))
                }
            }

            if !store.pendingAssistantText.isEmpty {
                AssistantLiveText(text: store.pendingAssistantText)
            }

            HStack(spacing: 10) {
                CopilotMetric(title: "Mode", value: store.voiceStatus.title)
                CopilotMetric(title: "Key", value: store.openAIKeySource.hasUsableKey ? "Ready" : "Mock")
                CopilotMetric(title: "Tools", value: "\(RealtimeToolCatalog.tools.count)")
            }

            if store.voiceStatus == .live {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "waveform.circle.fill")
                            .foregroundStyle(turnActionTint)
                        Text(store.realtimeTurnCaptureState.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(turnActionTint)
                        Spacer(minLength: 0)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        VoiceDiagnosticRow(title: "Mic", value: store.realtimeMicInputSummary)
                        VoiceDiagnosticRow(title: "VAD", value: store.realtimeSpeechDetectionSummary)
                        VoiceDiagnosticRow(title: "Turn", value: store.realtimeLastTurnSummary)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8).fill(turnActionTint.opacity(0.12)))
                .help(store.realtimeTurnStatusHelp)
            }

            VoiceIntentStrip(intents: store.voiceIntentSummaries)
            VoicePromptSuggestionPanel(
                suggestions: store.voicePromptSuggestions,
                onRehearsePrimary: rehearsePrimaryVoicePrompt,
                onRehearse: rehearseVoicePrompt
            )

            if let receipt = store.lastVoicePromptRehearsal {
                VoicePromptRehearsalReceiptCard(receipt: receipt)
            }

            VoiceReadinessPanel(
                title: store.voiceReadinessTitle,
                detail: store.voiceReadinessDetail,
                checks: store.voiceReadinessChecks,
                canRunConnectionCheck: store.canRunRealtimeConnectionCheck,
                isCheckingConnection: store.isCheckingRealtimeConnection,
                connectionCheckActionTitle: store.realtimeConnectionCheckActionTitle,
                connectionCheckActionHelp: store.realtimeConnectionCheckActionHelp,
                onCheckConnection: {
                    Task { await store.checkRealtimeConnection() }
                }
            )

            CopilotCaseSnapshot(
                status: store.voiceSnapshotStatusSummary,
                statusColor: voiceSnapshotStatusColor,
                service: store.selectedServiceCodeSummary,
                serviceDetail: store.selectedServiceContextSummary,
                authorization: store.authorizationCompactSummary,
                authorizationDetail: store.authorizationContextSummary,
                authorizationColor: voiceSnapshotAuthorizationColor,
                source: store.sourceCompactSummary,
                answerSummary: store.voiceSnapshotAnswerSummary,
                guardrail: store.voiceSnapshotGuardrailSummary
            )

            HStack(spacing: 10) {
                if let packet = store.wrapUpPacketForCopy {
                    Button {
                        copyWrapUpPacket(packet)
                    } label: {
                        Label(store.wrapUpPacketActionTitle, systemImage: store.wrapUpPacketActionIcon)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(store.copiedWrapUpPacket == packet ? .green : .accentColor)
                    .help(store.wrapUpPacketActionHelp)
                    .accessibilityLabel(store.wrapUpPacketActionTitle)
                    .accessibilityIdentifier("voiceCopilotCopyPacketButton")
                } else {
                    Button {
                        Task { await store.performPrimaryCaseAction() }
                    } label: {
                        Label(store.primaryCaseActionTitle, systemImage: store.primaryCaseActionIcon)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(primaryActionTint)
                    .disabled(store.isRunningDemo)
                    .help(store.primaryCaseActionHelp)
                }

                Button {
                    Task { await store.toggleVoiceSession() }
                } label: {
                    Image(systemName: store.voiceStatus == .live ? "stop.fill" : "waveform")
                        .frame(width: 20)
                }
                .buttonStyle(.bordered)
                .tint(statusColor)
                .help("Start or stop the Realtime session")
            }
        }
        .padding(16)
        .panelStyle()
    }

    private var transcriptPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            PanelHeader(title: "Transcript", systemImage: "text.bubble", detail: "\(store.transcript.count) turns")

            ForEach(store.transcript.suffix(8)) { entry in
                TranscriptBubble(entry: entry, color: roleColor(entry.role))
            }
        }
        .padding(14)
        .panelStyle()
    }

    private var callNotePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                PanelHeader(title: "Call Note", systemImage: "square.and.pencil", detail: callNoteState)
                Spacer()
                if let note = store.callNoteForCopy {
                    Button {
                        copyCallNote(note)
                    } label: {
                        Label(store.copiedCallNote == note ? "Copied" : "Copy", systemImage: store.copiedCallNote == note ? "checkmark.circle.fill" : "doc.on.doc")
                            .labelStyle(.titleAndIcon)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(store.copiedCallNote == note ? .green : .accentColor)
                    .help("Copy call note")
                }
                Button {
                    store.appendConfirmedCallNote()
                } label: {
                    Label(callNoteButtonTitle, systemImage: callNoteButtonIcon)
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(!store.canAppendCallNote)
                .help(callNoteButtonHelp)
            }

            if let last = store.appendedCallNotes.last {
                CallNoteReceipt(
                    note: last,
                    title: store.callNoteReceiptTitle,
                    detail: store.callNoteReceiptDetail
                )
            } else if store.callNoteDraft.isEmpty {
                EmptyStateLine(systemImage: "doc.badge.plus", text: "No draft yet.")
            } else {
                CallNoteDraftBlock(note: store.callNoteDraft)
            }
        }
        .padding(14)
        .panelStyle()
    }

    private func copyWrapUpPacket(_ packet: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(packet, forType: .string)
        store.markWrapUpPacketCopied(packet)
    }

    private func rehearseVoicePrompt(_ suggestion: VoicePromptSuggestion) {
        let result = store.rehearseVoicePromptSuggestion(suggestion)
        if let pasteboardString = result.pasteboardString {
            copyWrapUpPacket(pasteboardString)
        }
    }

    private func rehearsePrimaryVoicePrompt() {
        guard let suggestion = store.primaryVoicePromptSuggestion else { return }
        rehearseVoicePrompt(suggestion)
    }

    private var voicePanelFocusToken: String {
        [
            store.selectedMemberID ?? "no-member",
            store.selectedProcedureCode ?? "no-procedure",
            store.coverageResult?.id ?? "no-coverage",
            store.caseMilestone.rawValue,
            store.voiceStatus.title,
            store.realtimeConnectionCheck.state.rawValue
        ].joined(separator: "|")
    }

    private func resetVoicePanelScroll(_ proxy: ScrollViewProxy, animated: Bool) {
        DispatchQueue.main.async {
            if animated {
                withAnimation(.easeInOut(duration: 0.20)) {
                    proxy.scrollTo(VoicePanelAnchor.top, anchor: .top)
                }
            } else {
                proxy.scrollTo(VoicePanelAnchor.top, anchor: .top)
            }
        }
    }

    private func voiceAnchor(for target: AppNavigationTarget) -> VoicePanelAnchor? {
        switch target {
        case .top:
            return .top
        case .transcript:
            return .transcript
        case .audit:
            return .audit
        default:
            return nil
        }
    }

    private var auditPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            PanelHeader(title: "Audit", systemImage: "list.clipboard", detail: "\(store.auditEvents.count) events")

            ForEach(store.auditEvents.prefix(10)) { event in
                AuditEventRow(event: event, icon: auditIcon(event.status), color: auditColor(event.status))
            }
        }
        .padding(14)
        .panelStyle()
    }

    private var statusIcon: String {
        switch store.voiceStatus {
        case .idle: "power"
        case .mock: "waveform.badge.magnifyingglass"
        case .connecting: "antenna.radiowaves.left.and.right"
        case .live: "mic.fill"
        case .failed: "exclamationmark.triangle.fill"
        }
    }

    private var statusColor: Color {
        switch store.voiceStatus {
        case .idle: .secondary
        case .mock: .blue
        case .connecting: .orange
        case .live: .green
        case .failed: .red
        }
    }

    private var primaryActionTint: Color {
        switch store.primaryCaseActionKind {
        case .queueReview: .red
        case .appendNote: .green
        case .nextRoutedCall: .blue
        case .runBenefitsCheck: .accentColor
        }
    }

    private var turnActionTint: Color {
        switch store.realtimeTurnCaptureState {
        case .idle: .accentColor
        case .starting: .orange
        case .recording: .red
        case .sending, .waitingForAssistant: .orange
        case .failed: .red
        }
    }

    private var statusText: String {
        if store.isRunningDemo {
            return store.demoStage.detail
        }
        return switch store.voiceStatus {
        case .idle: "Ready to start a mock or live voice session."
        case .mock: "Mock mode is active for local demo work."
        case .connecting: "Connecting to Realtime."
        case .live: "Live Realtime session is listening. Speak naturally; semantic VAD will create turns."
        case .failed(let message): message
        }
    }

    private var callNoteState: String {
        if store.caseMilestone == .closed { return "Closed" }
        if !store.appendedCallNotes.isEmpty { return "Appended" }
        if !store.callNoteDraft.isEmpty && store.canQueueEscalation { return "Review first" }
        if !store.callNoteDraft.isEmpty { return "Ready" }
        return "Pending"
    }

    private var callNoteButtonTitle: String {
        if !store.callNoteDraft.isEmpty && store.canQueueEscalation { return "Review First" }
        return store.appendedCallNotes.isEmpty ? "Append" : "Appended"
    }

    private var callNoteButtonIcon: String {
        if !store.callNoteDraft.isEmpty && store.canQueueEscalation {
            return store.primaryCaseActionIcon
        }
        return store.appendedCallNotes.isEmpty ? "checkmark.circle" : "checkmark.seal.fill"
    }

    private var callNoteButtonHelp: String {
        if !store.callNoteDraft.isEmpty && store.canQueueEscalation {
            return store.primaryCaseActionHelp
        }
        return "Append confirmed call note"
    }

    private func copyCallNote(_ note: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(note, forType: .string)
        store.markCallNoteCopied(note)
    }

    private func roleColor(_ role: TranscriptRole) -> Color {
        switch role {
        case .caller: .blue
        case .advocate: .purple
        case .assistant: .green
        case .system: .secondary
        }
    }

    private func auditIcon(_ status: AuditStatus) -> String {
        switch status {
        case .info: "info.circle"
        case .success: "checkmark.circle"
        case .blocked: "hand.raised"
        case .failure: "xmark.octagon"
        }
    }

    private func auditColor(_ status: AuditStatus) -> Color {
        switch status {
        case .info: .secondary
        case .success: .green
        case .blocked: .orange
        case .failure: .red
        }
    }

    private func coverageColor(_ status: CoverageStatus) -> Color {
        switch status {
        case .covered: .green
        case .conditional: .orange
        case .excluded: .red
        case .needsReview: .purple
        }
    }

    private var voiceSnapshotStatusColor: Color {
        if store.caseMilestone == .closed {
            return .green
        }
        guard let result = store.coverageResult else {
            return .secondary
        }
        return coverageColor(result.status)
    }

    private var voiceSnapshotAuthorizationColor: Color {
        guard let result = store.coverageResult else {
            return .secondary
        }
        return result.priorAuthorizationRequired ? .orange : .green
    }
}

private enum VoicePanelAnchor: Hashable {
    case top
    case transcript
    case audit
}

private struct PanelHeader: View {
    let title: String
    let systemImage: String
    let detail: String

    var body: some View {
        HStack(spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.headline)
            Spacer(minLength: 8)
            Text(detail)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }
}

private struct CopilotMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.08))
        )
    }
}

private struct VoiceDiagnosticRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 32, alignment: .leading)
            Text(value)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct AssistantLiveText: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "waveform")
                .foregroundStyle(.green)
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.green.opacity(0.10))
        )
    }
}

private struct VoiceIntentStrip: View {
    let intents: [VoiceIntentSummary]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Label("Voice Intent Map", systemImage: "point.3.connected.trianglepath.dotted")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(intents.filter { $0.status.isActionable }.count) active")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 8) {
                ForEach(intents) { intent in
                    VoiceIntentCard(intent: intent)
                }
            }
        }
    }
}

private struct VoiceIntentCard: View {
    let intent: VoiceIntentSummary

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .fill(intent.status.color.opacity(0.12))
                Image(systemName: intent.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(intent.status.color)
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(intent.title)
                        .font(.caption.weight(.semibold))
                    Text(intent.status.label)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(intent.status.color)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(intent.status.color.opacity(0.10)))
                }
                Text(intent.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(intent.status.color.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(intent.status.color.opacity(0.14))
        )
    }
}

private struct VoicePromptSuggestionPanel: View {
    let suggestions: [VoicePromptSuggestion]
    let onRehearsePrimary: () -> Void
    let onRehearse: (VoicePromptSuggestion) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Label("Try Saying", systemImage: "quote.opening")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(suggestions.count) prompts")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Button {
                    onRehearsePrimary()
                } label: {
                    Label("Test Command", systemImage: "play.circle.fill")
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
                .disabled(suggestions.isEmpty)
                .help("Test the primary suggested voice command with mock Benefits Navigator tools")
                .accessibilityLabel("Test primary voice command")
            }

            VStack(spacing: 7) {
                ForEach(suggestions) { suggestion in
                    Button {
                        onRehearse(suggestion)
                    } label: {
                        VoicePromptSuggestionRow(suggestion: suggestion)
                    }
                    .buttonStyle(.plain)
                    .help("Test command: \(suggestion.phrase)")
                    .accessibilityLabel("Test \(suggestion.title)")
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.accentColor.opacity(0.045))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.accentColor.opacity(0.12))
        )
    }
}

private struct VoicePromptSuggestionRow: View {
    let suggestion: VoicePromptSuggestion

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .fill(iconColor.opacity(suggestion.isPrimary ? 0.16 : 0.09))
                Image(systemName: suggestion.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(iconColor)
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(suggestion.title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("\"\(suggestion.phrase)\"")
                    .font(.caption)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            Image(systemName: "play.circle.fill")
                .font(.callout.weight(.semibold))
                .foregroundStyle(iconColor)
                .padding(.top, 5)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(suggestion.isPrimary ? Color.accentColor.opacity(0.07) : Color.secondary.opacity(0.045))
        )
    }

    private var iconColor: Color {
        suggestion.isPrimary ? .accentColor : .secondary
    }
}

private struct VoicePromptRehearsalReceiptCard: View {
    let receipt: VoicePromptRehearsalReceipt

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(statusColor.opacity(0.13))
                Image(systemName: receipt.ok ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(statusColor)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(receipt.ok ? "Tested" : "Needs Attention")
                        .font(.caption.weight(.semibold))
                    Text(receipt.title.uppercased())
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(statusColor)
                }

                Text("\"\(receipt.phrase)\"")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Text(receipt.responseText)
                    .font(.caption)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(statusColor.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(statusColor.opacity(0.16))
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(receipt.ok ? "Tested" : "Needs attention") \(receipt.title). \(receipt.responseText)")
    }

    private var statusColor: Color {
        receipt.ok ? .green : .orange
    }
}

private struct VoiceReadinessPanel: View {
    let title: String
    let detail: String
    let checks: [VoiceReadinessCheck]
    let canRunConnectionCheck: Bool
    let isCheckingConnection: Bool
    let connectionCheckActionTitle: String
    let connectionCheckActionHelp: String
    let onCheckConnection: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Divider()

            HStack(alignment: .top, spacing: 9) {
                Image(systemName: primaryIcon)
                    .foregroundStyle(primaryColor)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.caption.weight(.semibold))
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                Button {
                    onCheckConnection()
                } label: {
                    connectionCheckButtonLabel
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
                .disabled(!canRunConnectionCheck)
                .help(connectionCheckActionHelp)
            }

            VStack(spacing: 6) {
                ForEach(checks.prefix(3)) { check in
                    VoiceReadinessRow(check: check)
                }
            }
        }
    }

    private var primaryIcon: String {
        if checks.contains(where: { $0.status == .failed }) {
            return "exclamationmark.triangle.fill"
        }
        if checks.contains(where: { $0.status == .setupNeeded }) {
            return "key.slash"
        }
        if checks.contains(where: { $0.status == .waiting }) {
            return "clock"
        }
        return "checkmark.seal.fill"
    }

    private var primaryColor: Color {
        if checks.contains(where: { $0.status == .failed }) {
            return .red
        }
        if checks.contains(where: { $0.status == .setupNeeded }) {
            return .orange
        }
        if checks.contains(where: { $0.status == .waiting }) {
            return .blue
        }
        return .green
    }

    @ViewBuilder
    private var connectionCheckButtonLabel: some View {
        if isCheckingConnection {
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text("Checking")
            }
        } else {
            Label(compactConnectionCheckActionTitle, systemImage: "network")
        }
    }

    private var compactConnectionCheckActionTitle: String {
        connectionCheckActionTitle == "Check Again" ? "Again" : "Check"
    }
}

private struct VoiceReadinessRow: View {
    let check: VoiceReadinessCheck

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: check.systemImage)
                .font(.caption)
                .foregroundStyle(check.status.color)
                .frame(width: 15)
            Text(check.title)
                .font(.caption2.weight(.semibold))
                .frame(width: 72, alignment: .leading)
            Text(check.detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct CopilotCaseSnapshot: View {
    let status: String
    let statusColor: Color
    let service: String
    let serviceDetail: String
    let authorization: String
    let authorizationDetail: String
    let authorizationColor: Color
    let source: String
    let answerSummary: String?
    let guardrail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()

            HStack(alignment: .firstTextBaseline) {
                Label("Case Snapshot", systemImage: "doc.text.magnifyingglass")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(status)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(statusColor.opacity(0.12)))
            }

            VStack(spacing: 8) {
                SnapshotFactCard(
                    title: "Service",
                    value: service,
                    detail: serviceDetail,
                    systemImage: "cross.case",
                    color: statusColor
                )
                SnapshotFactCard(
                    title: "Auth",
                    value: authorization,
                    detail: authorizationDetail,
                    systemImage: "signature",
                    color: authorizationColor
                )
                SnapshotFactCard(
                    title: "Source",
                    value: source,
                    detail: nil,
                    systemImage: "doc.text.magnifyingglass",
                    color: .blue
                )
            }

            if let answerSummary {
                SnapshotMessageCard(
                    title: "Answer",
                    text: answerSummary,
                    systemImage: "quote.bubble.fill",
                    color: statusColor
                )
            }

            if let guardrail {
                SnapshotMessageCard(
                    title: "Guardrail",
                    text: guardrail,
                    systemImage: "shield.lefthalf.filled",
                    color: guardrailColor
                )
            }
        }
    }

    private var guardrailColor: Color {
        status == CoverageStatus.covered.title ? .green : .orange
    }
}

private struct SnapshotFactCard: View {
    let title: String
    let value: String
    let detail: String?
    let systemImage: String
    let color: Color

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 17)

            VStack(alignment: .leading, spacing: 2) {
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.caption.weight(.semibold))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(color.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(color.opacity(0.14))
        )
    }
}

private struct SnapshotMessageCard: View {
    let title: String
    let text: String
    let systemImage: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(color.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(color.opacity(0.16))
        )
    }
}

private struct TranscriptBubble: View {
    let entry: CallTranscriptEntry
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(color)
                    .frame(width: 7, height: 7)
                Text(entry.role.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
            }
            Text(entry.text)
                .font(.callout)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(color.opacity(entry.role == .system ? 0.05 : 0.09))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(color.opacity(0.14))
        )
    }
}

private struct CallNoteDraftBlock: View {
    let note: String

    var body: some View {
        Text(note)
            .font(.caption.monospaced())
            .textSelection(.enabled)
            .lineLimit(9)
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.secondary.opacity(0.08))
            )
    }
}

private struct CallNoteReceipt: View {
    let note: String
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.title3)
                    .foregroundStyle(.green)
                    .frame(width: 24, height: 24)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Text(note)
                .font(.caption2.monospaced())
                .textSelection(.enabled)
                .lineLimit(6)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.green.opacity(0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.green.opacity(0.18))
                )
        }
    }
}

private struct EmptyStateLine: View {
    let systemImage: String
    let text: String

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(.vertical, 4)
    }
}

private struct AuditEventRow: View {
    let event: AuditEvent
    let icon: String
    let color: Color

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 3) {
                Text(event.title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Text(event.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
        }
    }
}

private extension VoiceReadinessStatus {
    var color: Color {
        switch self {
        case .ready: .green
        case .setupNeeded: .orange
        case .waiting: .blue
        case .failed: .red
        }
    }
}

private extension VoiceIntentStatus {
    var color: Color {
        switch self {
        case .ready: .blue
        case .waiting: .secondary
        case .active: .orange
        case .blocked: .orange
        case .done: .green
        case .actionNeeded: .red
        }
    }

    var label: String {
        switch self {
        case .ready: "Ready"
        case .waiting: "Waiting"
        case .active: "Active"
        case .blocked: "Held"
        case .done: "Done"
        case .actionNeeded: "Action"
        }
    }

    var isActionable: Bool {
        switch self {
        case .ready, .active, .actionNeeded: true
        case .waiting, .blocked, .done: false
        }
    }
}
