// Sky only: opens Skydive with voice on, and quits it.
//
// Both look before they act, and neither is a switch, so asking twice is
// harmless. The newest request wins. Nothing here ever forces Skydive to quit.
//
// Opening and quitting need no permission, and Skydive starts voice by itself.
// If voice stays off, turning it on means pressing Start Voice or Continue in
// Skydive, and only then does Sky ask for Accessibility.
//
// Continue: once half the 5-hour or weekly allowance is used, Skydive pauses and
// asks whether to go on. OpenAI's help page says it asks once per allowance, but
// it asked every time it was opened in our tests. Sky passes the question on each
// time, because the percentage Skydive shows can't tell Sky whether the allowance
// has reset since the last answer. Sky never answers it from something it heard:
// a misheard phrase must not be able to spend someone's allowance. The person
// presses Continue in Skydive, or says once, in the square's menu, that Sky should
// always go on. With nothing left, going on could spend credits, so that is
// always left to the person.

import AppKit
import CoreAudio

/// Whether an app is running. For a moment after any app opens or quits, macOS's
/// list can leave out one that is running. So an app seen once counts as running
/// until that same process has ended.
@MainActor
final class WatchedApp {
    let id: String
    private var seen: NSRunningApplication?

    init(id: String) { self.id = id }

    var running: NSRunningApplication? {
        if let seen, !seen.isTerminated, kill(seen.processIdentifier, 0) == 0 || errno != ESRCH { return seen }
        seen = NSRunningApplication.runningApplications(withBundleIdentifier: id).first { !$0.isTerminated }
        return seen
    }
}

@MainActor
final class Launcher {
    private let skydive: WatchedApp, chat: WatchedApp
    private var work: Task<Void, Never>?
    /// Counts requests. `opening` is the number of an open that is still under way.
    private var requests = 0
    private var opening: Int?
    /// The Skydive that Sky last asked to quit, and when.
    private var quitAsked: (at: Date, process: pid_t)?
    /// Launches of Skydive that Sky asked for and macOS hasn't answered yet.
    private var launching = 0
    /// True while the latest request is to close, and after it has finished.
    private var wantsClosed = false
    /// For something that happens when no request is under way.
    var tell: (String) -> Void = { _ in }
    private static let openedAfter = "Skydive opened after “Close Sky”. Say it again to quit it."
    private static let mayStillClose = "Skydive was asked to quit and may still close. If it does, say “Open Sky” again."
    /// How long a Skydive that was asked to quit is given to go.
    private static let quitTime = 25.0

    /// How a request went: a message if something needs attention.
    struct Result { let problem: String? }
    private struct Problem: Error { let message: String }

    /// Nil in the plain usage widget, which can't start or stop anything.
    init?(skydive: WatchedApp?) {
        guard let skydive,
              let chatID = Bundle.main.object(forInfoDictionaryKey: "HeySkyChatApp") as? String else { return nil }
        self.skydive = skydive
        chat = WatchedApp(id: chatID)
    }

    /// Both take effect the moment they are called, in the order they are called,
    /// and the newest request wins. `done` is told how it went, unless a newer
    /// request took over. While the latest request is an open that is still under
    /// way, opening starts nothing new, so asking again never answers Skydive's
    /// pause. It shows again what that open last said: it may be waiting for the
    /// person, who may have closed the square or not seen it.
    func open(note: @escaping (String) -> Void, done: @escaping (Result) -> Void) {
        if opening == requests { return sayAgain("open") }
        let note = keeping(note)
        begin("open", opens: true, done) { try await self.openSkydive(note) }
    }

    /// What the latest request last said, and how to show it.
    private var said: (text: String, show: (String) -> Void)?
    /// True while an open waits for the person to allow Accessibility.
    private var waitsForAccess = false

    private func keeping(_ note: @escaping (String) -> Void) -> (String) -> Void {
        let mine = requests + 1
        return { text in // Nothing in it takes back what was said before.
            if self.requests == mine { self.said = text.isEmpty ? nil : (text, note) }
            if !text.isEmpty { Self.record("says: " + text) }
            note(text)
        }
    }

