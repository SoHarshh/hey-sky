// A pretend Skydive for the tests. No Dock icon, sound, microphone or network,
// and a window only when it pretends to pause, which says that it is a test. It has a Session menu with Start Voice or Stop Voice, reads
// options.txt and writes events.log beside itself, and quits after 90 seconds
// ("life=200": after 200).
//
//   voice=on       pretend voice starts by itself, as Skydive's does
//   voice=after9   it starts by itself 9 seconds after opening. Until then the
//                  menu has no voice item, as the real Skydive's hasn't while it starts
//   offer          with voice=after9: Start Voice is on offer meanwhile all the same
//   voice=toggle9  Start Voice is on offer, and 9 seconds after opening voice is
//                  switched: on if it was off, and off if a press had turned it on
//   press=stops    a press leaves voice off, as one landing on Stop Voice would
//   quit=refuse    declines to quit          quit=slow   quits after 3 seconds
//   quit=second    declines the first request only
//   quit=in16      quits 16 seconds after the first request, however often it is asked
//   quit=voiceoff  asked to quit, it turns its voice off and stays open, as Skydive has
//   pause=49       a second after opening, voice stops and a window asks whether
//                  to continue with 49% left, as Skydive does. It asks every time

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
        let session = NSMenu(title: "Session")
        session.autoenablesItems = false
        if let late = options.firstMatch(of: #/voice=after(\d+)/#).flatMap({ Double($0.1) }) {
            if options.contains("offer") { session.addItem(voice) }
            DispatchQueue.main.asyncAfter(deadline: .now() + late) {
                self.voice.title = "Stop Voice"
                if self.voice.menu == nil { session.addItem(self.voice) }
                self.log("voice came on")
            }
        } else {
            session.addItem(voice)
        }
        if let late = options.firstMatch(of: #/voice=toggle(\d+)/#).flatMap({ Double($0.1) }) {
            DispatchQueue.main.asyncAfter(deadline: .now() + late) {
                let wasOff = self.voice.title == "Start Voice"
                self.voice.title = wasOff ? "Stop Voice" : "Start Voice"
                self.log(wasOff ? "voice came on" : "voice went off")
            }
        }
        let main = NSMenu()
        for menu in [NSMenu(title: "Quiet"), session] {
            let holder = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
            holder.submenu = menu
            main.addItem(holder)
        }
        NSApp.mainMenu = main
        log("launched")
        if let left = options.firstMatch(of: #/pause=(\d+)/#)?.1 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.pause("Paused · \(left)% of weekly limit left") }
        }
        let life = options.firstMatch(of: #/life=(\d+)/#).flatMap { Double($0.1) } ?? 90
        DispatchQueue.main.asyncAfter(deadline: .now() + life) { exit(0) }
    }

    @objc func pressed() {
        voice.title = voice.title == "Start Voice" && !options.contains("press=stops") ? "Stop Voice" : "Start Voice"
        log("press")
    }

    func pause(_ text: String) {
        voice.title = "Start Voice"
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 470, height: 40),
                            styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
        let button = NSButton(title: "Continue", target: self, action: #selector(goOn))
        // It shows on the real screen, so it says that it is a test. Sky looks for
        // the text that begins with "Paused", as Skydive's does.
        panel.contentView = NSStackView(views: [NSTextField(labelWithString: "Test, not Skydive:"),
                                                NSTextField(labelWithString: text), button])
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
