import KeyboardShortcuts
import Observation

@MainActor
@Observable
final class Microphone {
    enum State {
        case disconnected
        case connected(muted: Bool?)
    }

    private(set) var state = State.disconnected
    @ObservationIgnored private var quadCast: QuadCast2?

    init() {
        let quadCast = QuadCast2 { [weak self] event in self?.handle(event) }
        self.quadCast = quadCast
        quadCast.start()
        KeyboardShortcuts.onKeyDown(for: .toggleMute) { [weak self] in self?.toggleMute() }
    }

    var isMuted: Bool? {
        guard case .connected(let muted) = state else { return nil }
        return muted
    }

    func toggleMute() {
        guard let isMuted else { return }
        quadCast?.setMuted(!isMuted)
    }

    private func handle(_ event: QuadCast2.Event) {
        switch event {
        case .connected:
            // The mic has no state query, so the state stays unknown until the device acknowledges this command.
            state = .connected(muted: nil)
            quadCast?.setMuted(true)
        case .disconnected:
            state = .disconnected
        case .muteChanged(let muted):
            state = .connected(muted: muted)
        }
    }
}
