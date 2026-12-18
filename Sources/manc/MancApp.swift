import AppKit
import mancCore

@main
enum MancApp {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let monitor = CPUMonitor()
        monitor.start()
        let controller = StatusMenuController(monitor: monitor, login: LaunchAtLogin())
        // NSStatusItem and NSMenu do not retain the controller, so keep it alive while the app runs.
        withExtendedLifetime(controller) { app.run() }
    }
}
