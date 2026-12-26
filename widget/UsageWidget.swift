// Hey Sky usage widget: the panel
//
// A small square that floats above other windows. It comes in at a top corner
// when Skydive opens. Drag it anywhere. Point at it for minimize and close, or
// right-click it for every command.
//
// Closing only hides it, until Skydive next opens or you open the widget again.
// The figure is off until it is switched on from that right-click menu, which
// names the Codex program that would be run and who signed it. Only that
// program is run, and only while the square shows (Usage.swift).
// It learns from macOS's public list of running apps that Skydive is open. By
// itself, the widget uses no microphone, needs no permission, and can't start or
// stop Skydive.
//
// In the app named Sky it also listens for "Open Sky" and "Close Sky", all the
// time (Listener.swift), and does what they say (Launcher.swift).
//
// Keyboard and VoiceOver: open the app from Spotlight, which selects the widget
// and shows its controls. Then Command-W closes, Command-M minimizes, and
// Command-Left or Right moves it to a top corner. Clicking or dragging it, or
// opening it in the background, doesn't take the keyboard from another app.

import AppKit
import AVFoundation
import ServiceManagement
import SwiftUI

// MARK: - Words
//
// Every word about the figure is here, so that it says only what is known: this
// is the 7-day limit that the person's own Codex reports for their ChatGPT
// account. No text says how it relates to Skydive, because OpenAI doesn't say.

enum Words {
    static let title = "Codex 7-day limit"
    static let source = "The 7-day limit that your own Codex reports for your ChatGPT account."
    static let showItem = "Show Codex 7-day limit"
    static let noCodexItem = "No Codex found"
    static let checkingItem = "Checking Codex…"
    static let unverifiedItem = "This Codex isn't a signed, notarized program"
    /// The name on a Developer ID certificate usually ends with the Team ID already.
    static func signedByItem(_ identity: CodexIdentity) -> String {
        "Signed by " + (identity.signer.contains(identity.team) ? identity.signer : "\(identity.signer) (\(identity.team))")
    }
    static let keepGoingItem = "Keep going past Skydive’s pause"
}

extension UsageModel.Status {
    /// The small line under "Unavailable", saying why. Nil with a figure.
    var reason: String? {
        switch self {
        case .figure: nil
        case .noCodex: "No Codex found"
        case .unverified, .failed(.swapped): "Codex isn't verified"
        case .off: "Right-click to turn on"
        case .changed: "Codex changed"
        case .reading: "Reading…"
        case .stale: "No recent reading"
        case .failed(.wontStart): "Codex won't start"
        case .failed(.signedOut): "Codex isn't signed in"
        case .failed(.refused): "Codex gave an error"
        case .failed(.noFigure): "No 7-day figure"
        case .failed(.tooSlow): "Codex didn't answer"
        }
    }

    /// When the pointer rests on the square: what the figure is, and what would fix it.
    var help: String {
        let fix: String? = switch self {
        case .figure: nil
        case .noCodex:
            "No Codex command was found on this Mac. Once Codex is installed, right-click and choose \(Words.showItem)."
        case .unverified:
            "The Codex found here isn't a program signed with an Apple Developer ID and notarized by Apple, so it is never run. "
                + "A Codex that starts through a script, as one installed with npm does, can't be checked. "
                + "The right-click menu names the file."
        case .off:
            "It is switched off, so nothing is run or read. To switch it on, right-click, read the file and signer named there, "
                + "and choose \(Words.showItem). That allows that program to be run, until it changes."
        case .changed:
            "Codex has changed since you allowed it, so it isn't run. To allow it as it is now, right-click, "
                + "read the file and signer named there, and choose \(Words.showItem)."
        case .reading: "Asking Codex now."
        case .stale: "The last reading is too old or doesn't add up, so it isn't shown."
        case .failed(.wontStart):
            "Codex didn't start, or ended before answering. Update Codex, then allow the new one from the right-click menu. "
                + "This one is tried again when you switch this off and on."
        case .failed(.swapped):
            "The program that started wasn't the Codex you allowed, so it was ended before anything was asked. "
                + "It is tried again when you switch this off and on."
        case .failed(.signedOut):
            "Codex answered that it isn't signed in. Sign in with “codex login”. It is asked again every 2 minutes."
        case .failed(.refused):
            "Codex answered with an error. It is asked again every 2 minutes. If this keeps happening, update Codex."
        case .failed(.noFigure): "Codex answered, but without one 7-day limit of its own to show."
        case .failed(.tooSlow): "Codex didn't answer in time. It is asked again every 2 minutes."
        }
        return [Words.source, fix].compactMap { $0 }.joined(separator: " ")
    }

