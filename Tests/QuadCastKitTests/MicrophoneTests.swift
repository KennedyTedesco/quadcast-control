import Foundation
@testable import QuadCastKit
import ServiceManagement
import Testing

@MainActor
private final class FakeHID: QuadCastHIDControlling {
    enum Command: Equatable { case setMuted(Bool), queryMute }

    var onEvent: ((QuadCastHIDEvent) -> Void)?
    var commands: [Command] = []

    func start() {}
    func stop() {}
    func setMuted(_ muted: Bool) -> Bool { record(.setMuted(muted)) }
    func queryMute() -> Bool { record(.queryMute) }

    private func record(_ command: Command) -> Bool {
        commands.append(command)
        return true
    }
}

@MainActor
private final class FakeAudio: QuadCastAudioControlling {
    var onEvent: ((QuadCastAudioEvent) -> Void)?
    var hardware: AudioGainSnapshot?
    var writes: [Double] = []
    var refreshCount = 0

    func start() {}
    func stop() {}

    func refresh() {
        refreshCount += 1
        if let hardware { onEvent?(.updated(hardware)) }
    }

    func setGain(_ scalar: Double) -> Bool {
        writes.append(scalar)
        return true
    }

    func attach(_ snapshot: AudioGainSnapshot) {
        hardware = snapshot
        onEvent?(.updated(snapshot))
    }
}

@MainActor
private func waitUntil(_ condition: () -> Bool) async throws {
    let deadline = ContinuousClock.now + .seconds(5)
    while !condition() {
        try #require(ContinuousClock.now < deadline, "Timed out")
        try await Task.sleep(for: .milliseconds(1))
    }
}

@MainActor
@Suite struct MicrophoneMuteTests {
    private let hid = FakeHID()
    private let audio = FakeAudio()

    private func makeMicrophone(retryDelays: [Duration] = [.seconds(60)]) -> Microphone {
        Microphone(hid: hid, audio: audio, autoMuteRetryDelays: retryDelays)
    }

    @Test func connectMutesAtOnceAndWaitsForTheDevice() {
        let microphone = makeMicrophone()
        hid.onEvent?(.connected)
        #expect(hid.commands == [.setMuted(true)])
        #expect(microphone.state == .connected(muted: nil))
        #expect(!microphone.isLive)

        hid.onEvent?(.muteChanged(true))
        #expect(microphone.state == .connected(muted: true))
    }

    @Test func connectRetriesThenQueriesWhenTheDeviceIsSilent() async throws {
        let microphone = makeMicrophone(retryDelays: [.milliseconds(1), .milliseconds(1)])
        hid.onEvent?(.connected)
        try await waitUntil { hid.commands.last == .queryMute }
        #expect(hid.commands == [.setMuted(true), .setMuted(true), .setMuted(true), .queryMute])
        #expect(microphone.state == .connected(muted: nil))
    }

    @Test(arguments: [QuadCastHIDEvent.muteChanged(true), .muteChanged(false), .disconnected])
    func retryStopsAfter(event: QuadCastHIDEvent) async throws {
        let microphone = makeMicrophone(retryDelays: [.milliseconds(10)])
        hid.onEvent?(.connected)
        hid.onEvent?(event)
        try await Task.sleep(for: .milliseconds(50))
        #expect(hid.commands == [.setMuted(true)])
        #expect(microphone.isConnected == (event != .disconnected))
    }

    @Test func stopEndsRetriesAndResetsState() async throws {
        let microphone = makeMicrophone(retryDelays: [.milliseconds(10)])
        hid.onEvent?(.connected)
        audio.attach(AudioGainSnapshot(scalar: 0.5))
        microphone.stop()
        try await Task.sleep(for: .milliseconds(50))
        #expect(hid.commands == [.setMuted(true)])
        #expect(microphone.state == .disconnected)
        #expect(microphone.gain == nil)
    }