    /// One line in the record, if it is on (Listener.swift). How much of an
    /// allowance is left is nobody else's business, so figures are left out.
    private static func record(_ line: String) {
        Record.add("launcher: " + line.replacing(#/\d+%/#, with: "n%"))
    }

    private static func seconds(since began: ContinuousClock.Instant) -> String {
        let passed = (ContinuousClock.now - began).components
        return String(format: "%.1f s", Double(passed.seconds) + Double(passed.attoseconds) / 1e18)
    }

    /// For something that happens when no request is under way.
    private func say(_ text: String) {
        Self.record("says: " + text)
        tell(text)
    }

    /// If the person removed Sky from the Accessibility list meanwhile, asking
    /// macOS again puts it back there, switched off.
    private func sayAgain(_ name: String) {
        Self.record(name + " asked while an open is under way: nothing new started")
        guard let said else { return }
        if waitsForAccess { _ = mayPress(asking: true) }
        Self.record("says again: " + said.text)
        said.show(said.text)
    }

    func close(note: @escaping (String) -> Void, done: @escaping (Result) -> Void) {
        // Which Skydive "Close Sky" means is settled now, not once earlier work has stopped.
        let now = Date.now, first = skydive.running?.processIdentifier
        let note = keeping(note)
        begin("close", opens: false, done) { try await self.closeSkydive(asked: now, first: first, note) }
    }

    /// The action starts once the request before has stopped, so two never act on
    /// Skydive at the same time.
    private func begin(_ name: String, opens: Bool, _ done: @escaping (Result) -> Void, _ action: @escaping @MainActor () async throws -> Void) {
        let before = work
        before?.cancel()
        requests += 1
        said = nil
        let mine = requests, began = ContinuousClock.now
        Self.record(name + " asked" + (before == nil ? "" : ", in place of the request before"))
        opening = opens ? mine : nil
        wantsClosed = !opens
        work = Task { @MainActor in
            await before?.value
            #if TESTING // "unwind=3" in options.txt: the request before takes 3 more seconds to stop.
            if before != nil, let slow = testOption("unwind") { try? await Task.sleep(for: .seconds(slow)) }
            #endif
            var result: Result?
            do {
                try Task.checkCancellation()
                try await action()
                result = Result(problem: nil)
            } catch let problem as Problem { result = Result(problem: problem.message) } catch {}
            Self.record(name + (result == nil ? " gave way to a newer request" : result!.problem == nil ? " done" : " ended")
                + " after " + Self.seconds(since: began) + (result?.problem.map { ", saying: " + $0 } ?? ""))
            guard requests == mine else { return } // A newer request speaks for itself.
            opening = nil
            work = nil
            said = nil
            if let result { done(result) }
        }
    }

    #if TESTING
    /// A number from options.txt beside the app, such as "launch=5".
    private func testOption(_ name: String) -> Double? {
        let file = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("options.txt")
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        return text.split(separator: " ").first { $0.hasPrefix(name + "=") }.flatMap { Double($0.dropFirst(name.count + 1)) }
    }
    #endif

    // MARK: Opening

    /// The Skydive that is running may have been asked to quit, and still be on
    /// its way out: Skydive has taken 16 seconds over it. Opening waits for it
    /// to go, so that its late quit can't undo this request. If it is still here
    /// when its time is up, nobody can know whether it will go, or when: an app
    /// may act on a request to quit at any later time. So Sky turns its voice
    /// on and says that it may still close, for as long as that same Skydive runs.
    private func openSkydive(_ note: @escaping (String) -> Void) async throws {
        try checkMac()
        let quit = quitAsked.flatMap { skydive.running?.processIdentifier == $0.process ? $0 : nil }
        if let quit {
            let left = Self.quitTime - Date.now.timeIntervalSince(quit.at)
            if left > 0 {
                note("Waiting for Skydive to close…")
                _ = try await wait(left) { self.skydive.running == nil }
            }
        }
        try await bringUp(note)
        guard let quit else { return }
        if skydive.running == nil {
            try await bringUp(note) // It went meanwhile, so a new one is opened.
        } else if skydive.running?.processIdentifier == quit.process {
            throw Problem(message: Self.mayStillClose)
        }
    }

    /// Opens Skydive if it isn't running, and gets its voice on. It says something
    /// only when there is something to wait for or to do: the square is already
    /// showing, and Skydive opening is its own sign that Sky heard.
    private func bringUp(_ note: @escaping (String) -> Void) async throws {
        var opened = false
        if skydive.running == nil {
            var told = false
            if chat.running?.isFinishedLaunching != true {
                note("Opening Skydive…")
                told = true
                try launch(chat.id, "ChatGPT", inFront: false)
                guard try await wait(20, until: { self.chat.running?.isFinishedLaunching == true }) else {
                    throw Problem(message: "ChatGPT didn't open.")
                }
            }
            try checkMac()
            let asked = ContinuousClock.now
            if skydive.running == nil { try launch(skydive.id, "Skydive", inFront: true) } // ChatGPT may have opened it.
            if try await !wait(1, until: { self.skydive.running != nil }) {
                if !told { note("Opening Skydive…") }
                told = true
                guard try await wait(19, until: { self.skydive.running != nil }) else {
                    throw Problem(message: "Skydive didn't open.")
                }
            }
            Self.record("Skydive is running " + Self.seconds(since: asked) + " after it was asked for")
            if told { note("") }
            opened = true
        }

        let looked = ContinuousClock.now
        var state = try await settle(opened ? 12 : 1, pressesSoon: opened)
        Self.record("voice is \(state.name) " + Self.seconds(since: looked) + " after Sky began to look")
        if state == .off && !mayPress(asking: true) {
            // After an update macOS can show Sky as allowed while the permission
            // belongs to the copy before it. Then there is nothing to switch on.
            note("Skydive's voice is off or paused. Allow Sky under Accessibility to turn it on. If Sky is already on there, remove it (−) and ask again.")
            Self.record("Accessibility isn't allowed, so Sky can't press Start Voice")
            waitsForAccess = true
            defer { waitsForAccess = false }
            _ = try await wait(300, until: { self.mayPress() || self.voiceIsOn || self.skydive.running == nil })
            if skydive.running == nil { return } // Quit meanwhile. The next "Open Sky" starts afresh.
            guard mayPress() || voiceIsOn else { throw Problem(message: "Voice is off. Turn it on in Skydive.") }
            state = try await settle(1)
        }
        // Skydive may pause before voice comes on, or only once Start Voice is
        // pressed. Either way the pause is answered as below, and only once.
        var asked = false, pressed = false
        while state != .on {
            if case .paused(let pause) = state {
                guard !asked else { throw Problem(message: "Skydive is paused. Press Continue in Skydive.") }
                asked = true
                state = try await answer(pause, note)
                if skydive.running == nil { return }
                Self.record("voice is \(state.name) after the pause")
                continue
            }
            guard !pressed else { throw Problem(message: "Voice may not be on. Look at Skydive.") }
            try checkMac()
            // Found and pressed with nothing in between. Skydive can still change
            // the item in that instant: macOS has no way to press only if it still
            // says Start Voice. If the press then stops a voice that had just come
            // on, the look below finds it off, and Sky says so and presses no more.
            guard let start = menuItem("Start Voice") else {
                throw Problem(message: "Skydive's menu isn't clear. Look at Skydive.")
            }
            let done = AXUIElementPerformAction(start, kAXPressAction as CFString)
            Self.record("pressed Start Voice")
            guard done == .success else { throw Problem(message: "Voice may not be on. Look at Skydive.") }
            pressed = true
            if !opened { note("Turning voice on…") } // The only sign that Sky heard, with Skydive already open.
            let since = ContinuousClock.now
            state = try await settle(10)
            Self.record("voice is \(state.name) " + Self.seconds(since: since) + " after the press")
            // Sky pressed although this Skydive had only just opened, because Start
            // Voice was on offer. No start that was watched offered it, but if one
            // does and then brings voice on as a switch would, it turns off what
            // the press turned on. Sky presses once only. So it watches for the 12
            // seconds it would otherwise have waited, and says so if voice goes.
            let left = looked + .seconds(12) - ContinuousClock.now
            if opened, state == .on, left > .zero,
               try await wait(Double(left.components.seconds) + 1, until: {
                   !self.voiceIsOn || self.pause() != nil || self.skydive.running == nil
               }) {
                if skydive.running == nil { return }
                if let pause = pause() { state = .paused(pause); continue }
                Self.record("voice went off again " + Self.seconds(since: since) + " after the press")
                throw Problem(message: "Skydive's voice went off again. Say “Open Sky” once more.")
            }
        }
    }

    /// Skydive asks whether to go on. Sky presses Continue only for someone who
    /// chose that in the square's menu. Nothing it hears is an answer: a phrase
    /// can be misheard. Until then it waits for the person to press Continue,
    /// which brings voice on, or to make that choice. Returns how voice is then.
    private func answer(_ pause: Pause, _ note: (String) -> Void) async throws -> VoiceState {
        let leftToPerson = Problem(message: pause.limit.isEmpty
            ? "Skydive is asking something. Answer it in Skydive."
            : "Skydive is asking about your usage. Answer it in Skydive.")
        guard pause.left > 0 else { throw leftToPerson }
        let mayGoOn = { UserDefaults.standard.bool(forKey: Self.alwaysContinueKey) }
        if !mayGoOn() {
            note("\(pause.left)% of your \(pause.limit) limit is left. To keep going, press Continue in Skydive. To never be asked, right-click here.")
            guard try await wait(300, until: {
                mayGoOn() || self.skydive.running == nil || self.menuItem("Stop Voice") != nil
            }) else { throw Problem(message: "Skydive is paused. Press Continue in Skydive.") }
            if skydive.running == nil { return .off }
        }
        try checkMac()
        // Look again before pressing: minutes may have passed, and Skydive may be
        // asking something else by now. If it no longer asks, the person answered.
        if mayGoOn(), let now = self.pause() {
            guard now.limit == pause.limit, now.left > 0 else { throw leftToPerson }
            note("\(now.left)% of your \(now.limit) limit is left. Turning voice on…")
            if let button = pauseButton() {
                Self.record("pressing Continue")
                AXUIElementPerformAction(button, kAXPressAction as CFString)
            }
        }
        return try await settle(6)
    }

    // MARK: Skydive's pause

    /// Set from the square's menu: go on past Skydive's pause without being asked.
    static let alwaysContinueKey = "alwaysContinue"

    private struct Pause: Equatable {
        let limit: String, left: Int // "weekly", 49
    }
    private enum VoiceState: Equatable {
        case on, off, paused(Pause)
        var name: String { self == .on ? "on" : self == .off ? "off" : "paused" }
    }

    /// On only once voice has stayed on for 2.5 seconds: Skydive can show it as on
    /// for a moment before it pauses.
    ///
    /// A Skydive that has just opened usually brings voice on by itself within 6
    /// seconds, and sometimes doesn't at all. While it is starting, its menu has
    /// no voice item: in every start that was watched it went from no item to
    /// Stop Voice. So with `pressesSoon`, Start Voice on offer for a full second
    /// means that Skydive isn't going to, and this says off without waiting longer.
    private func settle(_ seconds: Double, pressesSoon: Bool = false) async throws -> VoiceState {
        let began = ContinuousClock.now, deadline = began + .seconds(seconds)
        var onSince: ContinuousClock.Instant?, startSince: ContinuousClock.Instant?, offered = ""
        while true {
            if let pause = pause() { return .paused(pause) }
            let now = ContinuousClock.now
            if offered != voiceOffer { // For the record: when Skydive's menu changes.
                offered = voiceOffer
                Self.record("Skydive's menu: " + offered + ", " + Self.seconds(since: began) + " in")
            }
            if voiceIsOn {
                onSince = onSince ?? now
                if now - onSince! >= .seconds(2.5) { return .on }
            } else {
                onSince = nil
                if now > deadline { return .off }
            }
            startSince = pressesSoon && offered == "Start Voice" ? startSince ?? now : nil
            if let startSince, now - startSince >= .seconds(1) { return .off }
            try await Task.sleep(for: .milliseconds(200))
        }
    }

    /// Asks macOS to open an app, and doesn't wait for it: a newer request must
    /// never be stuck behind a slow launch.
    private func launch(_ id: String, _ name: String, inFront: Bool) throws {
        var place = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
        #if TESTING // macOS doesn't look for apps in temporary folders.
        if id == skydive.id { place = (Bundle.main.object(forInfoDictionaryKey: "TestPlace") as? String).map { URL(fileURLWithPath: $0) } }
        #endif
        guard let place else {
            throw Problem(message: "\(name) isn't installed.")
        }
        let how = NSWorkspace.OpenConfiguration()
        how.activates = inFront
        #if TESTING // Tests never take the keyboard from whoever is using the Mac.
        how.activates = false
        #endif
        guard id == skydive.id else { return NSWorkspace.shared.openApplication(at: place, configuration: how, completionHandler: nil) }
        launching += 1
        Task { @MainActor in
            #if TESTING // "launch=5" in options.txt: the launch arrives 5 seconds late.
            if let late = testOption("launch") { try? await Task.sleep(for: .seconds(late)) }
            #endif
            let app = try? await NSWorkspace.shared.openApplication(at: place, configuration: how)
            launching -= 1
            // It arrived after the person asked to close, and after Sky stopped
            // watching for it. Sky can't know that it is the one it asked for.
            if app != nil, wantsClosed, opening == nil, work == nil { say(Self.openedAfter) }
        }
    }

    /// Refuses if the screen is asleep, or seems locked or in use by someone else.
    private func checkMac() throws {
        try Task.checkCancellation()
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        guard CGDisplayIsAsleep(CGMainDisplayID()) == 0, NSApp.isProtectedDataAvailable,
              session?[kCGSessionOnConsoleKey as String] as? Bool == true else {
            throw Problem(message: "The Mac may be locked, so Sky did nothing.")
        }
    }

    // MARK: Quitting

    /// Asks up to 3 times, 5 seconds apart, then watches for 3 more seconds, or
    /// for as long as a launch that Sky asked for earlier hasn't arrived.
    ///
    /// It quits only the Skydive that was running when the person asked. One that
    /// appears afterwards may be Sky's own earlier launch arriving late, or may
    /// have been opened by hand: macOS doesn't say who started an app, and hands a
    /// running one back to anyone who asks to open it. So Sky leaves it open and
    /// says so, and "Close Sky" said again quits it.
    private func closeSkydive(asked: Date, first: pid_t?, _ note: (String) -> Void) async throws {
        let clock = ContinuousClock(), began = clock.now
        var asks = 0, lastAsk = began, told = false, closedSince: ContinuousClock.Instant?
        while clock.now - began < .seconds(Self.quitTime) {
            if let running = skydive.running {
                closedSince = nil
                guard running.processIdentifier == first || running.launchDate.map({ $0 <= asked }) == true else {
                    throw Problem(message: Self.openedAfter)
                }
                // Skydive going is its own sign that Sky heard. Words are for a slow one.
                if asks > 0 && !told && clock.now - began >= .seconds(1) {
                    note("Closing Skydive…")
                    told = true
                }
                if asks < 3 && (asks == 0 || clock.now - lastAsk >= .seconds(5)) {
                    if asks == 0 { quitAsked = (.now, running.processIdentifier) }
                    running.terminate()
                    asks += 1
                    lastAsk = clock.now
                    Self.record("asked Skydive to quit, time \(asks)")
                }
            } else {
                if closedSince == nil {
                    if asks > 0 { Self.record("Skydive gone " + Self.seconds(since: began) + " after “Close Sky”") }
                    note("") // The square leaves with Skydive. Sky watches on for a late launch, in silence.
                }
                closedSince = closedSince ?? clock.now
                if launching == 0 && clock.now - closedSince! >= .seconds(3) { return }
            }
            try await Task.sleep(for: .milliseconds(200))
        }
        throw Problem(message: skydive.running == nil
            ? "Skydive may still open. If it does, say “Close Sky” again."
            : "Skydive may still be open. Quit it from the Dock.")
    }

    // MARK: Looking

    private func wait(_ seconds: Double, until done: () -> Bool) async throws -> Bool {
        let deadline = ContinuousClock.now + .seconds(seconds)
        while !done() {
            if ContinuousClock.now > deadline { return false }
            try await Task.sleep(for: .milliseconds(200))
        }
        return true
    }

    /// Whether macOS lets Sky read and press Skydive's menu, which is Accessibility.
    /// `asking` has macOS show its request if not.
    private func mayPress(asking: Bool = false) -> Bool {
        #if TESTING // "ax=0" in options.txt: as if it weren't allowed. macOS is never asked.
        if testOption("ax") == 0 { return false }
        #endif
        return asking ? AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) : AXIsProcessTrusted()
    }

    /// The menu if Sky may read it, or else whether Skydive is using a microphone.
    private var voiceIsOn: Bool {
        if mayPress() {
            if menuItem("Stop Voice") != nil { return true }
            if menuItem("Start Voice") != nil { return false }
        }
        return usesMicrophone
    }

    private func value(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
        var found: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, key as CFString, &found) == .success ? found : nil
    }

