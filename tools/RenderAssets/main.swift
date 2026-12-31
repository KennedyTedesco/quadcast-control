// Draws the app icon and the screenshots of the README. Usage: swift run RenderAssets
// The screenshots are captures of a real window, because `ImageRenderer` cannot draw Liquid Glass. They need macOS 26,
// a Retina display, and the Screen Recording permission for the terminal. Each window takes the focus for a second.
import AppKit
import KeyboardShortcuts
import QuadCastKit
import SwiftUI

struct RenderError: LocalizedError {
    let errorDescription: String?

    init(_ description: String) { errorDescription = description }
}

@available(macOS 26, *)
struct Showcase: View {
    let colorScheme: ColorScheme
    let microphones: [Microphone]

    var body: some View {
        HStack(spacing: 56) {
            ForEach(microphones.indices, id: \.self) { index in
                PanelWindow(microphone: microphones[index])
            }
        }
        .padding(.horizontal, 72)
        .padding(.vertical, 60)
        .background { Wallpaper() }
        .environment(\.colorScheme, colorScheme)
    }
}

/// Draws the window that `MenuBarExtra` puts around the panel.
struct PanelWindow: View {
    let microphone: Microphone

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        let isDark = colorScheme == .dark
        MicPanel(
            microphone: microphone,
            loginItem: .preview(status: .enabled),
            previewShortcut: .init(.f9),
            animated: false
        )
        .background {
            shape
                .fill(isDark ? Color(red: 0.09, green: 0.09, blue: 0.12).opacity(0.72) : Color.white.opacity(0.62))
                .background(.ultraThinMaterial, in: shape)
                .overlay { shape.strokeBorder(.white.opacity(isDark ? 0.18 : 0.7), lineWidth: 0.5) }
                .shadow(color: .black.opacity(isDark ? 0.45 : 0.16), radius: 28, y: 16)
                .shadow(color: .black.opacity(isDark ? 0.3 : 0.08), radius: 3, y: 1)
        }
    }
}

@available(macOS 26, *)
struct Wallpaper: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        MeshGradient(
            width: 3,
            height: 3,
            points: [
                [0, 0], [0.5, 0], [1, 0],
                [0, 0.45], [0.58, 0.55], [1, 0.4],
                [0, 1], [0.45, 1], [1, 1],
            ],
            colors: colorScheme == .dark ? Self.dark : Self.light
        )
    }

    private static let dark = [
        Color(red: 0.03, green: 0.05, blue: 0.14), Color(red: 0.06, green: 0.09, blue: 0.26), Color(red: 0.05, green: 0.06, blue: 0.18),
        Color(red: 0.05, green: 0.16, blue: 0.36), Color(red: 0.17, green: 0.19, blue: 0.50), Color(red: 0.22, green: 0.13, blue: 0.42),
        Color(red: 0.03, green: 0.09, blue: 0.22), Color(red: 0.05, green: 0.22, blue: 0.40), Color(red: 0.07, green: 0.06, blue: 0.20),
    ]
    private static let light = [
        Color(red: 0.86, green: 0.94, blue: 1.00), Color(red: 0.76, green: 0.89, blue: 1.00), Color(red: 0.88, green: 0.90, blue: 1.00),
        Color(red: 0.62, green: 0.84, blue: 0.98), Color(red: 0.72, green: 0.82, blue: 0.99), Color(red: 0.84, green: 0.80, blue: 0.98),
        Color(red: 0.80, green: 0.93, blue: 0.98), Color(red: 0.66, green: 0.86, blue: 0.97), Color(red: 0.93, green: 0.90, blue: 0.99),
    ]
}

/// A borderless window cannot become key by default, and only the key window draws its controls in their active look.
final class KeyableWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

func run(_ tool: String, _ arguments: String...) throws {
    let process = try Process.run(URL(filePath: tool), arguments: arguments)
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw RenderError("\(tool) failed with status \(process.terminationStatus)")
    }
}

