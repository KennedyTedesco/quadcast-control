import Foundation
import Observation

@MainActor
@Observable
package final class Microphone {
    package enum State: Sendable, Equatable {
        case disconnected
        /// `muted` is `nil` until the device reports its state.
        case connected(muted: Bool?)
    }

    private static let minimumDragWrite = 0.004

    package private(set) var state = State.disconnected
    /// `nil` while Core Audio does not report the mic.
    package private(set) var gain: AudioGainSnapshot?

    @ObservationIgnored private(set) var isAdjustingGain = false
    @ObservationIgnored private let hid: any QuadCastHIDControlling
    @ObservationIgnored private let audio: any QuadCastAudioControlling
    @ObservationIgnored private let autoMuteRetryDelays: [Duration]
    @ObservationIgnored private let gainSettleDuration: Duration
    @ObservationIgnored private var autoMuteTask: Task<Void, Never>?
    /// Not `nil` during the settle window, when the device still reports the values of the last drag.
    @ObservationIgnored private var settleTask: Task<Void, Never>?
    @ObservationIgnored private var lastWrittenGain: Double?

    package convenience init() {
        self.init(hid: QuadCast2(), audio: QuadCastAudio())
    }

    init(
        hid: any QuadCastHIDControlling,
        audio: any QuadCastAudioControlling,
        autoMuteRetryDelays: [Duration] = [.milliseconds(250), .milliseconds(500), .milliseconds(1000)],
        gainSettleDuration: Duration = .milliseconds(150),
        autoStart: Bool = true
    ) {
        self.hid = hid
        self.audio = audio
        self.autoMuteRetryDelays = autoMuteRetryDelays
        self.gainSettleDuration = gainSettleDuration
        hid.onEvent = { [weak self] event in self?.handle(event) }
        audio.onEvent = { [weak self] event in self?.handle(event) }
        if autoStart { start() }
    }

    package var isConnected: Bool { state != .disconnected }

    package var isMuted: Bool? {
        guard case .connected(let muted) = state else { return nil }
        return muted
    }

    package var isLive: Bool { isMuted == false }

    func start() {
        hid.start()
        audio.start()
    }

    func stop() {
        hid.stop()
        audio.stop()
        cancelAutoMute()
        state = .disconnected
        clearGain()
    }

    package func toggleMute() {
        guard let isMuted else { return }
        hid.setMuted(!isMuted)
    }

    package func handleSystemWake() {
        guard isConnected else { return }
        audio.refresh()
        if isMuted == nil {
            muteUntilAcknowledged()
        } else {
            hid.queryMute()
        }
    }

    func beginGainAdjustment() {
        cancelSettle()
        lastWrittenGain = gain?.scalar
        isAdjustingGain = true
    }

    func setGain(_ value: Double) {
        guard let updated = gain?.updating(scalar: value) else { return }
        gain = updated
        guard isAdjustingGain else {
            write(updated.scalar)
            settle()
            return
        }
        if shouldWriteDuringDrag(updated.scalar) { write(updated.scalar) }
    }

    func endGainAdjustment() {
        guard isAdjustingGain else { return }
        isAdjustingGain = false
        if let gain, gain.scalar != lastWrittenGain { write(gain.scalar) }
        settle()
    }

    private func handle(_ event: QuadCastHIDEvent) {
        switch event {
        case .connected:
            state = .connected(muted: nil)
            muteUntilAcknowledged()
        case .disconnected:
            cancelAutoMute()
            state = .disconnected
        case .muteChanged(let muted):
            guard isConnected else { return }
            cancelAutoMute()
            state = .connected(muted: muted)
        case .gainChanged:
            // The percentage of the report has another scale than Core Audio, so it only triggers a read.
            guard acceptsDeviceGain else { return }
            audio.refresh()
        }
    }

    private func handle(_ event: QuadCastAudioEvent) {
        switch event {
        case .updated(let snapshot):
            guard acceptsDeviceGain else { return }
            gain = snapshot
        case .detached:
            clearGain()
        }
    }

    private func muteUntilAcknowledged() {
        cancelAutoMute()
        hid.setMuted(true)
        autoMuteTask = Task { [weak self, autoMuteRetryDelays] in
            for delay in autoMuteRetryDelays {
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled, let self, state == .connected(muted: nil) else { return }
                hid.setMuted(true)
            }
            guard !Task.isCancelled, let self, state == .connected(muted: nil) else { return }
            hid.queryMute()
        }
    }

    private func cancelAutoMute() {
        autoMuteTask?.cancel()
        autoMuteTask = nil
    }

    private var acceptsDeviceGain: Bool { !isAdjustingGain && settleTask == nil }

    private func shouldWriteDuringDrag(_ value: Double) -> Bool {
        guard let lastWrittenGain else { return true }
        let isNewLimit = (value == 0 || value == 1) && value != lastWrittenGain
        return isNewLimit || abs(value - lastWrittenGain) >= Self.minimumDragWrite
    }

    private func write(_ value: Double) {
        if audio.setGain(value) { lastWrittenGain = value }
    }

    private func settle() {
        cancelSettle()
        settleTask = Task { [weak self, gainSettleDuration] in
            try? await Task.sleep(for: gainSettleDuration)
            guard !Task.isCancelled, let self else { return }
            settleTask = nil
            audio.refresh()
        }
    }

    private func cancelSettle() {
        settleTask?.cancel()
        settleTask = nil
    }

    private func clearGain() {
        cancelSettle()
        // The slider can go away in the middle of a drag, and then it never reports the end of the drag.
        isAdjustingGain = false
        lastWrittenGain = nil
        gain = nil
    }
}

extension Microphone {
    /// A microphone with a fixed state that uses no hardware.
    package static func preview(
        state: State = .connected(muted: true),
        gain: AudioGainSnapshot? = AudioGainSnapshot(scalar: 0.7, decibels: 10.6, decibelRange: -9.375...19.125)
    ) -> Microphone {
        let microphone = Microphone(hid: InertHID(), audio: InertAudio(), autoStart: false)
        microphone.state = state
        microphone.gain = gain
        return microphone
    }
}

private final class InertHID: QuadCastHIDControlling {
    var onEvent: ((QuadCastHIDEvent) -> Void)?
    func start() {}
    func stop() {}
    func setMuted(_ muted: Bool) -> Bool { true }
    func queryMute() -> Bool { true }
}

private final class InertAudio: QuadCastAudioControlling {
    var onEvent: ((QuadCastAudioEvent) -> Void)?
    func start() {}
    func stop() {}
    func refresh() {}
    func setGain(_ scalar: Double) -> Bool { true }
}
