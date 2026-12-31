import KeyboardShortcuts
import SwiftUI

package struct MicPanel: View {
    private let microphone: Microphone
    private let loginItem: LoginItem
    private let usesPreviewShortcut: Bool
    private let animated: Bool

    /// `KeyboardShortcuts` storage is not observable, so the panel keeps its own copy for the hint.
    @State private var shortcut: KeyboardShortcuts.Shortcut?

    /// With a `previewShortcut`, the panel does not read or write the shortcut in `UserDefaults`.
    package init(
        microphone: Microphone,
        loginItem: LoginItem,
        previewShortcut: KeyboardShortcuts.Shortcut? = nil,
        animated: Bool = true
    ) {
        self.microphone = microphone
        self.loginItem = loginItem
        self.animated = animated
        usesPreviewShortcut = previewShortcut != nil
        _shortcut = State(initialValue: previewShortcut ?? KeyboardShortcuts.getShortcut(for: .toggleMute))
    }

    package var body: some View {
        VStack(spacing: CardMetrics.spacing) {
            PanelHeader(state: microphone.state)
            HeroMicCard(microphone: microphone, shortcut: shortcut, animated: animated)
            PickupGainCard(microphone: microphone)
            SettingsCard(loginItem: loginItem, shortcut: $shortcut, usesPreviewShortcut: usesPreviewShortcut)
            QuitButton()
        }
        .padding(14)
        .frame(width: 300)
    }
}

private struct PanelHeader: View {
    let state: Microphone.State

    var body: some View {
        HStack {
            Text("QuadCast 2")
                .font(.headline)
            Spacer()
            HStack(spacing: 5) {
                Circle()
                    .fill(state == .connected(muted: false) ? Color.red : Color.secondary)
                    .frame(width: 6, height: 6)
                Text(status)
                    .font(.caption.weight(.medium))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .statusPill()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Status: \(status)")
        }
        .padding(.leading, 4)
        .animation(.easeInOut(duration: 0.2), value: state)
    }

    private var status: String {
        switch state {
        case .disconnected: "Offline"
        case .connected(muted: nil): "Muting…"
        case .connected(muted: true): "Muted"
        case .connected(muted: false): "Live"
        }
    }
}

private struct HeroMicCard: View {
    let microphone: Microphone
    let shortcut: KeyboardShortcuts.Shortcut?
    let animated: Bool

    var body: some View {
        Button {
            microphone.toggleMute()
        } label: {
            VStack(spacing: 8) {
                MicIllustration(
                    isLive: microphone.isLive,
                    isConnected: microphone.isConnected,
                    gain: microphone.gain?.scalar ?? 0,
                    animated: animated
                )
                VStack(spacing: 2) {
                    Text(title)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(microphone.isLive ? Color.red : Color.primary)
                        .contentTransition(.interpolate)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 14)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(HeroCardButtonStyle(mood: mood))
        .disabled(microphone.isMuted == nil)
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: microphone.state)
        // `.impact` plays only on iOS and watchOS. `.levelChange` plays on the trackpad of a Mac.
        .sensoryFeedback(.levelChange, trigger: microphone.isMuted)
        .help(help)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(title)
    }

    private var mood: HeroCardMood {
        switch microphone.state {
        case .disconnected: .unavailable
        case .connected(muted: false): .live
        case .connected: .muted
        }
    }

    private var title: String {
        switch microphone.state {
        case .disconnected: "Not connected"
        case .connected(muted: nil): "Muting…"
        case .connected(muted: true): "Muted"
        case .connected(muted: false): "Live"
        }
    }

    private var subtitle: String {
        switch (microphone.state, shortcut) {
        case (.disconnected, _): "Plug in your HyperX QuadCast 2"
        case (.connected(muted: nil), _): "Waiting for the mic to respond"
        case (_, let shortcut?): "Click mic or press \(shortcut.description)"
        case (.connected(muted: true), nil): "Click mic to go live"
        case (.connected(muted: false), nil): "Click mic to mute"
        }
    }

    private var help: String {
        switch microphone.state {
        case .disconnected: "Plug in your HyperX QuadCast 2 to control it"
        case .connected(muted: nil): "Waiting for the mic to respond"
        case .connected(muted: true): "Click to go live"
        case .connected(muted: false): "Click to mute"
        }
    }

    private var accessibilityLabel: String {
        switch microphone.state {
        case .disconnected: "Microphone"
        case .connected(muted: nil): "Mute microphone"
        case .connected(muted: true): "Unmute microphone"
        case .connected(muted: false): "Mute microphone"
        }
    }
}

private struct HeroCardButtonStyle: ButtonStyle {
    let mood: HeroCardMood

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .clipShape(CardMetrics.shape)
            .contentShape(CardMetrics.shape)
            .heroCard(mood)
            .overlay {
                CardMetrics.shape
                    .strokeBorder(mood == .live ? Color.red.opacity(0.45) : Color.primary.opacity(0.2), lineWidth: 1)
                    .opacity(isHovering && isEnabled ? 1 : 0)
            }
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.15), value: isHovering)
            .onHover { isHovering = $0 }
    }
}

