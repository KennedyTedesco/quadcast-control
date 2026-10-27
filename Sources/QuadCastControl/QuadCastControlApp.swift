import SwiftUI

@main
struct QuadCastControlApp: App {
    @State private var microphone = Microphone()
    @State private var loginItem = LoginItem()

    var body: some Scene {
        MenuBarExtra {
            MicPanel(microphone: microphone, loginItem: loginItem)
                .onAppear { loginItem.refresh() }
        } label: {
            MenuBarIcon(state: microphone.state)
                .task { loginItem.registerOnFirstLaunch() }
        }
        .menuBarExtraStyle(.window)
    }
}
