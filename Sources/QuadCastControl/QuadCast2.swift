import Foundation
import IOKit.hid

/// The vendor HID mute channel of the HyperX QuadCast 2. `PROTOCOL.md` documents the reports.
@MainActor
final class QuadCast2 {
    enum Event {
        case connected
        case disconnected
        case muteChanged(Bool)
    }

    private static let vendorID = 0x03f0
    private static let productID = 0x07b4
    private static let reportID: UInt8 = 0x77
    private static let muteCommand: UInt8 = 0x06
    private static let reportLength = 64

    private let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    private let inputBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: reportLength)
    private let onEvent: (Event) -> Void
    private var device: IOHIDDevice?

    init(onEvent: @escaping (Event) -> Void) {
        self.onEvent = onEvent
    }

    func start() {
        let matching: [String: Int] = [kIOHIDVendorIDKey: Self.vendorID, kIOHIDProductIDKey: Self.productID]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, _, _, device in
            let quadCast = Unmanaged<QuadCast2>.fromOpaque(context!).takeUnretainedValue()
            MainActor.assumeIsolated { quadCast.attach(device) }
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { context, _, _, device in
            let quadCast = Unmanaged<QuadCast2>.fromOpaque(context!).takeUnretainedValue()
            MainActor.assumeIsolated { quadCast.detach(device) }
        }, context)
        // The callbacks call MainActor.assumeIsolated, so they must run on the main run loop.
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    /// The device answers with a `.muteChanged` event when it applies the new state.
    @discardableResult
    func setMuted(_ muted: Bool) -> Bool {
        guard let device else { return false }
        var report = [UInt8](repeating: 0, count: Self.reportLength)
        report[0] = Self.reportID
        report[1] = Self.muteCommand
        report[2] = muted ? 1 : 0
        let result = IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, CFIndex(Self.reportID), report, report.count)
        return result == kIOReturnSuccess
    }

    private func attach(_ device: IOHIDDevice) {
        self.device = device
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(device, inputBuffer, Self.reportLength, { context, _, _, _, reportID, report, length in
            let quadCast = Unmanaged<QuadCast2>.fromOpaque(context!).takeUnretainedValue()
            guard reportID == QuadCast2.reportID, length >= 3, report[1] == QuadCast2.muteCommand else { return }
            let muted = report[2] != 0
            MainActor.assumeIsolated { quadCast.onEvent(.muteChanged(muted)) }
        }, context)
        onEvent(.connected)
    }

    private func detach(_ device: IOHIDDevice) {
        guard device == self.device else { return }
        self.device = nil
        onEvent(.disconnected)
    }
}
