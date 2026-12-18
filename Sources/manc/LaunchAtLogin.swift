import Foundation
import Observation
import ServiceManagement

@MainActor
protocol LoginItemService {
    var isEnabled: Bool { get }
    var needsApproval: Bool { get }
    func setRegistered(_ on: Bool) throws
}

struct SMAppLoginItemService: LoginItemService {
    var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    var needsApproval: Bool { SMAppService.mainApp.status == .requiresApproval }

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
    private(set) var needsApproval = false
    @ObservationIgnored private let service: any LoginItemService

    init(service: some LoginItemService = SMAppLoginItemService()) {
        self.service = service
        self.isEnabled = service.isEnabled
        self.needsApproval = service.needsApproval
    }

    func refresh() {
        isEnabled = service.isEnabled
        needsApproval = service.needsApproval
    }

    func setEnabled(_ on: Bool) {
        do {
            try service.setRegistered(on)
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
        refresh()
    }
}
