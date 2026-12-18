import AppKit
import MancCore
import SwiftUI

struct MenuContent: View {
    let monitor: CPUMonitor
    let login: LaunchAtLogin

    var body: some View {
        Text("CPU: \(Int((monitor.total * 100).rounded()))%")
            .onAppear { login.refresh() }
        Toggle(
            "Launch at Login",
            isOn: Binding(get: { login.isEnabled }, set: { login.setEnabled($0) })
        )
        if let error = login.lastError {
            Text("Login item: \(error)")
        }
        if login.needsApproval {
            Text("Approve in System Settings")
        }
        Divider()
        Button("About manc") {
            if let url = URL(string: "https://github.com/webdizz/manc") {
                NSWorkspace.shared.open(url)
            }
        }
        Divider()
        Button("Quit Manc") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
