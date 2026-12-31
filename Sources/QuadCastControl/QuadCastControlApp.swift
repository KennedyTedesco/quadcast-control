import AppKit
import KeyboardShortcuts
import QuadCastKit
import SwiftUI

@main
struct QuadCastControlApp: App {
    @State private var microphone: Microphone
    @State private var loginItem = LoginItem()

    init() {
        let microphone = Microphone()
        _microphone = State(initialValue: microphone)
        KeyboardShortcuts.onKeyDown(for: .toggleMute) { microphone.toggleMute() }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { microphone.handleSystemWake() }
        }
    }

    var body: some Scene {
        MenuBarExtra {
            MicPanel(microphone: microphone, loginItem: loginItem)
                .onAppear { loginItem.refresh() }
        } label: {
            MenuBarIcon(state: microphone.state)
                .task { loginItem.registerOnFirstLaunch() }
        }
        .menuBarExtraStyle(.window)
    }
}