@MainActor
func writeIcon(points: Int, scale: Int, to url: URL) throws {
    let renderer = ImageRenderer(content: AppIconView().frame(width: CGFloat(points), height: CGFloat(points)))
    renderer.scale = CGFloat(scale)
    guard
        let image = renderer.cgImage,
        let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { throw RenderError("Cannot draw \(url.lastPathComponent)") }
    try png.write(to: url)
}

@available(macOS 26, *)
@MainActor
func capture(_ showcase: Showcase, to url: URL) throws {
    guard let screen = NSScreen.screens.first(where: { $0.backingScaleFactor == 2 }) else {
        throw RenderError("The screenshots need a Retina display")
    }
    let content = NSHostingView(rootView: showcase)
    let size = content.fittingSize
    let window = KeyableWindow(
        contentRect: NSRect(
            x: screen.visibleFrame.midX - size.width / 2,
            y: screen.visibleFrame.midY - size.height / 2,
            width: size.width,
            height: size.height
        ),
        styleMask: .borderless,
        backing: .buffered,
        defer: false
    )
    window.isReleasedWhenClosed = false
    window.appearance = NSAppearance(named: showcase.colorScheme == .dark ? .darkAqua : .aqua)
    window.colorSpace = .sRGB
    window.contentView = content
    NSApplication.shared.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
    window.makeFirstResponder(nil)
    defer { window.close() }
    // The window server needs some frames before the glass has its final look.
    let deadline = Date.now + 1
    while let event = NSApplication.shared.nextEvent(matching: .any, until: deadline, inMode: .default, dequeue: true) {
        NSApplication.shared.sendEvent(event)
    }
    try run("/usr/sbin/screencapture", "-x", "-o", "-l\(window.windowNumber)", url.path)
    // The capture has the color profile of the display.
    try run("/usr/bin/sips", "--matchTo", "/System/Library/ColorSync/Profiles/sRGB Profile.icc", url.path)
}

@MainActor
func writeIcons(resources: URL, assets: URL) throws {
    let iconset = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).iconset")
    try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: iconset) }
    for points in [16, 32, 128, 256, 512] {
        try writeIcon(points: points, scale: 1, to: iconset.appending(path: "icon_\(points)x\(points).png"))
        try writeIcon(points: points, scale: 2, to: iconset.appending(path: "icon_\(points)x\(points)@2x.png"))
    }
    try run("/usr/bin/iconutil", "-c", "icns", "-o", resources.appending(path: "AppIcon.icns").path, iconset.path)
    try writeIcon(points: 512, scale: 1, to: assets.appending(path: "app-icon.png"))
}

@available(macOS 26, *)
@MainActor
func captureScreenshots(assets: URL) throws {
    try capture(
        Showcase(colorScheme: .dark, microphones: [
            .preview(state: .connected(muted: false), gain: AudioGainSnapshot(scalar: 0.7368421, decibels: 11.625)),
            .preview(state: .connected(muted: true), gain: AudioGainSnapshot(scalar: 0.5, decibels: 4.875)),
        ]),
        to: assets.appending(path: "hero.png")
    )
    try capture(
        Showcase(colorScheme: .light, microphones: [
            .preview(state: .connected(muted: false), gain: AudioGainSnapshot(scalar: 0.68, decibels: 10)),
            .preview(state: .disconnected, gain: nil),
        ]),
        to: assets.appending(path: "light-and-states.png")
    )
}

let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../..").standardizedFileURL
let resources = root.appending(path: "Resources")
let assets = root.appending(path: "assets")

// The screenshots show the default blue accent, not the accent of this Mac. The switch ignores `tint`.
UserDefaults.standard.setVolatileDomain(["AppleAccentColor": 4], forName: UserDefaults.argumentDomain)
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.finishLaunching()
for directory in [resources, assets] {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
}
try writeIcons(resources: resources, assets: assets)
if #available(macOS 26, *) {
    try captureScreenshots(assets: assets)
} else {
    throw RenderError("The screenshots need macOS 26")
}
