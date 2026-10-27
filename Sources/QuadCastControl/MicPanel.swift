import KeyboardShortcuts
import SwiftUI

struct MicPanel: View {
    let microphone: Microphone
    let loginItem: LoginItem

    var body: some View {
        VStack(spacing: 14) {
            header
            micButton
            status
            Divider()
            footer
        }
        .padding(16)
        .frame(width: 260)
    }

    private var isLive: Bool { microphone.isMuted == false }

    private var isConnected: Bool {
        if case .connected = microphone.state { true } else { false }
    }

    private var header: some View {
        HStack {
            Text("QuadCast 2")
                .font(.headline)
            Spacer()
            HStack(spacing: 5) {
                Circle()
                    .fill(isConnected ? Color.green : Color.secondary)
                    .frame(width: 6, height: 6)
                Text(isConnected ? "Connected" : "Not connected")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private var micButton: some View {
        Button {
            microphone.toggleMute()
        } label: {
            MicIllustration(isLive: isLive, isConnected: isConnected)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .disabled(microphone.isMuted == nil)
        .animation(.spring(response: 0.35, dampingFraction: 0.65), value: isLive)
        .sensoryFeedback(.levelChange, trigger: microphone.isMuted)
        .help(isLive ? "Click to mute" : "Click to go live")
        .accessibilityLabel(isLive ? "Mute microphone" : "Unmute microphone")
    }

    private var status: some View {
        VStack(spacing: 2) {
            Text(statusTitle)
                .font(.title3.weight(.semibold))
                .foregroundStyle(isLive ? Color.red : Color.primary)
                .contentTransition(.interpolate)
                .animation(.easeInOut(duration: 0.2), value: statusTitle)
            Text(isConnected ? "Click the mic or press the shortcut" : "Connect your QuadCast 2")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var statusTitle: String {
        switch microphone.state {
        case .disconnected: "Not connected"
        case .connected(muted: nil): "Muting…"
        case .connected(muted: true): "Muted"
        case .connected(muted: false): "Live"
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Shortcut")
                Spacer()
                KeyboardShortcuts.Recorder(for: .toggleMute)
                    .controlSize(.small)
            }
            HStack {
                Toggle("Open at login", isOn: Binding(
                    get: { loginItem.status == .enabled },
                    set: { loginItem.setEnabled($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.mini)
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
                    .buttonStyle(.borderless)
                    .keyboardShortcut("q")
            }
            if loginItem.status == .requiresApproval {
                Button("Approve in Login Items…") { loginItem.openSystemSettings() }
                    .buttonStyle(.link)
            }
        }
        .font(.callout)
    }
}

private struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
