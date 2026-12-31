@testable import QuadCastKit
import Testing

@Suite struct QuadCastReportTests {
    private func report(_ bytes: UInt8...) -> [UInt8] {
        bytes + [UInt8](repeating: 0, count: 64 - bytes.count)
    }

    @Test func encodesFullLengthReports() {
        #expect(QuadCastReport.encodeMute(true) == report(0x77, 0x06, 0x01))
        #expect(QuadCastReport.encodeMute(false) == report(0x77, 0x06, 0x00))
        #expect(QuadCastReport.encodeQuery(.queryMute) == report(0x77, 0x86))
        #expect(QuadCastReport.encodeQuery(.queryGain) == report(0x77, 0x88))
    }

    @Test(arguments: [
        ([0x77, 0x06, 0x00], .mute(false)),
        ([0x77, 0x06, 0x01], .mute(true)),
        ([0x77, 0x86, 0x00], .mute(false)),
        ([0x77, 0x86, 0x01], .mute(true)),
        ([0x77, 0x08, 0x00], .gainPercent(0)),
        ([0x77, 0x08, 0x64], .gainPercent(100)),
        ([0x77, 0x08, 0xff], .gainPercent(100)),
        ([0x77, 0x88, 0x49], .gainPercent(73)),
    ] as [([UInt8], QuadCastReport.Incoming)])
    func decodesStateReports(bytes: [UInt8], expected: QuadCastReport.Incoming) {
        #expect(QuadCastReport.decodeInput(reportID: 0x77, bytes: bytes) == expected)
    }

    @Test(arguments: [
        (0x05, [0x77, 0x06, 0x01]),
        (0x177, [0x77, 0x06, 0x01]),
        (0x77, [0x05, 0x06, 0x01]),
        (0x77, [0x77, 0x06]),
        (0x77, []),
        (0x77, [0x77, 0x42, 0x01]),
        (0x77, [0x77, 0x85, 0x01]),
    ] as [(UInt32, [UInt8])])
    func ignoresOtherReports(reportID: UInt32, bytes: [UInt8]) {
        #expect(QuadCastReport.decodeInput(reportID: reportID, bytes: bytes) == nil)
    }
}
