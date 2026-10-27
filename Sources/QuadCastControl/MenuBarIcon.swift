import AppKit
import SwiftUI

struct MenuBarIcon: View {
    let state: Microphone.State

    var body: some View {
        Image(nsImage: image)
    }

    private var image: NSImage {
        let (symbol, color): (String, NSColor?) = switch state {
        case .disconnected: ("mic.badge.xmark", nil)
        case .connected(muted: false): ("mic.fill", .systemRed)
        case .connected: ("mic.slash.fill", nil)
        }
        var configuration = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
        if let color {
            configuration = configuration.applying(.init(paletteColors: [color]))
        }
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "QuadCast Control")!
            .withSymbolConfiguration(configuration)!
        // The menu bar draws a template image in its own color, so only an image that is not a template stays red.
        image.isTemplate = color == nil
        return image
    }
}