private struct PickupGainCard: View {
    let microphone: Microphone

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "dial.medium")
                    .foregroundStyle(.secondary)
                Text("Pickup Gain")
                    .fontWeight(.medium)
                Spacer()
                readout
            }
            .font(.subheadline)
            .accessibilityHidden(true)
            GainSlider(
                value: microphone.gain?.scalar ?? 0,
                isLive: microphone.isLive,
                onChange: { microphone.setGain($0) },
                onEditingChanged: { isEditing in
                    if isEditing {
                        microphone.beginGainAdjustment()
                    } else {
                        microphone.endGainAdjustment()
                    }
                }
            )
            .disabled(microphone.gain == nil)
        }
        .padding(12)
        .moduleCard()
    }

    private var readout: some View {
        HStack(spacing: 6) {
            Text((microphone.gain?.percentage).map { "\($0)%" } ?? "—")
                .fontWeight(.semibold)
                .foregroundStyle(microphone.gain == nil ? .secondary : .primary)
            if let decibels = microphone.gain?.formattedDecibels {
                Text(decibels)
                    .foregroundStyle(.secondary)
            }
        }
        .monospacedDigit()
    }
}

private struct SettingsCard: View {
    let loginItem: LoginItem
    @Binding var shortcut: KeyboardShortcuts.Shortcut?
    let usesPreviewShortcut: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Shortcut")
                Spacer()
                recorder
                    .controlSize(.small)
                    .accessibilityLabel("Mute shortcut")
            }
            Divider()
            loginToggle
            if loginItem.status == .requiresApproval {
                Button("Approve in Login Items…") { loginItem.openSystemSettings() }
                    .buttonStyle(.plain)
                    .foregroundStyle(.link)
            }
        }
        .font(.callout)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .recessedCard()
    }

    private var loginToggle: some View {
        Toggle(isOn: Binding(
            get: { loginItem.status == .enabled },
            set: { loginItem.setEnabled($0) }
        )) {
            Text("Open at login")
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityLabel("Open at login")
        .toggleStyle(.switch)
        .controlSize(.small)
    }

    @ViewBuilder private var recorder: some View {
        if usesPreviewShortcut {
            KeyboardShortcuts.Recorder(shortcut: $shortcut)
        } else {
            KeyboardShortcuts.Recorder(for: .toggleMute) { shortcut = $0 }
        }
    }
}

private struct QuitButton: View {
    @State private var isHovering = false

    var body: some View {
        Button("Quit") { NSApplication.shared.terminate(nil) }
            .buttonStyle(.plain)
            .keyboardShortcut("q")
            .font(.callout)
            .foregroundStyle(isHovering ? .primary : .secondary)
            .onHover { isHovering = $0 }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, 4)
    }
}

#Preview("Live") {
    MicPanel(
        microphone: .preview(state: .connected(muted: false), gain: AudioGainSnapshot(scalar: 0.74, decibels: 11.6)),
        loginItem: .preview(),
        previewShortcut: .init(.f9)
    )
}

#Preview("Not connected") {
    MicPanel(
        microphone: .preview(state: .disconnected, gain: nil),
        loginItem: .preview(status: .requiresApproval),
        previewShortcut: .init(.f9)
    )
}