    @Test func toggleSendsTheOppositeOfTheReportedState() {
        let microphone = makeMicrophone()
        microphone.toggleMute()
        #expect(hid.commands.isEmpty)

        hid.onEvent?(.connected)
        hid.commands = []
        microphone.toggleMute()
        #expect(hid.commands.isEmpty)

        hid.onEvent?(.muteChanged(true))
        microphone.toggleMute()
        #expect(hid.commands == [.setMuted(false)])
        #expect(microphone.isMuted == true)

        hid.onEvent?(.muteChanged(false))
        microphone.toggleMute()
        #expect(hid.commands == [.setMuted(false), .setMuted(true)])
    }

    @Test func wakeReadsTheStateAgain() {
        let microphone = makeMicrophone()
        microphone.handleSystemWake()
        #expect(hid.commands.isEmpty)
        #expect(audio.refreshCount == 0)

        hid.onEvent?(.connected)
        hid.commands = []
        microphone.handleSystemWake()
        #expect(hid.commands == [.setMuted(true)])

        hid.onEvent?(.muteChanged(false))
        hid.commands = []
        microphone.handleSystemWake()
        #expect(hid.commands == [.queryMute])
        #expect(audio.refreshCount == 2)
    }
}

@MainActor
@Suite struct MicrophoneGainTests {
    private let hid = FakeHID()
    private let audio = FakeAudio()
    private let half = AudioGainSnapshot(scalar: 0.5, decibels: 5, decibelRange: -10...20)

    private func makeMicrophone(settle: Duration = .seconds(60)) -> Microphone {
        Microphone(hid: hid, audio: audio, gainSettleDuration: settle)
    }

    @Test func followsTheAudioDevice() {
        let microphone = makeMicrophone()
        audio.attach(half)
        #expect(microphone.gain == half)

        let louder = AudioGainSnapshot(scalar: 0.6, decibels: 8, decibelRange: -10...20)
        audio.onEvent?(.updated(louder))
        #expect(microphone.gain == louder)

        audio.onEvent?(.detached)
        #expect(microphone.gain == nil)
    }

    @Test func setGainClampsAndInterpolatesDecibels() {
        let microphone = makeMicrophone()
        microphone.setGain(0.5)
        #expect(microphone.gain == nil)

        audio.attach(half)
        microphone.setGain(1.5)
        #expect(microphone.gain == AudioGainSnapshot(scalar: 1, decibels: 20, decibelRange: -10...20))
        microphone.setGain(-1)
        #expect(microphone.gain == AudioGainSnapshot(scalar: 0, decibels: -10, decibelRange: -10...20))
        #expect(audio.writes == [1, 0])
    }

    @Test func dragSkipsTinyWritesButKeepsTheFinalValue() {
        let microphone = makeMicrophone()
        audio.attach(half)
        microphone.beginGainAdjustment()
        microphone.setGain(0.501)
        #expect(audio.writes.isEmpty)
        microphone.setGain(0.51)
        microphone.setGain(0.512)
        #expect(audio.writes == [0.51])
        microphone.endGainAdjustment()
        #expect(audio.writes == [0.51, 0.512])
        #expect(!microphone.isAdjustingGain)
    }

    @Test func dragReachesTheLimits() {
        let microphone = makeMicrophone()
        audio.attach(half)
        microphone.beginGainAdjustment()
        microphone.setGain(0.998)
        microphone.setGain(1)
        #expect(audio.writes == [0.998, 1])
    }

    @Test func dragIgnoresEchoesAndThenReconciles() async throws {
        let microphone = makeMicrophone(settle: .milliseconds(20))
        audio.attach(half)
        microphone.beginGainAdjustment()
        microphone.setGain(0.8)
        audio.onEvent?(.updated(half))
        hid.onEvent?(.gainChanged)
        #expect(microphone.gain?.scalar == 0.8)

        microphone.endGainAdjustment()
        audio.onEvent?(.updated(half))
        #expect(microphone.gain?.scalar == 0.8)
        #expect(audio.refreshCount == 0)

        audio.hardware = AudioGainSnapshot(scalar: 0.79, decibels: 13.7, decibelRange: -10...20)
        try await waitUntil { audio.refreshCount == 1 }
        #expect(microphone.gain == audio.hardware)
    }

