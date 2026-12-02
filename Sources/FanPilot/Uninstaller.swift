import AppKit

/// Gives the fan back to macOS, removes the helper and settings, and moves the app to the Trash.
@MainActor
enum Uninstaller {
    static func run(monitor: Monitor) {
        let alert = NSAlert()
        alert.messageText = "Uninstall FanPilot?"
        alert.informativeText = "The fan goes back to macOS control. FanPilot, its background helper and its settings will be removed."
        alert.addButton(withTitle: "Uninstall")
        alert.addButton(withTitle: "Cancel")
        alert.buttons.first?.hasDestructiveAction = true
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        monitor.shutdown()
        monitor.helper.disable()
        if let id = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: id)
        }
        NSWorkspace.shared.recycle([Bundle.main.bundleURL]) { _, _ in
            Task { @MainActor in NSApp.terminate(nil) }
        }
    }
}
