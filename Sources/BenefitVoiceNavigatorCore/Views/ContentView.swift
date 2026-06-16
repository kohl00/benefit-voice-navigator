import AppKit
import SwiftUI

public struct ContentView: View {
    @ObservedObject private var store: NavigatorStore

    public init(store: NavigatorStore) {
        self.store = store
    }

    public var body: some View {
        NavigationSplitView {
            SidebarView(store: store)
                .navigationSplitViewColumnWidth(min: 250, ideal: 290, max: 340)
        } detail: {
            HSplitView {
                BenefitsNavigatorView(store: store)
                    .frame(minWidth: 650)

                VoiceCopilotPanel(store: store)
                    .frame(minWidth: 370, idealWidth: 420, maxWidth: 500)
            }
        }
        .background(.background)
        .toolbar {
            ToolbarItemGroup {
                if let packet = store.wrapUpPacketForCopy {
                    Button {
                        copyWrapUpPacket(packet)
                    } label: {
                        Label(store.wrapUpPacketActionTitle, systemImage: store.wrapUpPacketActionIcon)
                    }
                    .tint(store.copiedWrapUpPacket == packet ? .green : .accentColor)
                    .help(store.wrapUpPacketActionHelp)
                    .accessibilityLabel(store.wrapUpPacketActionTitle)
                    .accessibilityIdentifier("toolbarCopyPacketButton")
                }

                Button {
                    Task { await store.performPrimaryCaseAction() }
                } label: {
                    Label(store.primaryCaseActionTitle, systemImage: store.primaryCaseActionIcon)
                }
                .disabled(!store.canPerformPrimaryCaseAction)
                .help(store.primaryCaseActionHelp)

                Button {
                    Task { await store.toggleVoiceSession() }
                } label: {
                    Label(store.voiceStatus.title, systemImage: voiceIcon)
                }
                .tint(voiceTint)
                .help("Start or stop the Realtime session")

                Button {
                    store.resetDemo()
                } label: {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                }
                .help("Reset the demo state")
            }
        }
    }

    private func copyWrapUpPacket(_ packet: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(packet, forType: .string)
        store.markWrapUpPacketCopied(packet)
    }

    private var voiceIcon: String {
        switch store.voiceStatus {
        case .idle: "mic.slash"
        case .mock: "waveform.badge.magnifyingglass"
        case .connecting: "antenna.radiowaves.left.and.right"
        case .live: "mic.fill"
        case .failed: "exclamationmark.triangle.fill"
        }
    }

    private var voiceTint: Color {
        switch store.voiceStatus {
        case .idle: .secondary
        case .mock: .blue
        case .connecting: .orange
        case .live: .green
        case .failed: .red
        }
    }
}
