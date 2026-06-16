import AppKit
import BenefitVoiceNavigatorCore
import SwiftUI

@main
struct BenefitVoiceNavigatorApp: App {
    @NSApplicationDelegateAdaptor(BenefitVoiceNavigatorAppDelegate.self) private var appDelegate

    init() {
        UserDefaults.standard.register(defaults: [
            "ApplePersistenceIgnoreState": true,
            "NSQuitAlwaysKeepsWindows": false
        ])
        DispatchQueue.main.async {
            AppRuntime.activateApplicationWindows()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            AppRuntime.activateApplicationWindows()
            AppRuntime.store.refreshOpenAIKeySourceInBackground()
        }
    }

    var body: some Scene {
        WindowGroup("Benefit Voice Navigator") {
            ContentView(store: AppRuntime.store)
                .frame(minWidth: 1360, minHeight: 780)
                .onAppear {
                    AppRuntime.activateApplicationWindows()
                }
        }
        .defaultSize(width: 1440, height: 860)
        .commands {
            NavigatorCommands(store: AppRuntime.store)
        }

        Settings {
            SettingsView(store: AppRuntime.store)
        }
    }
}

private final class BenefitVoiceNavigatorAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        AppRuntime.activateApplicationWindows()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            AppRuntime.activateApplicationWindows()
        }
    }
}

private struct NavigatorCommands: Commands {
    @ObservedObject var store: NavigatorStore

    var body: some Commands {
        CommandMenu("Navigator") {
            Button("Previous Routed Call") {
                store.selectPreviousRoutedCall()
            }
            .keyboardShortcut("[", modifiers: [.command])
            .disabled(!store.canAdvanceRoutedCall)

            Button("Next Routed Call") {
                store.selectNextRoutedCall()
            }
            .keyboardShortcut("]", modifiers: [.command])
            .disabled(!store.canAdvanceRoutedCall)

            Divider()

            Button(store.primaryCaseActionTitle) {
                Task { await store.performPrimaryCaseAction() }
            }
            .keyboardShortcut("r", modifiers: [.command])
            .disabled(!store.canPerformPrimaryCaseAction)

            Button("Test Voice Command") {
                rehearsePrimaryVoicePrompt()
            }
            .keyboardShortcut("r", modifiers: [.command, .option])
            .disabled(!store.canRehearsePrimaryVoicePrompt)

            Button("Append Confirmed Note") {
                store.appendConfirmedCallNote()
            }
            .keyboardShortcut(.return, modifiers: [.command])
            .disabled(!store.canAppendCallNote)

            Button("Queue Specialist Review") {
                store.queueRecommendedEscalation()
            }
            .keyboardShortcut("e", modifiers: [.command, .shift])
            .disabled(!store.canQueueEscalation)

            Button("Copy Specialist Handoff") {
                copySpecialistHandoff()
            }
            .disabled(!store.canCopyEscalationHandoff)

            Button("Copy Member Answer") {
                copyMemberAnswer()
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(!store.canCopyMemberAnswer)

            Button("Copy Call Note") {
                copyCallNote()
            }
            .keyboardShortcut("c", modifiers: [.command, .option])
            .disabled(!store.canCopyCallNote)

            Button("Copy Live Script") {
                copyLiveScript()
            }
            .keyboardShortcut("s", modifiers: [.command, .option])
            .disabled(!store.canCopyTalkTrack)

            Button(store.wrapUpPacketActionTitle) {
                copyWrapUpPacket()
            }
            .keyboardShortcut("p", modifiers: [.command, .shift])
            .disabled(!store.canCopyWrapUpPacket)

            Divider()

            Button("Toggle Voice Session") {
                Task { await store.toggleVoiceSession() }
            }
            .keyboardShortcut("l", modifiers: [.command, .shift])

            Button(store.realtimeConnectionCheckActionTitle) {
                Task { await store.checkRealtimeConnection() }
            }
            .keyboardShortcut("k", modifiers: [.command, .shift])
            .disabled(!store.canRunRealtimeConnectionCheck)

            Button("Reset Demo") {
                store.resetDemo()
            }
            .keyboardShortcut("0", modifiers: [.command])
        }
    }

    @MainActor
    private func copyMemberAnswer() {
        guard let answer = store.memberAnswerText else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(answer, forType: .string)
        store.markMemberAnswerCopied(answer)
    }

    @MainActor
    private func copyCallNote() {
        guard let note = store.callNoteForCopy else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(note, forType: .string)
        store.markCallNoteCopied(note)
    }

    @MainActor
    private func copyLiveScript() {
        guard let script = store.talkTrackForCopy else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(script, forType: .string)
        store.markTalkTrackCopied(script)
    }

    @MainActor
    private func copySpecialistHandoff() {
        guard let handoff = store.escalationHandoffForCopy else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(handoff, forType: .string)
        store.markEscalationHandoffCopied(handoff)
    }

    @MainActor
    private func copyWrapUpPacket() {
        guard let packet = store.wrapUpPacketForCopy else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(packet, forType: .string)
        store.markWrapUpPacketCopied(packet)
    }

    @MainActor
    private func rehearsePrimaryVoicePrompt() {
        guard let result = store.rehearsePrimaryVoicePromptSuggestion(),
              let pasteboardString = result.pasteboardString
        else { return }

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(pasteboardString, forType: .string)
        store.markWrapUpPacketCopied(pasteboardString)
    }
}

@MainActor
private enum AppRuntime {
    static let store = NavigatorStore()

    static func activateApplicationWindows() {
        let application = NSApplication.shared
        application.setActivationPolicy(.regular)
        NSRunningApplication.current.activate(options: [.activateAllWindows])
        application.activate(ignoringOtherApps: true)

        for window in application.windows where window.canBecomeKey {
            window.collectionBehavior.insert(.moveToActiveSpace)
            window.collectionBehavior.insert(.fullScreenPrimary)
            if window.title == "Benefit Voice Navigator" {
                centerPrimaryWindow(window)
            }
            if window.isMiniaturized {
                window.deminiaturize(nil)
            }
            window.makeKeyAndOrderFront(nil)
            window.orderFrontRegardless()
        }
    }

    private static func centerPrimaryWindow(_ window: NSWindow) {
        guard let screen = NSScreen.main else { return }
        let visibleFrame = screen.visibleFrame
        let width = min(max(window.frame.width, 1360), visibleFrame.width - 80)
        let height = min(max(window.frame.height, 780), visibleFrame.height - 80)
        let frame = NSRect(
            x: visibleFrame.midX - (width / 2),
            y: visibleFrame.midY - (height / 2),
            width: width,
            height: height
        )
        window.setFrame(frame, display: true)
    }
}
