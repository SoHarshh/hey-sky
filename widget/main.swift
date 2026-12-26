import AppKit
import ServiceManagement

signal(SIGPIPE, SIG_IGN) // If Codex ends early, writing to it fails instead of ending the widget.

if CommandLine.arguments.contains("--forget") { // Used when removing Sky.
    try? SMAppService.mainApp.unregister()
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = WidgetController()
    app.delegate = delegate
    app.setActivationPolicy(.accessory) // No Dock icon or menu bar.
    withExtendedLifetime(delegate) { app.run() }
}
