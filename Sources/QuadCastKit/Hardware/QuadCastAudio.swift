import AudioToolbox
import CoreAudio
import Foundation
import os

package struct AudioGainSnapshot: Sendable, Equatable {
    /// The position in the gain range, from 0 to 1.
    package let scalar: Double
    package let decibels: Double?
    package let decibelRange: ClosedRange<Double>?

    package var percentage: Int { Int((scalar * 100).rounded()) }

    package var formattedDecibels: String? {
        decibels.map { decibels in
            let rounded = (decibels * 10).rounded() / 10
            // The `+` flag prints a sign for zero too.
            let format = rounded == 0 ? "0.0 dB" : "%+.1f dB"
            return String(format: format, locale: Locale(identifier: "en_US_POSIX"), rounded)
        }
    }

    package init(scalar: Double, decibels: Double? = nil, decibelRange: ClosedRange<Double>? = nil) {
        self.scalar = min(max(scalar, 0), 1)
        self.decibels = decibels
        self.decibelRange = decibelRange
    }

    /// Estimates the decibels at the new position, because the exact value needs a read of the device.
    package func updating(scalar: Double) -> AudioGainSnapshot {
        let clamped = min(max(scalar, 0), 1)
        return AudioGainSnapshot(
            scalar: clamped,
            decibels: decibelRange.map { $0.lowerBound + clamped * ($0.upperBound - $0.lowerBound) } ?? decibels,
            decibelRange: decibelRange
        )
    }
}

enum QuadCastAudioEvent: Sendable, Equatable {
    case updated(AudioGainSnapshot)
    case detached
}

@MainActor
protocol QuadCastAudioControlling: AnyObject {
    var onEvent: ((QuadCastAudioEvent) -> Void)? { get set }

    func start()
    func stop()

    /// Reads the device again and always reports the result, also when the gain did not change.
    func refresh()
    @discardableResult func setGain(_ scalar: Double) -> Bool
}

/// The CoreAudio input volume of the QuadCast 2, which is the hardware gain of the mic.
@MainActor
final class QuadCastAudio: QuadCastAudioControlling {
    private struct Device {
        let id: AudioObjectID
        let gainAddresses: [AudioObjectPropertyAddress]
    }

    private static let modelIdentifier = "03F0:07B4"
    private static let logger = Logger(subsystem: "QuadCastControl", category: "Audio")
    private static let systemObject = AudioObjectID(kAudioObjectSystemObject)

    var onEvent: ((QuadCastAudioEvent) -> Void)?

    private var isStarted = false
    private var device: Device?
    private var lastSnapshot: AudioGainSnapshot?
    private var systemListeners: [PropertyListener] = []
    private var deviceListeners: [PropertyListener] = []

    func start() {
        guard !isStarted else { return }
        isStarted = true
        systemListeners = [
            PropertyListener(Self.systemObject, .init(kAudioHardwarePropertyDevices)) { [weak self] in
                self?.rescan()
            },
            PropertyListener(Self.systemObject, .init(kAudioHardwarePropertyServiceRestarted)) { [weak self] in
                // A restart of coreaudiod drops the device listeners, also when the device keeps its ID.
                self?.detach()
                self?.rescan()
            },
        ].compactMap { $0 }
        rescan()
    }

    func stop() {
        isStarted = false
        systemListeners = []
        clearDevice()
    }

    func refresh() {
        guard isStarted else { return }
        let previousID = device?.id
        rescan()
        guard let device, device.id == previousID, let snapshot = Self.snapshot(of: device) else { return }
        lastSnapshot = snapshot
        onEvent?(.updated(snapshot))
    }

    @discardableResult
    func setGain(_ scalar: Double) -> Bool {
        guard let device else { return false }
        let value = Float32(min(max(scalar, 0), 1))
        var succeeded = true
        for address in device.gainAddresses {
            let status = PropertyAccess.write(value, to: device.id, address)
            if status != noErr {
                Self.logger.error("Gain write failed: \(status, privacy: .public)")
                succeeded = false
            }
        }
        return succeeded
    }

    private func rescan() {
        // A listener block that is already in the main queue still runs after `stop()`.
        guard isStarted else { return }
        let found = Self.findDevice()
        guard found?.id != device?.id else { return }
        detach()
        if let found { attach(found) }
    }

    private func attach(_ device: Device) {
        guard let snapshot = Self.snapshot(of: device) else {
            Self.logger.error("Gain read failed on device \(device.id, privacy: .public)")
            return
        }
        self.device = device
        lastSnapshot = snapshot
        let gainAddresses: [AudioObjectPropertyAddress] = [
            .init(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope: kAudioObjectPropertyScopeInput),
            .init(kAudioDevicePropertyVolumeScalar, scope: kAudioObjectPropertyScopeInput, element: kAudioObjectPropertyElementWildcard),
        ]
        deviceListeners = gainAddresses.compactMap { address in
            PropertyListener(device.id, address) { [weak self] in self?.gainDidChange() }
        }
        if let aliveListener = PropertyListener(device.id, .init(kAudioDevicePropertyDeviceIsAlive), handler: { [weak self] in self?.rescan() }) {
            deviceListeners.append(aliveListener)
        }
        onEvent?(.updated(snapshot))
    }

    private func detach() {
        guard device != nil else { return }
        clearDevice()
        onEvent?(.detached)
    }

