// HID probe for HyperX QuadCast 2 (03f0:07b4 audio, 03f0:09af controller).
// usage:
//   probe listen <seconds>
//   probe send <seconds> <hex bytes, first byte = report id>     (output report)
//   probe feature <seconds> <hex bytes, first byte = report id>  (set feature)
//   probe getfeature <report id hex>
import Foundation
import IOKit.hid

let args = CommandLine.arguments
let mode = args.count > 1 ? args[1] : "listen"
let seconds = args.count > 2 ? Double(args[2]) ?? 5 : 5

func hex(_ p: UnsafePointer<UInt8>, _ n: Int) -> String {
    (0..<n).map { String(format: "%02x", p[$0]) }.joined(separator: " ")
}
func parseHex(_ s: [String]) -> [UInt8] {
    s.joined(separator: " ").split(whereSeparator: { $0 == " " || $0 == "," }).compactMap { UInt8($0, radix: 16) }
}

let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
let matches: [[String: Any]] = [
    [kIOHIDVendorIDKey: 0x03f0, kIOHIDProductIDKey: 0x07b4],
    [kIOHIDVendorIDKey: 0x03f0, kIOHIDProductIDKey: 0x09af],
]
IOHIDManagerSetDeviceMatchingMultiple(manager, matches as CFArray)
IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
let openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
print("manager open:", String(format: "0x%08x", openResult))

let devices = (IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>) ?? []
var buffers: [UnsafeMutablePointer<UInt8>] = []
var audio: IOHIDDevice?
for d in devices {
    let pid = IOHIDDeviceGetProperty(d, kIOHIDProductIDKey as CFString) as? Int ?? 0
    let page = IOHIDDeviceGetProperty(d, kIOHIDPrimaryUsagePageKey as CFString) as? Int ?? 0
    let name = IOHIDDeviceGetProperty(d, kIOHIDProductKey as CFString) as? String ?? "?"
    print(String(format: "device %@ pid=0x%04x page=0x%04x", name, pid, page))
    if pid == 0x07b4 { audio = d }
    let buf = UnsafeMutablePointer<UInt8>.allocate(capacity: 128)
    buffers.append(buf)
    let ctx = UnsafeMutableRawPointer(bitPattern: pid)
    IOHIDDeviceRegisterInputReportCallback(d, buf, 128, { ctx, _, _, _, reportID, report, length in
        let pid = Int(bitPattern: ctx)
        print(String(format: "[%.3f] pid=0x%04x id=0x%02x len=%d: ", Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 1000), pid, reportID, length) + hex(report, min(length, 16)))
    }, ctx)
}

func run(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }

switch mode {
case "send", "feature":
    guard let audio else { print("no audio device"); exit(1) }
    let bytes = parseHex(Array(args.dropFirst(3)))
    var payload = bytes
    if bytes[0] == 0x77 { payload += [UInt8](repeating: 0, count: max(0, 64 - bytes.count)) }
    run(0.3)
    let type = mode == "send" ? kIOHIDReportTypeOutput : kIOHIDReportTypeFeature
    let r = IOHIDDeviceSetReport(audio, type, CFIndex(payload[0]), payload, payload.count)
    print("set report", mode, hex(payload, min(payload.count, 16)), "->", String(format: "0x%08x", r))
    run(seconds)
case "getfeature":
    guard let audio else { print("no audio device"); exit(1) }
    let id = UInt8(args[2], radix: 16) ?? 0x9a
    var buf = [UInt8](repeating: 0, count: 64)
    buf[0] = id
    var len = CFIndex(buf.count)
    let r = IOHIDDeviceGetReport(audio, kIOHIDReportTypeFeature, CFIndex(id), &buf, &len)
    print("get feature", String(format: "0x%02x", id), "->", String(format: "0x%08x", r), "len", len, buf.prefix(len).map { String(format: "%02x", $0) }.joined(separator: " "))
default:
    print("listening for \(seconds)s")
    run(seconds)
}
