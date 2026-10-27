import Foundation
import Observation
import ServiceManagement

@MainActor
@Observable
final class LoginItem {
    private static let didRegisterKey = "didRegisterLoginItem"

    private(set) var status = SMAppService.mainApp.status

    /// Registers once, so a later choice in System Settings stays in effect.
    func registerOnFirstLaunch() {
        guard !UserDefaults.standard.bool(forKey: Self.didRegisterKey) else { return }
        UserDefaults.standard.set(true, forKey: Self.didRegisterKey)
        setEnabled(true)
    }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Login item change failed: \(error)")
        }
        refresh()
    }

    func refresh() {
        status = SMAppService.mainApp.status
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
