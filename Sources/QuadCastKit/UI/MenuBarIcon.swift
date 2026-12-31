import AppKit
import SwiftUI

package struct MenuBarIcon: View {
    private let state: Microphone.State

    package init(state: Microphone.State) {
        self.state = state
    }

    package var body: some View {
        Image(nsImage: Self.makeImage(for: state))
    }

    static func makeImage(for state: Microphone.State) -> NSImage {
        let (symbols, color, description): ([String], NSColor?, String) = switch state {
        case .disconnected: (["mic.badge.xmark", "mic.slash"], nil, "QuadCast 2: Not connected")
        case .connected(muted: false): (["mic.fill"], .systemRed, "QuadCast 2: Live")
        case .connected(muted: true): (["mic.slash.fill"], nil, "QuadCast 2: Muted")
        case .connected(muted: nil): (["mic.slash.fill"], nil, "QuadCast 2: Muting")
        }
        var configuration = NSImage.SymbolConfiguration(pointSize: 14.5, weight: .medium)
        if let color {
            configuration = configuration.applying(.init(paletteColors: [color]))
        }
        let symbol = symbols.lazy
            .compactMap { NSImage(systemSymbolName: $0, accessibilityDescription: description) }
            .first
        let image = symbol?.withSymbolConfiguration(configuration) ?? symbol ?? NSImage()
        image.accessibilityDescription = description
        // The menu bar draws a template image in its own color, so only an image that is not a template stays red.
        image.isTemplate = color == nil
        return image
    }
}
