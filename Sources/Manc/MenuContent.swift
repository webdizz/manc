import AppKit
import MancCore
import SwiftUI

struct MenuContent: View {
    let monitor: CPUMonitor
    let login: LaunchAtLogin

    var body: some View {
        Text("CPU: \(Int((monitor.total * 100).rounded()))%")
        Toggle(
            "Launch at Login",
            isOn: Binding(get: { login.isEnabled }, set: { login.setEnabled($0) })
        )
        if let error = login.lastError {
            Text("Login item: \(error)")
        }
        Divider()
        Button("Quit Manc") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
