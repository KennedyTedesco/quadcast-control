import Foundation
import IOKit.hid
import os

enum QuadCastHIDEvent: Sendable, Equatable {
    case connected
    case disconnected
    case muteChanged(Bool)
    case gainChanged
}

@MainActor
protocol QuadCastHIDControlling: AnyObject {
    var onEvent: ((QuadCastHIDEvent) -> Void)? { get set }

    func start()
    func stop()

    /// The device answers with a `.muteChanged` event when it applies the new state.
    @discardableResult func setMuted(_ muted: Bool) -> Bool
    /// The device answers with a `.muteChanged` event.
    @discardableResult func queryMute() -> Bool
}

/// The vendor HID channel of the HyperX QuadCast 2. `PROTOCOL.md` documents the reports.
@MainActor
final class QuadCast2: QuadCastHIDControlling {
    private static let vendorID = 0x03f0
    private static let productID = 0x07b4
    private static let logger = Logger(subsystem: "QuadCastControl", category: "HID")

    var onEvent: ((QuadCastHIDEvent) -> Void)?

    // `deinit` is not isolated, and it must free this buffer.
    nonisolated(unsafe) private let inputBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: QuadCastReport.reportLength)
    private var manager: IOHIDManager?
    private var device: IOHIDDevice?

    private var isStarted: Bool { manager != nil }

    deinit {
        inputBuffer.deallocate()
    }

    func start() {
        guard !isStarted else { return }
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        self.manager = manager

        let matching: [String: Int] = [kIOHIDVendorIDKey: Self.vendorID, kIOHIDProductIDKey: Self.productID]
        IOHIDManagerSetDeviceMatching(manager, matching as CFDictionary)
        // The C callbacks hold `self` and `inputBuffer` as raw pointers. `stop()` balances this retain.
        let context = Unmanaged.passRetained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, _, _, device in
            guard let context else { return }
            let quadCast = Unmanaged<QuadCast2>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { quadCast.attach(device) }
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { context, _, _, device in
            guard let context else { return }
            let quadCast = Unmanaged<QuadCast2>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { quadCast.detach(device) }
        }, context)
        // The callbacks call MainActor.assumeIsolated, so they must run on the main run loop.
        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        let result = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        if result != kIOReturnSuccess {
            Self.logger.error("IOHIDManagerOpen failed: 0x\(String(UInt32(bitPattern: result), radix: 16), privacy: .public)")
        }
    }

    func stop() {
        guard let manager else { return }
        unregisterInputReports()
        device = nil
        IOHIDManagerRegisterDeviceMatchingCallback(manager, nil, nil)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, nil, nil)
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        self.manager = nil
        Unmanaged.passUnretained(self).release()
    }

    @discardableResult
    func setMuted(_ muted: Bool) -> Bool {
        send(QuadCastReport.encodeMute(muted))
    }

    @discardableResult
    func queryMute() -> Bool {
        send(QuadCastReport.encodeQuery(.queryMute))
    }

    private func send(_ report: [UInt8]) -> Bool {
        guard let device else { return false }
        let result = IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, CFIndex(QuadCastReport.reportID), report, report.count)
        if result != kIOReturnSuccess {
            Self.logger.error("IOHIDDeviceSetReport failed: 0x\(String(UInt32(bitPattern: result), radix: 16), privacy: .public)")
        }
        return result == kIOReturnSuccess
    }

    private func attach(_ device: IOHIDDevice) {
        // One input buffer serves one device, so a second QuadCast 2 stays unused.
        guard self.device == nil else { return }
        self.device = device
        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDDeviceRegisterInputReportCallback(device, inputBuffer, QuadCastReport.reportLength, { context, _, sender, _, reportID, report, length in
            guard let context, let sender,
                  let incoming = QuadCastReport.decodeInput(reportID: reportID, bytes: UnsafeBufferPointer(start: report, count: length))
            else { return }
            let quadCast = Unmanaged<QuadCast2>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { quadCast.receive(incoming, from: sender) }
        }, context)
        onEvent?(.connected)
    }

    private func detach(_ device: IOHIDDevice) {
        guard device == self.device else { return }
        unregisterInputReports()
        self.device = nil
        onEvent?(.disconnected)
    }

    private func unregisterInputReports() {
        guard let device else { return }
        // IOKit finds the callback to remove by its context.
        IOHIDDeviceRegisterInputReportCallback(device, inputBuffer, 0, nil, Unmanaged.passUnretained(self).toOpaque())
    }

    private func receive(_ incoming: QuadCastReport.Incoming, from sender: UnsafeMutableRawPointer) {
        guard let device, sender == Unmanaged.passUnretained(device).toOpaque() else { return }
        switch incoming {
        case .mute(let muted): onEvent?(.muteChanged(muted))
        case .gainPercent: onEvent?(.gainChanged)
        }
    }
}
