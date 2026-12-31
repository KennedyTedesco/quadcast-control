import Foundation
import Observation
import os
import ServiceManagement

@MainActor
protocol LoginItemService {
    var status: SMAppService.Status { get }

    func register() throws
    func unregister() throws
    func openSystemSettings()
}

struct MainAppLoginItemService: LoginItemService {
    var status: SMAppService.Status { SMAppService.mainApp.status }

    func register() throws { try SMAppService.mainApp.register() }
    func unregister() throws { try SMAppService.mainApp.unregister() }
    func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}

@MainActor
@Observable
package final class LoginItem {
    static let didRegisterKey = "didRegisterLoginItem"
    private static let logger = Logger(subsystem: "QuadCastControl", category: "LoginItem")

    package private(set) var status: SMAppService.Status

    @ObservationIgnored private let service: any LoginItemService
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let isRunningFromAppBundle: Bool

    package convenience init() {
        self.init(service: MainAppLoginItemService())
    }

    init(
        service: any LoginItemService,
        defaults: UserDefaults = .standard,
        isRunningFromAppBundle: Bool = Bundle.main.bundleURL.pathExtension == "app"
    ) {
        self.service = service
        self.defaults = defaults
        self.isRunningFromAppBundle = isRunningFromAppBundle
        status = service.status
    }

    /// Registers once, so a later choice in System Settings stays in effect.
    package func registerOnFirstLaunch() {
        guard isRunningFromAppBundle, !defaults.bool(forKey: Self.didRegisterKey) else { return }
        setEnabled(true)
    }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
        } catch {
            Self.logger.error("Login item change failed: \(error, privacy: .public)")
        }
        refresh()
        if status == .enabled || status == .requiresApproval {
            defaults.set(true, forKey: Self.didRegisterKey)
        }
    }

    package func refresh() {
        status = service.status
    }

    func openSystemSettings() {
        service.openSystemSettings()
    }
}

extension LoginItem {
    /// A login item that does not touch the system.
    package static func preview(status: SMAppService.Status = .enabled) -> LoginItem {
        LoginItem(service: InertLoginItemService(status: status), isRunningFromAppBundle: false)
    }
}

private struct InertLoginItemService: LoginItemService {
    let status: SMAppService.Status

    func register() {}
    func unregister() {}
    func openSystemSettings() {}
}
