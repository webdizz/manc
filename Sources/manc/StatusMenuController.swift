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
    private let statusItem: NSStatusItem
    private var detector = LoadChangeDetector()
    private var gate = SamplingGate()
    private var interval = UpdateInterval.stored()
    private let intervalItem = NSMenuItem(title: "Update Interval", action: nil, keyEquivalent: "")
    private nonisolated(unsafe) var workspaceTokens: [any NSObjectProtocol] = []

    private let cpuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Launch at Login", action: nil, keyEquivalent: "")
    private let errorItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let approvalItem = NSMenuItem(title: "Approve in System Settings", action: nil, keyEquivalent: "")

    init(monitor: CPUMonitor, login: LaunchAtLogin) {
        self.monitor = monitor
        self.login = login
        statusItem = NSStatusBar.system.statusItem(
            withLength: LoadChangeDetector.statusItemWidth(coreCount: monitor.loads.count))
        super.init()

        loginItem.action = #selector(toggleLogin)
        loginItem.target = self
        let aboutItem = NSMenuItem(title: Self.aboutTitle, action: #selector(openAbout), keyEquivalent: "")
        aboutItem.target = self
        let quitItem = NSMenuItem(title: "Quit manc", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let intervalMenu = NSMenu()
        for choice in UpdateInterval.allCases {
            let item = NSMenuItem(title: choice.title, action: #selector(selectInterval(_:)), keyEquivalent: "")
            item.target = self
            item.tag = choice.rawValue
            item.state = choice == interval ? .on : .off
            intervalMenu.addItem(item)
        }
        intervalItem.submenu = intervalMenu

        let menu = NSMenu()
        menu.delegate = self
        for item in [cpuItem, intervalItem, loginItem, errorItem, approvalItem, .separator(), aboutItem, .separator(), quitItem] {
            menu.addItem(item)
        }
        statusItem.menu = menu

        refreshLoginItems()
        observeLoad()
        observeWorkspace()
        monitor.start(interval: interval.duration)
    }

    deinit {
        for token in workspaceTokens {
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }
    }

    /// Pauses sampling while screens sleep or the session is inactive.
    private func observeWorkspace() {
        let center = NSWorkspace.shared.notificationCenter
        let events: [(Notification.Name, SamplingGate.Event)] = [
            (NSWorkspace.screensDidSleepNotification, .screensDidSleep),
            (NSWorkspace.screensDidWakeNotification, .screensDidWake),
            (NSWorkspace.sessionDidResignActiveNotification, .sessionDidResign),
            (NSWorkspace.sessionDidBecomeActiveNotification, .sessionDidBecomeActive),
        ]
        for (name, event) in events {
            let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.gate.handle(event) else { return }
                    switch self.gate.action {
                    case .resume:
                        // Refresh immediately so the icon is not stale for a full interval after wake.
                        self.monitor.sample()
                        self.monitor.start(interval: self.interval.duration)
                    case .pause:
                        self.monitor.stop()
                    }
                }
            }
            workspaceTokens.append(token)
        }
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
            let loads = monitor.loads
            let total = monitor.total
            let change = detector.evaluate(loads: loads, total: total)
            if change.iconChanged { statusItem.button?.image = MatrixRenderer.image(loads: loads) }
            if change.percentChanged { cpuItem.title = "CPU: \(Int((total * 100).rounded()))%" }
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

    @objc private func selectInterval(_ sender: NSMenuItem) {
        guard let choice = UpdateInterval(rawValue: sender.tag), choice != interval else { return }
        interval = choice
        choice.store()
        for item in intervalItem.submenu?.items ?? [] { item.state = item.tag == choice.rawValue ? .on : .off }
        // While paused (screen asleep) the gate resumes with the new interval later.
        guard gate.action == .resume else { return }
        monitor.stop()
        monitor.start(interval: choice.duration)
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
