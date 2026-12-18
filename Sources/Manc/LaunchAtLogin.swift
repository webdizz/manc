import Foundation
import Observation
import ServiceManagement

@MainActor
protocol LoginItemService {
    var isEnabled: Bool { get }
    func setRegistered(_ on: Bool) throws
}

struct SMAppLoginItemService: LoginItemService {
    var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    func setRegistered(_ on: Bool) throws {
        if on {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}

@MainActor
@Observable
final class LaunchAtLogin {
    private(set) var isEnabled: Bool
    private(set) var lastError: String?
    @ObservationIgnored private let service: any LoginItemService

    init(service: some LoginItemService = SMAppLoginItemService()) {
        self.service = service
        self.isEnabled = service.isEnabled
    }

    func setEnabled(_ on: Bool) {
        do {
            try service.setRegistered(on)
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
        isEnabled = service.isEnabled
    }
}