    /// One line for the minimized dot and for VoiceOver.
    var summary: String {
        if case .figure(let limit) = self { return "\(Words.title): \(limit.used)% used" }
        return "\(Words.title) unavailable: \(reason ?? "")"
    }
}

// MARK: - Appearance

@MainActor
final class WidgetState: ObservableObject {
    @Published var arrived = false // False just before it floats in.
    @Published var hovering = false
    @Published var focused = false
    @Published var minimized = false
    @Published var notice: String? // A problem to show instead of the figures.
}

struct WidgetView: View {
    static let side = 148.0
    static let inset = 16.0
    static let dotSide = 44.0
    /// Clear space around the square, for its shadow and movement.
    static let margin = 28.0
    static let windowSide = side + 2 * margin

    @ObservedObject var model: UsageModel
    @ObservedObject var state: WidgetState
    let controller: WidgetController
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Read by Launcher.swift each time Skydive pauses.
    @AppStorage(Launcher.alwaysContinueKey) private var keepsGoing = false

    private var showsControls: Bool { state.hovering || state.focused }
    private var lifted: Bool { !state.arrived && !reduceMotion }

    var body: some View {
        ZStack {
            // Redraws on a timer so a figure expires even if a read hangs.
            TimelineView(.periodic(from: .now, by: 10)) { _ in
                let status = model.status(at: .now)
                if state.minimized {
                    dot(status).transition(shrink)
                } else {
                    square(status).transition(shrink)
                }
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.45, bounce: 0.25),
                   value: state.minimized)
        .contextMenu { commands }
        .gesture(WindowDragGesture())
        .allowsWindowActivationEvents(true)
        // Glides down into place while the panel fades in. Only fades with Reduce Motion.
        .scaleEffect(lifted ? 0.94 : 1)
        .offset(y: lifted ? -18 : 0)
        .animation(reduceMotion || !state.arrived ? nil : .spring(duration: 0.8, bounce: 0.12), value: state.arrived)
        .frame(width: Self.windowSide, height: Self.windowSide)
    }

    private var shrink: AnyTransition {
        reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity)
    }

    @ViewBuilder
    private var commands: some View {
        Button(state.minimized ? "Restore" : "Minimize") { controller.toggleMinimized() }
        Button("Close") { controller.closeWidget() }
        Divider()
        Button("Move to Top Left") { controller.moveToTopLeft() }
        Button("Move to Top Right") { controller.moveToTopRight() }
        Divider()
        // The file that would be run and who signed it, then the switch. Switching
        // it on allows exactly that program, so it is offered only for one that
        // passed the check. It takes effect at once. Off, nothing is run.
        if let path = model.path {
            Button((path as NSString).abbreviatingWithTildeInPath) {}.disabled(true)
            if let identity = model.identity {
                Button(Words.signedByItem(identity)) {}.disabled(true)
            } else {
                Button(model.refused ? Words.unverifiedItem : Words.checkingItem) {}.disabled(true)
            }
            Toggle(Words.showItem, isOn: Binding(get: { model.isOn }, set: { model.setOn($0) }))
                .disabled(model.identity == nil)
        } else {
            Button(Words.noCodexItem) {}.disabled(true)
        }
        if controller.isSky {
            Toggle(Words.keepGoingItem, isOn: $keepsGoing)
            Divider()
            Button("Close Skydive") { controller.closeSkydive() }
        }
        Button("Quit") { NSApp.terminate(nil) }
    }

    // MARK: Square

    private func square(_ status: UsageModel.Status) -> some View {
        content(status)
            .padding(Self.inset)
            .frame(width: Self.side, height: Self.side)
            .background { surface(RoundedRectangle(cornerRadius: 24, style: .continuous)) }
            .overlay(alignment: .topTrailing) { controls }
    }

    private func surface(_ shape: some Shape) -> some View {
        shape.fill(.regularMaterial).shadow(color: .black.opacity(0.18), radius: 10, y: 4)
    }

    /// Bare symbols with no background, in the clear strip above the text.
    private var controls: some View {
        HStack(spacing: 0) {
            control("minus", "Minimize widget", "Minimize (Command-M)") { controller.toggleMinimized() }
            control("xmark", "Close widget", "Close (Command-W). Skydive isn't affected.") { controller.closeWidget() }
        }
        .padding(.top, 2)
        .padding(.trailing, 6)
        .opacity(showsControls ? 1 : 0)
        .animation(.easeOut(duration: 0.15), value: showsControls)
        .allowsHitTesting(showsControls)
        .accessibilityHidden(!showsControls) // The square offers the same actions.
    }

    private func control(
        _ symbol: String, _ label: String, _ hint: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(hint)
    }

    private func content(_ status: UsageModel.Status) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            #if TESTING // The copy the tests run shows on the real screen, and says what it is.
            caption("Test copy, not Sky")
            #else
            caption(state.notice == nil ? Words.title : "Sky")
            #endif
            Spacer(minLength: 4)
            if let notice = state.notice {
                Text(notice).font(.system(size: 12)).minimumScaleFactor(0.75)
                    .fixedSize(horizontal: false, vertical: false)
            } else if case .figure(let limit) = status {
                meter(limit)
            } else {
                Text("Unavailable").font(.system(size: 17, weight: .light))
                caption(status.reason ?? "").padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .help(status.help)
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Minimize") { controller.toggleMinimized() }
        .accessibilityAction(named: "Close") { controller.closeWidget() }
    }

    @ViewBuilder
    private func meter(_ limit: CodexWeekLimit) -> some View {
        HStack(spacing: 0) {
            figure(limit.used, "used")
            figure(limit.left, "left")
        }
        Capsule()
            .fill(.quaternary)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(.primary)
                    .frame(width: (Self.side - 2 * Self.inset) * limit.percentUsed / 100)
            }
            .frame(height: 4)
            .padding(.top, 10)
            .padding(.bottom, 6)
        caption("Resets \(limit.resetsAt.formatted(.dateTime.weekday().hour().minute()))")
    }

    private func figure(_ percent: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(percent)%").font(.system(size: 22, weight: .light)).monospacedDigit()
            caption(label)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    // MARK: Minimized

    private func dot(_ status: UsageModel.Status) -> some View {
        var used = "–"
        if case .figure(let limit) = status { used = "\(limit.used)%" }
        return Text(used)
            .font(.system(size: 13, weight: .medium))
            .monospacedDigit()
            .frame(width: Self.dotSide, height: Self.dotSide)
            .background { surface(Circle()) }
            .contentShape(Circle())
            .onTapGesture { controller.toggleMinimized() }
            .help("Click to restore. \(status.summary)")
            .accessibilityElement()
            .accessibilityLabel("Usage widget, minimized. \(status.summary)")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { controller.toggleMinimized() }
            .accessibilityAction(named: "Close") { controller.closeWidget() }
    }
}

