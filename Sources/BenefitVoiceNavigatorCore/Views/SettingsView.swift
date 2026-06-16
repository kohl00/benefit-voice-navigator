import SwiftUI

public struct SettingsView: View {
    @ObservedObject private var store: NavigatorStore
    @State private var isAPIKeyVisible = false

    public init(store: NavigatorStore) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                realtimeHero
                configurationGrid
                voiceConfigurationCard
                voiceReadinessCard
                apiKeyCard
                demoSafetyCard
                productionGateCard
            }
            .padding(22)
        }
        .background {
            LinearGradient(
                colors: [
                    Color(nsColor: .windowBackgroundColor),
                    keyStatusColor.opacity(0.045)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .frame(width: 620)
        .frame(minHeight: 650)
    }

    private var realtimeHero: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(keyStatusColor.opacity(0.14))
                    Image(systemName: keyStatusIcon)
                        .font(.title3)
                        .foregroundStyle(keyStatusColor)
                }
                .frame(width: 42, height: 42)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Realtime Voice")
                        .font(.title2.weight(.semibold))
                    Text(keyStatusHeadline)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Button {
                    store.refreshOpenAIKeySource()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
            }

            HStack(spacing: 10) {
                SettingsMetric(title: "Model", value: RealtimeSessionFactory.modelID)
                SettingsMetric(title: "Voice", value: store.selectedRealtimeVoice.displayName)
                SettingsMetric(title: "Session", value: store.voiceStatus.title)
            }
        }
        .padding(18)
        .panelStyle()
    }

    private var configurationGrid: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
            GridRow {
                ConfigTile(
                    title: "Input",
                    value: "24 kHz PCM",
                    systemImage: "waveform",
                    detail: "Microphone stream for live sessions."
                )
                ConfigTile(
                    title: "Output",
                    value: "Speech + transcript",
                    systemImage: "speaker.wave.2",
                    detail: "Audio responses with generated transcripts."
                )
            }
            GridRow {
                ConfigTile(
                    title: "Tools",
                    value: "\(RealtimeToolCatalog.tools.count) functions",
                    systemImage: "wrench.and.screwdriver",
                    detail: "Coverage lookup, notes, escalation, and waiting."
                )
                ConfigTile(
                    title: "Data",
                    value: "Synthetic only",
                    systemImage: "lock.shield",
                    detail: "No real member records are bundled."
                )
            }
        }
    }

    private var voiceConfigurationCard: some View {
        SettingsCard(title: "Voice Profile", systemImage: "speaker.wave.2") {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(voiceAccentColor.opacity(0.13))
                        Image(systemName: isRealtimeVoiceLocked ? "lock.fill" : "waveform")
                            .font(.headline)
                            .foregroundStyle(voiceAccentColor)
                    }
                    .frame(width: 38, height: 38)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.selectedRealtimeVoice.displayName)
                            .font(.subheadline.weight(.semibold))
                        Text(isRealtimeVoiceLocked ? "Voice is locked during the active Realtime session." : "Used for live speech responses and voice-command test labels.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer()

                    Picker("Output Voice", selection: $store.selectedRealtimeVoice) {
                        ForEach(RealtimeVoice.allCases) { voice in
                            Text(voice.displayName).tag(voice)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 150)
                    .disabled(isRealtimeVoiceLocked)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                    ForEach(RealtimeVoice.allCases) { voice in
                        Button {
                            store.selectedRealtimeVoice = voice
                        } label: {
                            VoiceChoicePill(
                                voice: voice,
                                isSelected: voice == store.selectedRealtimeVoice,
                                isLocked: isRealtimeVoiceLocked
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(isRealtimeVoiceLocked)
                        .help(isRealtimeVoiceLocked ? "Voice is locked during the active Realtime session." : "Use \(voice.displayName) for Realtime speech responses")
                        .accessibilityLabel("\(voice.displayName) voice")
                        .accessibilityAddTraits(voice == store.selectedRealtimeVoice ? .isSelected : [])
                    }
                }
            }
        }
    }

    private var voiceReadinessCard: some View {
        SettingsCard(title: "Voice Readiness", systemImage: "checklist.checked") {
            VStack(alignment: .leading, spacing: 12) {
                StatusLine(
                    title: store.voiceReadinessTitle,
                    detail: store.voiceReadinessDetail,
                    color: keyStatusColor,
                    systemImage: keyStatusIcon
                )

                HStack(alignment: .top, spacing: 10) {
                    StatusLine(
                        title: store.realtimeConnectionCheck.title,
                        detail: store.realtimeConnectionCheck.detail,
                        color: realtimeCheckColor,
                        systemImage: store.realtimeConnectionCheck.systemImage
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        Task { await store.checkRealtimeConnection() }
                    } label: {
                        realtimeCheckButtonLabel
                    }
                    .buttonStyle(.bordered)
                    .disabled(!store.canRunRealtimeConnectionCheck)
                    .help(store.realtimeConnectionCheckActionHelp)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 10)], spacing: 10) {
                    ForEach(store.voiceReadinessChecks) { check in
                        VoiceReadinessTile(check: check)
                    }
                }
            }
        }
    }

    private var apiKeyCard: some View {
        SettingsCard(title: "Bring Your Own Key", systemImage: "key.horizontal") {
            VStack(alignment: .leading, spacing: 12) {
                StatusLine(
                    title: store.openAIKeySource.title,
                    detail: store.openAIKeySource.detail,
                    color: keyStatusColor,
                    systemImage: keyStatusIcon
                )

                HStack(spacing: 8) {
                    Group {
                        if isAPIKeyVisible {
                            TextField("sk-...", text: $store.pendingOpenAIAPIKey)
                                .textFieldStyle(.roundedBorder)
                        } else {
                            SecureField("sk-...", text: $store.pendingOpenAIAPIKey)
                                .textFieldStyle(.roundedBorder)
                        }
                    }

                    Button {
                        isAPIKeyVisible.toggle()
                    } label: {
                        Image(systemName: isAPIKeyVisible ? "eye.slash" : "eye")
                            .frame(width: 18, height: 18)
                    }
                    .buttonStyle(.bordered)
                    .help(isAPIKeyVisible ? "Hide key" : "Show key")
                }

                HStack(alignment: .top, spacing: 10) {
                    ValidationPill(
                        title: keyInputValidationTitle,
                        color: keyInputValidationColor,
                        systemImage: keyInputValidationIcon
                    )

                    Spacer()

                    Button("Remove Saved Key") {
                        store.removeSavedOpenAIAPIKey()
                    }
                    .disabled(!isSavedKeyActive)

                    Button {
                        store.savePendingOpenAIAPIKey()
                    } label: {
                        Label("Save Key", systemImage: "lock.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!OpenAIAPIKeyValidator.isPlausible(store.pendingOpenAIAPIKey))
                }

                if !store.keyManagementMessage.isEmpty {
                    Text(store.keyManagementMessage)
                        .font(.caption)
                        .foregroundStyle(keyManagementMessageColor)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var demoSafetyCard: some View {
        SettingsCard(title: "Demo Safety", systemImage: "checkmark.shield") {
            VStack(alignment: .leading, spacing: 10) {
                ChecklistRow(title: "Synthetic data only", detail: "Members, plans, procedures, and notes are generated demo records.", isComplete: true)
                ChecklistRow(title: "Write action confirmation", detail: "Call-note append requires explicit confirmation before it is recorded.", isComplete: true)
                ChecklistRow(title: "Mock mode fallback", detail: "The app remains usable without credentials for local demos.", isComplete: true)
            }
        }
    }

    private var productionGateCard: some View {
        SettingsCard(title: "Production Gate", systemImage: "building.2.crop.circle") {
            VStack(alignment: .leading, spacing: 10) {
                ChecklistRow(title: "BAA and retention review", detail: "Required before handling PHI or real calls.", isComplete: false)
                ChecklistRow(title: "Enterprise access controls", detail: "Tie advocate access to identity, audit, and least privilege.", isComplete: false)
                ChecklistRow(title: "Approved Benefits Navigator integration", detail: "Replace synthetic tools with authorized internal APIs.", isComplete: false)
            }
        }
    }

    private var isSavedKeyActive: Bool {
        if case .storedKeychain = store.openAIKeySource {
            return true
        }
        return false
    }

    private var isRealtimeVoiceLocked: Bool {
        !store.canChangeRealtimeVoice
    }

    private var voiceAccentColor: Color {
        isRealtimeVoiceLocked ? .secondary : .blue
    }

    private var keyStatusHeadline: String {
        store.openAIKeySource.hasUsableKey
            ? "Live voice can connect with the current OpenAI API key source."
            : "Mock mode is ready. Add a key to enable live Realtime voice."
    }

    private var keyStatusColor: Color {
        store.openAIKeySource.hasUsableKey ? .green : .orange
    }

    private var keyStatusIcon: String {
        store.openAIKeySource.hasUsableKey ? "checkmark.seal.fill" : "key.slash"
    }

    private var realtimeCheckColor: Color {
        store.realtimeConnectionCheckReadinessStatus.color
    }

    @ViewBuilder
    private var realtimeCheckButtonLabel: some View {
        if store.isCheckingRealtimeConnection {
            HStack(spacing: 7) {
                ProgressView()
                    .controlSize(.small)
                Text("Checking")
            }
        } else {
            Label(store.realtimeConnectionCheckActionTitle, systemImage: "network")
        }
    }

    private var keyManagementMessageColor: Color {
        let message = store.keyManagementMessage.lowercased()
        if message.contains("failed") || message.contains("valid") {
            return .red
        }
        if message.contains("saved") {
            return .green
        }
        return .secondary
    }

    private var isPendingKeyPlausible: Bool {
        OpenAIAPIKeyValidator.isPlausible(store.pendingOpenAIAPIKey)
    }

    private var keyInputValidationTitle: String {
        if isPendingKeyPlausible { return "Format ready" }
        if store.openAIKeySource.hasUsableKey && store.pendingOpenAIAPIKey.isEmpty {
            return "Optional replacement"
        }
        return "Waiting for key"
    }

    private var keyInputValidationColor: Color {
        if isPendingKeyPlausible { return .green }
        if store.openAIKeySource.hasUsableKey && store.pendingOpenAIAPIKey.isEmpty {
            return .blue
        }
        return .secondary
    }

    private var keyInputValidationIcon: String {
        if isPendingKeyPlausible { return "checkmark.circle.fill" }
        if store.openAIKeySource.hasUsableKey && store.pendingOpenAIAPIKey.isEmpty {
            return "pencil.circle"
        }
        return "circle.dotted"
    }
}

private struct SettingsCard<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: systemImage)
                .font(.headline)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .panelStyle()
    }
}

private struct SettingsMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.82)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.08))
        )
    }
}