    private func children(_ element: AXUIElement) -> [AXUIElement] {
        value(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    /// Skydive, if it is running.
    private var skydiveElement: AXUIElement? {
        guard let process = skydive.running?.processIdentifier else { return nil }
        let element = AXUIElementCreateApplication(process)
        AXUIElementSetMessagingTimeout(element, 2)
        return element
    }

    /// What Skydive's Session menu offers for voice just now, in words for the record.
    private var voiceOffer: String {
        guard mayPress() else { return "not readable without Accessibility" }
        guard let bar = skydiveElement.flatMap({ value($0, kAXMenuBarAttribute) }) else { return "no menu bar yet" }
        let items = children(bar as! AXUIElement)
            .filter { value($0, kAXTitleAttribute) as? String == "Session" }
            .flatMap(children).flatMap(children)
        guard let item = items.first(where: { ["Start Voice", "Stop Voice"].contains(value($0, kAXTitleAttribute) as? String ?? "") }) else {
            return items.isEmpty ? "no Session menu yet" : "no voice item"
        }
        return (value(item, kAXTitleAttribute) as? String ?? "") + (value(item, kAXEnabledAttribute) as? Bool == true ? "" : ", greyed out")
    }

    /// The enabled item with exactly this name in Skydive's Session menu.
    private func menuItem(_ name: String) -> AXUIElement? {
        guard let bar = skydiveElement.flatMap({ value($0, kAXMenuBarAttribute) }) else { return nil }
        return children(bar as! AXUIElement)
            .filter { value($0, kAXTitleAttribute) as? String == "Session" }
            .flatMap(children).flatMap(children)
            .first { value($0, kAXTitleAttribute) as? String == name && value($0, kAXEnabledAttribute) as? Bool == true }
    }

    /// Looks in Skydive's windows for one short text. Nothing read there is kept.
    private func pause() -> Pause? {
        guard mayPress(), pauseButton() != nil else { return nil }
        for text in elements(kAXStaticTextRole).flatMap(names) where text.hasPrefix("Paused") {
            if let found = text.firstMatch(of: #/(\d+)% of (weekly|5-hour) limit left/#) {
                return Pause(limit: String(found.2), left: Int(found.1) ?? 0)
            }
            break
        }
        return Pause(limit: "", left: 0) // A Continue button with words we don't know: leave it to the person.
    }

    private func pauseButton() -> AXUIElement? {
        elements(kAXButtonRole).first { names(of: $0).contains("Continue") }
    }

    private func names(of element: AXUIElement) -> [String] {
        [kAXTitleAttribute, kAXValueAttribute, kAXDescriptionAttribute].compactMap { value(element, $0) as? String }
    }

    private func elements(_ role: String) -> [AXUIElement] {
        var level = skydiveElement.flatMap { value($0, kAXWindowsAttribute) as? [AXUIElement] } ?? [], found: [AXUIElement] = []
        for _ in 0..<12 where !level.isEmpty {
            found += level.filter { value($0, kAXRoleAttribute) as? String == role }
            level = level.flatMap(children)
        }
        return found
    }

    /// Apple's public list of programs that use sound. It needs no permission.
    /// When Skydive listens, macOS records for it, so the list names macOS's own
    /// recording service. Another app that records the screen with sound would too.
    private var usesMicrophone: Bool {
        guard skydive.running != nil else { return false }
        func address(_ key: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
            AudioObjectPropertyAddress(mSelector: key, mScope: kAudioObjectPropertyScopeGlobal,
                                       mElement: kAudioObjectPropertyElementMain)
        }
        let system = AudioObjectID(kAudioObjectSystemObject)
        var list = address(kAudioHardwarePropertyProcessObjectList), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &list, 0, nil, &size) == noErr else { return false }
        var programs = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &list, 0, nil, &size, &programs) == noErr else { return false }
        func isRecording(_ program: AudioObjectID) -> Bool {
            var place = address(kAudioProcessPropertyIsRunningInput), value: UInt32 = 0, size = UInt32(4)
            return AudioObjectGetPropertyData(program, &place, 0, nil, &size, &value) == noErr && value == 1
        }
        func name(_ program: AudioObjectID) -> String {
            var place = address(kAudioProcessPropertyBundleID), value: Unmanaged<CFString>?
            var size = UInt32(MemoryLayout<CFString?>.size)
            guard AudioObjectGetPropertyData(program, &place, 0, nil, &size, &value) == noErr else { return "" }
            return value?.takeRetainedValue() as String? ?? ""
        }
        #if TESTING // The pretend Skydive records nothing. The real one, if it is open, is not this test's.
        return programs.filter(isRecording).map(name).contains { $0.hasPrefix(skydive.id) }
        #else
        return programs.filter(isRecording).map(name).contains { $0.hasPrefix(skydive.id) || $0 == "com.apple.replayd" }
        #endif
    }
}
