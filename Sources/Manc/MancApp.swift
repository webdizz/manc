import SwiftUI
import MancCore

@main
struct MancApp: App {
    @State private var monitor: CPUMonitor
    @State private var login: LaunchAtLogin

    init() {
        let m = CPUMonitor()
        _monitor = State(initialValue: m)
        m.start()
        _login = State(initialValue: LaunchAtLogin())
    }

    var body: some Scene {
        MenuBarExtra {
            MenuContent(monitor: monitor, login: login)
        } label: {
            Image(nsImage: MatrixRenderer.image(loads: monitor.loads))
        }
        .menuBarExtraStyle(.menu)
    }
}