// MARK: - Panel

/// Can take the keyboard when asked, which a borderless panel normally can't.
final class WidgetPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Responds to the first click without taking the keyboard from another app.
final class WidgetHost: NSHostingView<WidgetView> {
    override var needsPanelToBecomeKey: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class WidgetController: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private static let centerKey = "center"

    private lazy var model = UsageModel()
    private let state = WidgetState()
    /// In Info.plist, so that tests can watch a pretend app instead.
    private let skydive = (Bundle.main.object(forInfoDictionaryKey: "HeySkyWatchedApp") as? String).map(WatchedApp.init)
    private lazy var launcher = Launcher(skydive: skydive)
    private var listener: Listener?
    private var noticeEnds: Task<Void, Never>?
    private var watching: NSKeyValueObservation?
    private var skydiveIsOpen = false
    /// True while the widget is showing only because Skydive opened.
    private var cameByItself = false
    private var closing = false
    private lazy var panel = WidgetPanel(
        contentRect: NSRect(x: 0, y: 0, width: WidgetView.windowSide, height: WidgetView.windowSide),
        styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered,
        defer: false
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = keyboardCommands()

        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false // The view draws its own.
        panel.isReleasedWhenClosed = false
        panel.title = "Hey Sky Usage"

        let host = WidgetHost(rootView: WidgetView(model: model, state: state, controller: self))
        host.addTrackingArea(NSTrackingArea(
            rect: Self.square(in: NSRect(origin: .zero, size: panel.frame.size)),
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self
        ))
        panel.contentView = host

        if let saved = UserDefaults.standard.string(forKey: Self.centerKey) {
            place(NSPointFromString(saved))
        } else {
            moveToTopRight()
        }
        panel.delegate = self // Set last, so only later moves are saved.

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        skydiveIsOpen = findSkydive()
        // Opened by macOS at login: wait for Skydive. Opened by anyone else: show.
        // Sky, just installed: explain the phrases instead of opening Skydive.
        let byHand = !openedAtLogin, installed = CommandLine.arguments.contains("--installed")
        if byHand || skydiveIsOpen { show() }
        cameByItself = !byHand || isSky
        if isSky { Task { await startListening(installed) } }
        if isSky && byHand && !installed { openSkydive() }
        watching = NSWorkspace.shared.observe(\.runningApplications) { [weak self] _, _ in
            DispatchQueue.main.async { self?.skydiveMayHaveChanged() }
        }
        // In case that notice comes too early or not at all.
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.skydiveMayHaveChanged() }
        }.tolerance = 1
    }

    private var openedAtLogin: Bool {
        NSAppleEventManager.shared().currentAppleEvent?
            .paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    // MARK: Listening, opening and closing, in Sky only

    var isSky: Bool { launcher != nil }

    private static let cannotHear = "Sky can't hear right now. Quit Sky and open it again."

    private func startListening(_ installed: Bool) async {
        launcher?.tell = { [weak self] in self?.notify($0) }
        let listener = Listener { [weak self] phrase in
            switch phrase {
            case .open: self?.openSkydive()
            case .close: self?.closeSkydive()
            }
        } cannotHear: { [weak self] deaf in
            if deaf {
                self?.notify(Self.cannotHear, for: 86_400)
            } else if self?.state.notice == Self.cannotHear { // Leaves any other message alone.
                self?.notify(nil)
            }
        }
        self.listener = listener
        #if TESTING
        listener.pretend(from: Bundle.main.bundleURL.deletingLastPathComponent())
        #else
        if installed { notify("Choose Allow, so Sky can hear “Open Sky”.", for: 300) }
        guard await Listener.allowed() else {
            return notify("Sky can't hear you. Allow it in System Settings > Privacy & Security > Microphone.", for: 60)
        }
        if installed, await !Ear.isReady() { notify("Getting Apple's speech model…", for: 600) }
        do { try await Ear.prepare() } catch {
            return notify("Apple's speech model isn't ready. Go online, then open Sky again.", for: 60)
        }
        listener.start()
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { listener.start() }
            }
        }
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { listener.stop() }
            }
        }
        for name in [AVCaptureDevice.wasConnectedNotification, AVCaptureDevice.wasDisconnectedNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { listener.restart() } // Not if it was stopped for sleep.
            }
        }
        if installed {
            try? SMAppService.mainApp.register() // Opens Sky at login. macOS tells the user.
            notify("Ready. Say “Open Sky”, and “Close Sky” when you're done.", for: 20)
        }
        #endif
    }

    /// The square comes at once, with its figure: it and Skydive opening are the
    /// sign that Sky heard. The launcher says something only if there is a wait.
    private func openSkydive() {
        guard let launcher else { return }
        if !panel.isVisible || closing {
            show()
            cameByItself = true
        }
        launcher.open(note: { self.notify($0.isEmpty ? nil : $0, for: 300) }) { self.notify($0.problem) }
    }

    func closeSkydive() {
        guard let launcher else { return }
        launcher.close(note: { self.notify($0.isEmpty ? nil : $0, for: 40) }) { self.notify($0.problem) }
    }

    /// True while a minimized square is open again to show a message.
    private var openedForNotice = false

    private func notify(_ message: String?, for seconds: Double = 15) {
        noticeEnds?.cancel()
        state.notice = message
        guard message != nil else {
            if openedForNotice { toggleMinimized() } // Small again, as the person had it.
            return leaveIfDone()
        }
        if state.minimized { // The dot has no room for words.
            toggleMinimized()
            openedForNotice = true
        }
        if !panel.isVisible || closing {
            show()
            cameByItself = true
        }
        noticeEnds = Task {
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { notify(nil) }
        }
    }

    /// Leaves with Skydive, unless someone opened the widget by hand.
    private func leaveIfDone() {
        if cameByItself && !findSkydive() && state.notice == nil && panel.isVisible { closeWidget() }
    }

    // MARK: Following Skydive

    private func findSkydive() -> Bool { skydive?.running != nil }

    private func skydiveMayHaveChanged() {
        let isOpen = findSkydive()
        guard isOpen != skydiveIsOpen else { return }
        skydiveIsOpen = isOpen
        if isOpen {
            if !panel.isVisible || closing {
                show()
                cameByItself = true
            }
        } else {
            leaveIfDone()
        }
    }

    // MARK: Showing and closing

    /// Opening the app again, from a shortcut, Spotlight or Finder.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        show()
        cameByItself = isSky // The widget alone was asked for by hand, so it stays when Skydive quits.
        openSkydive()
        return false
    }

    /// Only when someone opens the app in front, not in the background.
    func applicationDidBecomeActive(_ notification: Notification) {
        if isSky {
            NSApp.hide(nil) // Gives the keyboard back. The square itself can't be hidden.
        } else if panel.isVisible && !closing {
            panel.makeKey()
        }
    }

    private func show() {
        closing = false
        state.minimized = false
        openedForNotice = false
        place(center)
        if !panel.isVisible { panel.alphaValue = 0 }
        NSApp.unhideWithoutActivation()
        panel.orderFrontRegardless()
        state.hovering = Self.square(in: panel.frame).contains(NSEvent.mouseLocation)
        if NSApp.isActive && !isSky { panel.makeKey() }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
        // On the next pass, so the first frame is drawn before it moves.
        DispatchQueue.main.async { self.state.arrived = true }
        model.setShowing(true) // Codex is asked only while the square shows.
    }

    /// Hides the widget. The app keeps running, but stops asking Codex.
    @objc func closeWidget() {
        closing = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            panel.animator().alphaValue = 0
        } completionHandler: {
            MainActor.assumeIsolated { self.finishClosing() }
        }
    }

    private func finishClosing() {
        guard closing else { return } // It was opened again during the fade.
        closing = false
        panel.orderOut(nil)
        model.setShowing(false)
        state.arrived = false
        state.hovering = false
        if NSApp.isActive { NSApp.hide(nil) } // Returns to the previous app.
    }

    @objc func toggleMinimized() {
        openedForNotice = false
        state.minimized.toggle()
        if !state.minimized { place(center) } // The square needs more room.
    }

    // MARK: Position

    private var center: NSPoint { NSPoint(x: panel.frame.midX, y: panel.frame.midY) }

    private static func square(in frame: NSRect) -> NSRect {
        frame.insetBy(dx: WidgetView.margin, dy: WidgetView.margin)
    }

    /// Puts the square fully on the display nearest to the given point.
    private func place(_ point: NSPoint) {
        guard let nearest = Self.nearest(to: point, in: NSScreen.screens.map(\.visibleFrame)) else { return }
        panel.setFrameOrigin(NSPoint(
            x: nearest.x - WidgetView.windowSide / 2,
            y: nearest.y - WidgetView.windowSide / 2
        ))
    }

    /// The closest center that keeps the whole square inside one display.
    static func nearest(to point: NSPoint, in displays: [NSRect]) -> NSPoint? {
        let half = WidgetView.side / 2
        return displays.map { display in
            let area = display.insetBy(dx: half, dy: half)
            return NSPoint(
                x: min(max(point.x, area.minX), area.maxX),
                y: min(max(point.y, area.minY), area.maxY)
            )
        }.min { hypot($0.x - point.x, $0.y - point.y) < hypot($1.x - point.x, $1.y - point.y) }
    }

    @objc func moveToTopLeft() {
        guard let area = (panel.screen ?? NSScreen.screens.first)?.visibleFrame else { return }
        let inset = 12 + WidgetView.side / 2
        place(NSPoint(x: area.minX + inset, y: area.maxY - inset))
    }

    @objc func moveToTopRight() {
        guard let area = (panel.screen ?? NSScreen.screens.first)?.visibleFrame else { return }
        let inset = 12 + WidgetView.side / 2
        place(NSPoint(x: area.maxX - inset, y: area.maxY - inset))
    }

    @objc private func screensChanged() { place(center) }

    func windowDidMove(_ notification: Notification) {
        UserDefaults.standard.set(NSStringFromPoint(center), forKey: Self.centerKey)
    }

    // MARK: Pointer and keyboard

    // Called by the tracking area, even while another app is in front.
    @objc(mouseEntered:) func mouseEntered(_ event: NSEvent) { state.hovering = true }
    @objc(mouseExited:) func mouseExited(_ event: NSEvent) { state.hovering = false }

    func windowDidBecomeKey(_ notification: Notification) { state.focused = true }
    func windowDidResignKey(_ notification: Notification) { state.focused = false }

    /// Never drawn, because the app has no menu bar, but its keys still work.
    private func keyboardCommands() -> NSMenu {
        func arrow(_ key: Int) -> String { UnicodeScalar(key).map { String($0) } ?? "" }
        let menu = NSMenu()
        for (title, action, key) in [
            ("Minimize or Restore", #selector(toggleMinimized), "m"),
            ("Close", #selector(closeWidget), "w"),
            ("Move to Top Left", #selector(moveToTopLeft), arrow(NSLeftArrowFunctionKey)),
            ("Move to Top Right", #selector(moveToTopRight), arrow(NSRightArrowFunctionKey)),
        ] {
            menu.addItem(withTitle: title, action: action, keyEquivalent: key).target = self
        }
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let holder = NSMenuItem()
        holder.submenu = menu
        let bar = NSMenu()
        bar.addItem(holder)
        return bar
    }
}