    @Test func unplugDuringDragDoesNotBlockTheNextDevice() {
        let microphone = makeMicrophone()
        audio.attach(half)
        microphone.beginGainAdjustment()
        audio.onEvent?(.detached)
        #expect(!microphone.isAdjustingGain)
        audio.attach(half)
        #expect(microphone.gain == half)
    }

    @Test func setGainOutsideADragIgnoresEchoesAndThenReconciles() async throws {
        let microphone = makeMicrophone(settle: .milliseconds(20))
        audio.attach(half)
        microphone.setGain(0.55)
        audio.onEvent?(.updated(half))
        #expect(microphone.gain?.scalar == 0.55)
        #expect(audio.writes == [0.55])

        audio.hardware = AudioGainSnapshot(scalar: 0.54)
        try await waitUntil { audio.refreshCount == 1 }
        #expect(microphone.gain == audio.hardware)
    }

    @Test func hidGainReportReadsTheAudioDevice() {
        let microphone = makeMicrophone()
        hid.onEvent?(.gainChanged)
        #expect(audio.refreshCount == 1)
        #expect(microphone.gain == nil)

        audio.attach(half)
        audio.hardware = AudioGainSnapshot(scalar: 0.42)
        hid.onEvent?(.gainChanged)
        #expect(audio.refreshCount == 2)
        #expect(microphone.gain == audio.hardware)
    }

    @Test(arguments: [
        (11.625, "+11.6 dB"), (-4.5, "-4.5 dB"), (0, "0.0 dB"), (-0.04, "0.0 dB"), (0.04, "0.0 dB"),
    ])
    func formatsDecibels(decibels: Double, expected: String) {
        #expect(AudioGainSnapshot(scalar: 0.5, decibels: decibels).formattedDecibels == expected)
    }

    @Test func hasNoDecibelTextWithoutDecibels() {
        #expect(AudioGainSnapshot(scalar: 0.5).formattedDecibels == nil)
    }
}

@MainActor
@Suite struct LoginItemTests {
    private final class FakeService: LoginItemService {
        struct Failure: Error {}

        var status = SMAppService.Status.notRegistered
        var statusAfterRegister: SMAppService.Status?
        var registerCount = 0

        func register() throws {
            registerCount += 1
            guard let statusAfterRegister else { throw Failure() }
            status = statusAfterRegister
        }

        func unregister() throws { status = .notRegistered }
        func openSystemSettings() {}
    }

    private let service = FakeService()

    private func withDefaults(_ body: (UserDefaults) -> Void) throws {
        let suite = "QuadCastKitTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        body(defaults)
    }

    @Test(arguments: [SMAppService.Status.enabled, .requiresApproval])
    func registersOnlyOnceAfterSuccess(status: SMAppService.Status) throws {
        try withDefaults { defaults in
            service.statusAfterRegister = status
            let loginItem = LoginItem(service: service, defaults: defaults, isRunningFromAppBundle: true)
            loginItem.registerOnFirstLaunch()
            #expect(loginItem.status == status)
            loginItem.setEnabled(false)
            loginItem.registerOnFirstLaunch()
            #expect(service.registerCount == 1)
            #expect(loginItem.status == .notRegistered)
        }
    }

    @Test func triesAgainAfterFailure() throws {
        try withDefaults { defaults in
            let loginItem = LoginItem(service: service, defaults: defaults, isRunningFromAppBundle: true)
            loginItem.registerOnFirstLaunch()
            #expect(!defaults.bool(forKey: LoginItem.didRegisterKey))
            service.statusAfterRegister = .enabled
            loginItem.registerOnFirstLaunch()
            #expect(service.registerCount == 2)
            #expect(defaults.bool(forKey: LoginItem.didRegisterKey))
        }
    }

    @Test func skipsOutsideAnAppBundle() throws {
        try withDefaults { defaults in
            service.statusAfterRegister = .enabled
            LoginItem(service: service, defaults: defaults, isRunningFromAppBundle: false).registerOnFirstLaunch()
            #expect(service.registerCount == 0)
            #expect(!defaults.bool(forKey: LoginItem.didRegisterKey))
        }
    }
}
