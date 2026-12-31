/// The 64-byte vendor HID report of the QuadCast 2. `PROTOCOL.md` documents the layout.
enum QuadCastReport {
    static let reportID: UInt8 = 0x77
    static let reportLength = 64

    enum Command: UInt8, Sendable {
        case mute = 0x06
        case gain = 0x08
        case queryMute = 0x86
        case queryGain = 0x88
    }

    enum Incoming: Sendable, Equatable {
        case mute(Bool)
        case gainPercent(Int)
    }

    static func encodeMute(_ muted: Bool) -> [UInt8] {
        encode(.mute, value: muted ? 1 : 0)
    }

    static func encodeQuery(_ command: Command) -> [UInt8] {
        encode(command, value: 0)
    }

    static func decodeInput(reportID: UInt32, bytes: UnsafeBufferPointer<UInt8>) -> Incoming? {
        guard reportID == UInt32(Self.reportID), bytes.count >= 3, bytes[0] == Self.reportID else { return nil }
        switch Command(rawValue: bytes[1]) {
        case .mute, .queryMute: return .mute(bytes[2] != 0)
        case .gain, .queryGain: return .gainPercent(min(Int(bytes[2]), 100))
        case nil: return nil
        }
    }

    static func decodeInput(reportID: UInt32, bytes: [UInt8]) -> Incoming? {
        bytes.withUnsafeBufferPointer { decodeInput(reportID: reportID, bytes: $0) }
    }

    private static func encode(_ command: Command, value: UInt8) -> [UInt8] {
        var report = [UInt8](repeating: 0, count: reportLength)
        report[0] = reportID
        report[1] = command.rawValue
        report[2] = value
        return report
    }
}