    private func clearDevice() {
        deviceListeners = []
        device = nil
        lastSnapshot = nil
    }

    private func gainDidChange() {
        guard let device, let snapshot = Self.snapshot(of: device), snapshot != lastSnapshot else { return }
        lastSnapshot = snapshot
        onEvent?(.updated(snapshot))
    }

    private static func findDevice() -> Device? {
        for id in PropertyAccess.readObjectIDs(systemObject, .init(kAudioHardwarePropertyDevices)) {
            guard let modelUID = PropertyAccess.readString(id, .init(kAudioDevicePropertyModelUID)),
                  modelUID.range(of: modelIdentifier, options: .caseInsensitive) != nil,
                  // A device that is going away can stay in the list for a moment.
                  PropertyAccess.read(id, .init(kAudioDevicePropertyDeviceIsAlive), initial: UInt32(0)) != 0
            else { continue }
            let addresses = gainAddresses(of: id)
            if !addresses.isEmpty { return Device(id: id, gainAddresses: addresses) }
        }
        return nil
    }

    private static func gainAddresses(of id: AudioObjectID) -> [AudioObjectPropertyAddress] {
        func scalarAddress(_ element: AudioObjectPropertyElement) -> AudioObjectPropertyAddress {
            .init(kAudioDevicePropertyVolumeScalar, scope: kAudioObjectPropertyScopeInput, element: element)
        }
        let main: [AudioObjectPropertyAddress] = [
            .init(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope: kAudioObjectPropertyScopeInput),
            scalarAddress(kAudioObjectPropertyElementMain),
        ]
        if let address = main.first(where: { PropertyAccess.isSettable(id, $0) }) { return [address] }
        return [scalarAddress(1), scalarAddress(2)].filter { PropertyAccess.isSettable(id, $0) }
    }

    private static func snapshot(of device: Device) -> AudioGainSnapshot? {
        guard let address = device.gainAddresses.first,
              let scalar = PropertyAccess.read(device.id, address, initial: Float32(0))
        else { return nil }
        return AudioGainSnapshot(
            scalar: Double(scalar),
            decibels: firstElementValue(device.id, kAudioDevicePropertyVolumeDecibels, initial: Float32(0)).map(Double.init),
            decibelRange: firstElementValue(device.id, kAudioDevicePropertyVolumeRangeDecibels, initial: AudioValueRange())
                .flatMap { $0.mMinimum <= $0.mMaximum ? $0.mMinimum...$0.mMaximum : nil }
        )
    }

    private static func firstElementValue<Value: BitwiseCopyable>(
        _ id: AudioObjectID, _ selector: AudioObjectPropertySelector, initial: Value
    ) -> Value? {
        for element: AudioObjectPropertyElement in [kAudioObjectPropertyElementMain, 1] {
            let address = AudioObjectPropertyAddress(selector, scope: kAudioObjectPropertyScopeInput, element: element)
            if let value = PropertyAccess.read(id, address, initial: initial) { return value }
        }
        return nil
    }
}

/// A CoreAudio property listener that stays registered for the lifetime of the object.
private final class PropertyListener {
    private let object: AudioObjectID
    private var address: AudioObjectPropertyAddress
    // CoreAudio finds the listener to remove by block identity. A Swift closure becomes a new block on each call.
    private let block: @convention(block) (UInt32, UnsafePointer<AudioObjectPropertyAddress>) -> Void

    init?(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress, handler: @escaping @MainActor () -> Void) {
        self.object = object
        self.address = address
        block = { _, _ in MainActor.assumeIsolated { handler() } }
        guard AudioObjectAddPropertyListenerBlock(object, &self.address, .main, block) == noErr else { return nil }
    }

    deinit {
        AudioObjectRemovePropertyListenerBlock(object, &address, .main, block)
    }
}

private enum PropertyAccess {
    static func read<Value: BitwiseCopyable>(
        _ object: AudioObjectID, _ address: AudioObjectPropertyAddress, initial: Value
    ) -> Value? {
        var address = address
        var value = initial
        var size = UInt32(MemoryLayout<Value>.size)
        let status = AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value)
        return status == noErr ? value : nil
    }

    static func readString(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> String? {
        var address = address
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value)
        return status == noErr ? value?.takeRetainedValue() as String? : nil
    }

    static func readObjectIDs(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> [AudioObjectID] {
        var address = address
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr else { return [] }
        let stride = MemoryLayout<AudioObjectID>.stride
        var ids = [AudioObjectID](repeating: kAudioObjectUnknown, count: Int(size) / stride)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return Array(ids.prefix(Int(size) / stride))
    }

    static func write(_ value: Float32, to object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> OSStatus {
        var address = address
        var value = value
        return AudioObjectSetPropertyData(object, &address, 0, nil, UInt32(MemoryLayout<Float32>.size), &value)
    }

    static func isSettable(_ object: AudioObjectID, _ address: AudioObjectPropertyAddress) -> Bool {
        var address = address
        var settable: DarwinBoolean = false
        return AudioObjectHasProperty(object, &address)
            && AudioObjectIsPropertySettable(object, &address, &settable) == noErr
            && settable.boolValue
    }
}

private extension AudioObjectPropertyAddress {
    init(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
        element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain
    ) {
        self.init(mSelector: selector, mScope: scope, mElement: element)
    }
}
