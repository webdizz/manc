import AppKit
import mancCore
import Observation

/// Owns the menu bar item and its native menu.
///
/// Uses `NSMenu` directly because SwiftUI's `MenuBarExtra` menu drew the
/// selection highlight offset from the hovered item.
@MainActor
final class StatusMenuController: NSObject, NSMenuDelegate {
    private let monitor: CPUMonitor
    private let login: LaunchAtLogin
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    private let cpuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Launch at Login", action: nil, keyEquivalent: "")
    private let errorItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let approvalItem = NSMenuItem(title: "Approve in System Settings", action: nil, keyEquivalent: "")

    init(monitor: CPUMonitor, login: LaunchAtLogin) {
        self.monitor = monitor
        self.login = login
        super.init()

        loginItem.action = #selector(toggleLogin)
        loginItem.target = self
        let aboutItem = NSMenuItem(title: Self.aboutTitle, action: #selector(openAbout), keyEquivalent: "")
        aboutItem.target = self
        let quitItem = NSMenuItem(title: "Quit manc", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let menu = NSMenu()
        menu.delegate = self
        for item in [cpuItem, loginItem, errorItem, approvalItem, .separator(), aboutItem, .separator(), quitItem] {
            menu.addItem(item)
        }
        statusItem.menu = menu

        refreshLoginItems()
        observeLoad()
    }

    /// "About manc 0.1.0" when running from the app bundle, "About manc" otherwise.
    private static var aboutTitle: String {
        let key = "CFBundleShortVersionString"
        guard let version = Bundle.main.object(forInfoDictionaryKey: key) as? String else {
            return "About manc"
        }
        return "About manc \(version)"
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        login.refresh()
        refreshLoginItems()
    }

    /// Redraws the icon and CPU line now, and again after each change of the loads.
    private func observeLoad() {
        withObservationTracking {
            statusItem.button?.image = MatrixRenderer.image(loads: monitor.loads)
            cpuItem.title = "CPU: \(Int((monitor.total * 100).rounded()))%"
        } onChange: { [weak self] in
            // Called before the new value is stored, so read it on the next main actor turn.
            Task { @MainActor in self?.observeLoad() }
        }
    }

    private func refreshLoginItems() {
        loginItem.state = login.isEnabled ? .on : .off
        errorItem.title = login.lastError.map { "Login item: \($0)" } ?? ""
        errorItem.isHidden = login.lastError == nil
        approvalItem.isHidden = !login.needsApproval
    }

    @objc private func toggleLogin() {
        login.setEnabled(!login.isEnabled)
        refreshLoginItems()
    }

    @objc private func openAbout() {
        if let url = URL(string: "https://github.com/webdizz/manc") {
            NSWorkspace.shared.open(url)
        }
    }
}
