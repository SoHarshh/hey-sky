// A pretend Skydive for the tests. No Dock icon, sound, microphone or network,
// and a window only when it pretends to pause. It has a Session menu with Start Voice or Stop Voice, reads
// options.txt and writes events.log beside itself, and quits after 90 seconds
// ("life=200": after 200).
//
//   voice=on       pretend voice starts by itself, as Skydive's does
//   voice=after9   it starts by itself 9 seconds after opening, as a slow connection would
//   quit=refuse    declines to quit          quit=slow   quits after 3 seconds
//   quit=second    declines the first request only
//   quit=in16      quits 16 seconds after the first request, however often it is asked
//   quit=voiceoff  asked to quit, it turns its voice off and stays open, as Skydive has
//   stop=6         6 seconds after opening, voice stops by itself
//   pause=49       a second after opening, voice stops and a window asks whether
//                  to continue with 49% left, as Skydive does. It asks every time
//   pausein=6      the pause comes 6 seconds after opening instead

import AppKit

final class QuietApp: NSObject, NSApplicationDelegate {
    let folder = Bundle.main.bundleURL.deletingLastPathComponent()
    var options = ""
    var requests = 0
    var window: NSPanel?
    let voice = NSMenuItem(title: "Start Voice", action: #selector(pressed), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        options = (try? String(contentsOf: folder.appendingPathComponent("options.txt"), encoding: .utf8)) ?? ""
        voice.target = self
        if options.contains("voice=on") { voice.title = "Stop Voice" }
        if let late = options.firstMatch(of: #/voice=after(\d+)/#).flatMap({ Double($0.1) }) {
            DispatchQueue.main.asyncAfter(deadline: .now() + late) { self.voice.title = "Stop Voice"; self.log("voice came on") }
        }
        let session = NSMenu(title: "Session")
        session.autoenablesItems = false
        session.addItem(voice)
        let main = NSMenu()
        for menu in [NSMenu(title: "Quiet"), session] {
            let holder = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
            holder.submenu = menu
            main.addItem(holder)
        }
        NSApp.mainMenu = main
        log("launched")
        if let left = options.firstMatch(of: #/pause=(\d+)/#)?.1 {
            let wait = options.firstMatch(of: #/pausein=(\d+)/#).flatMap { Double($0.1) } ?? 1
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) { self.pause("Paused · \(left)% of weekly limit left") }
        }
        if let after = options.firstMatch(of: #/stop=(\d+)/#).flatMap({ Double($0.1) }) {
            DispatchQueue.main.asyncAfter(deadline: .now() + after) { self.voice.title = "Start Voice"; self.log("voice stopped") }
        }
        let life = options.firstMatch(of: #/life=(\d+)/#).flatMap { Double($0.1) } ?? 90
        DispatchQueue.main.asyncAfter(deadline: .now() + life) { exit(0) }
    }

    @objc func pressed() {
        voice.title = voice.title == "Start Voice" ? "Stop Voice" : "Start Voice"
        log("press")
    }

    func pause(_ text: String) {
        voice.title = "Start Voice"
        log("paused")
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 320, height: 40),
                            styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
        let button = NSButton(title: "Continue", target: self, action: #selector(goOn))
        panel.contentView = NSStackView(views: [NSTextField(labelWithString: text), button])
        panel.hidesOnDeactivate = false
        panel.orderFrontRegardless()
        window = panel
    }

    @objc func goOn() {
        log("continue")
        window?.close()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.voice.title = "Stop Voice" }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        requests += 1
        log("asked to quit")
        if options.contains("quit=refuse") { return .terminateCancel }
        if options.contains("quit=voiceoff") { voice.title = "Start Voice"; return .terminateCancel }
        if options.contains("quit=second") && requests == 1 { return .terminateCancel }
        if let late = options.firstMatch(of: #/quit=in(\d+)/#).flatMap({ Double($0.1) }) {
            if requests == 1 { DispatchQueue.main.asyncAfter(deadline: .now() + late) { self.log("quit"); exit(0) } }
            return .terminateCancel
        }
        if options.contains("quit=slow") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.log("quit"); exit(0) }
            return .terminateCancel
        }
        log("quit")
        return .terminateNow
    }

    func log(_ event: String) {
        let file = folder.appendingPathComponent("events.log")
        if !FileManager.default.fileExists(atPath: file.path) { try? Data().write(to: file) }
        guard let handle = try? FileHandle(forWritingTo: file) else { return }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data((event + "\n").utf8))
        try? handle.close()
    }
}

let app = NSApplication.shared
let delegate = QuietApp()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
