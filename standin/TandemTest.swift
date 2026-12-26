// Tandem Test: a pretend app for testing the Hey Sky candidate scripts.
// STATUS: source for review. Never built, never run.
//
// It has a Session menu with Start Voice and Stop Voice, and a small window
// saying whether its pretend voice is on. There is no real voice: it uses no
// microphone, sound or network, and never looks at other apps.
//
// It reads options.txt and writes events.log, both in the folder that holds
// the app. It saves nothing else, and quits by itself after three minutes.

import AppKit

final class TandemTest: NSObject, NSApplicationDelegate {
    private let folder = Bundle.main.bundleURL.deletingLastPathComponent()
    private var options: [String: String] = [:]
    private var voice = false
    private var window: NSPanel?
    private let label = NSTextField(labelWithString: "")
    private let voiceItem = NSMenuItem()

    func applicationDidFinishLaunching(_ notification: Notification) {
        options = readOptions()
        voice = options["voice"] == "on"
        log("launched")

        NSApp.mainMenu = NSMenu()
        addMenu(named: "Tandem Test", items: [
            NSMenuItem(title: "Quit Tandem Test", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        ])
        showWindow()

        perform(#selector(addSessionMenu), with: nil, afterDelay: seconds("menuDelay"))
        perform(#selector(expire), with: nil, afterDelay: 180)
    }

    // MARK: Options, one "name=value" per line
    //
    //   voice=on         pretend voice is already on at launch
    //   menuDelay=5      the Session menu appears after 5 seconds
    //   menu=stale       the menu says Start Voice although voice is on
    //   menu=both        the menu offers both names at once
    //   menu=neither     the menu offers neither
    //   press=nothing    a press has no effect
    //   press=race       voice changes just before the press takes effect
    //   quit=refuse      the app declines to quit

    private func readOptions() -> [String: String] {
        let text = (try? String(contentsOf: folder.appendingPathComponent("options.txt"), encoding: .utf8)) ?? ""
        var found: [String: String] = [:]
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
            if parts.count == 2 { found[parts[0]] = parts[1] }
        }
        return found
    }

    private func seconds(_ name: String) -> TimeInterval {
        TimeInterval(options[name] ?? "") ?? 0
    }

    // MARK: Menus

    private func addMenu(named name: String, items: [NSMenuItem]) {
        let menu = NSMenu(title: name)
        menu.autoenablesItems = false
        for item in items { menu.addItem(item) }
        let holder = NSMenuItem(title: name, action: nil, keyEquivalent: "")
        holder.submenu = menu
        NSApp.mainMenu?.addItem(holder)
    }

    private func item(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(pressed), keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func addSessionMenu() {
        switch options["menu"] {
        case "both":
            addMenu(named: "Session", items: [item("Start Voice"), item("Stop Voice")])
        case "neither":
            addMenu(named: "Session", items: [item("Something Else")])
        default:
            // One item that changes its name, the riskier of the two designs.
            voiceItem.action = #selector(pressed)
            voiceItem.target = self
            voiceItem.title = voice && options["menu"] != "stale" ? "Stop Voice" : "Start Voice"
            addMenu(named: "Session", items: [voiceItem])
        }
        log("ready")
    }

    @objc private func pressed() {
        log("press")
        if options["press"] == "nothing" { return }
        if options["press"] == "race" { setVoice(true) }
        // Switches voice either way, whatever name the script read.
        setVoice(!voice)
    }

    private func setVoice(_ on: Bool) {
        voice = on
        voiceItem.title = on ? "Stop Voice" : "Start Voice"
        log(on ? "voice on" : "voice off")
        updateLabel()
    }

    // MARK: Window

    private func showWindow() {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 260, height: 70),
            styleMask: [.titled, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "Tandem Test"
        panel.isRestorable = false
        panel.hidesOnDeactivate = false
        label.alignment = .center
        label.frame = NSRect(x: 10, y: 20, width: 240, height: 30)
        panel.contentView?.addSubview(label)
        panel.center()
        panel.orderFrontRegardless()
        window = panel
        updateLabel()
    }

    private func updateLabel() {
        label.stringValue = voice ? "Pretend voice: ON" : "Pretend voice: off"
    }

    // MARK: Opening again, quitting

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        log("reopened")
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if options["quit"] == "refuse" {
            log("quit refused")
            return .terminateCancel
        }
        log("quit")
        return .terminateNow
    }

    @objc private func expire() {
        log("expired")
        exit(0)
    }

    // MARK: Log

    private func log(_ event: String) {
        let file = folder.appendingPathComponent("events.log")
        let line = Data((event + "\n").utf8)
        guard let handle = try? FileHandle(forWritingTo: file) else {
            try? line.write(to: file)
            return
        }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: line)
        try? handle.close()
    }
}

let app = NSApplication.shared
let delegate = TandemTest()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