private struct ConfigTile: View {
    let title: String
    let value: String
    let systemImage: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage)
                .font(.headline)
                .foregroundStyle(Color.accentColor)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 86, alignment: .topLeading)
        .padding(14)
        .panelStyle()
    }
}

private struct VoiceChoicePill: View {
    let voice: RealtimeVoice
    let isSelected: Bool
    let isLocked: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: isSelected ? "checkmark.circle.fill" : "waveform")
                .font(.caption.weight(.semibold))
                .foregroundStyle(pillColor)
            Text(voice.displayName)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(pillColor.opacity(isSelected ? 0.12 : 0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(pillColor.opacity(isSelected ? 0.28 : 0.12))
        )
        .opacity(isLocked && !isSelected ? 0.55 : 1)
    }

    private var pillColor: Color {
        if isLocked { return .secondary }
        return isSelected ? .blue : .secondary
    }
}

private struct VoiceReadinessTile: View {
    let check: VoiceReadinessCheck

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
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
                Text(check.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 70, alignment: .topLeading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(check.status.color.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(check.status.color.opacity(0.15))
        )
    }
}

private struct StatusLine: View {
    let title: String
    let detail: String
    let color: Color
    let systemImage: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: systemImage)
                .foregroundStyle(color)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(color.opacity(0.10))
        )
    }
}

private struct ValidationPill: View {
    let title: String
    let color: Color
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Capsule().fill(color.opacity(0.10)))
    }
}

private struct ChecklistRow: View {
    let title: String
    let detail: String
    let isComplete: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: isComplete ? "checkmark.circle.fill" : "circle.dashed")
                .foregroundStyle(isComplete ? .green : .orange)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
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
