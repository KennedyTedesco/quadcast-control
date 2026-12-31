import AppKit
@testable import QuadCastKit
import Testing

@MainActor
@Suite struct MenuBarIconTests {
    @Test(arguments: [
        (.disconnected, true, "QuadCast 2: Not connected"),
        (.connected(muted: nil), true, "QuadCast 2: Muting"),
        (.connected(muted: true), true, "QuadCast 2: Muted"),
        (.connected(muted: false), false, "QuadCast 2: Live"),
    ] as [(Microphone.State, Bool, String)])
    func describesEachState(state: Microphone.State, isTemplate: Bool, description: String) {
        let image = MenuBarIcon.makeImage(for: state)
        #expect(image.isTemplate == isTemplate)
        #expect(image.size.width > 0 && image.size.height > 0)
        #expect(image.accessibilityDescription == description)
    }
}
