// Hey Sky usage widget: where the figure comes from, and when it may be shown.
//
// OFF BY DEFAULT. Until the person switches it on from the square's menu, no
// process is started and nothing is asked. Before that, the widget only looks
// whether a Codex command exists and checks that file's signature, without
// running it, so that the menu can name what the switch would allow.
//
// ONLY AN ALLOWED PROGRAM IS RUN. A file named codex in a usual folder could be
// anything. So finding one is never enough to run it. The file must pass
// macOS's check of its signature, and the person must allow exactly that
// program from the menu, where its file and signer are shown. It is checked
// again before every run. If it has changed, or no longer passes, nothing is
// run and no figure shows until the person allows it as it is now.
//
// Switched on, and only while the square is showing, it asks the person's own
// Codex for its limits with the documented "account/rateLimits/read" of
// `codex app-server`. Codex uses its own sign-in: the widget never sees, asks
// for or stores any credential, and saves no figures.
//
// WHAT THE FIGURE IS. OpenAI describes that request only as fetching ChatGPT
// rate limits, and doesn't define the fields of its answer. So the widget shows
// one thing: the limit that the answer itself marks as Codex's and whose stated
// length is exactly 7 days. It calls it that, the 7-day limit this Codex
// reports. Nothing here says how it relates to Skydive, because OpenAI doesn't.
// No real answer has been seen yet, so the field shapes below are unconfirmed:
// anything unexpected shows as unavailable, never as a figure.

import Foundation
import Security
import os

struct CodexWeekLimit: Equatable {
    static let weekInMinutes = 7.0 * 24 * 60

    let percentUsed: Double
    let resetsAt: Date
    let readAt: Date // When it was fetched, never when it was saved.

    /// Rounded once, so that the two figures always add up to 100.
    var used: Int { Int(min(max(percentUsed, 0), 100).rounded()) }
    var left: Int { 100 - used }

    /// False when implausible, too old, dated in the future (beyond a small
    /// clock correction) or past its reset. The reset is taken as seconds since
    /// 1970. If that guess is wrong, it fails here and no figure shows.
    func isShowable(at now: Date, staleAfter: TimeInterval) -> Bool {
        (0...100).contains(percentUsed)
            && (-5..<staleAfter).contains(now.timeIntervalSince(readAt))
            && resetsAt > now
            && resetsAt < now.addingTimeInterval(8 * 86_400)
    }

    /// Reads one answer. Nil unless the answer itself says the limits are
    /// Codex's, and they hold exactly one 7-day limit with a figure and a reset
    /// time. Never guesses from another limit, such as the 5-hour one.
    init?(answer: [String: Any], readAt: Date) {
        guard let result = answer["result"] as? [String: Any] else { return nil }
        let general = result["rateLimits"] as? [String: Any]
        let named = (result["rateLimitsByLimitId"] as? [String: Any])?["codex"] as? [String: Any]
        guard let limits = named ?? general else { return nil }
        // Limits listed under "codex" may leave out their own name. Others must give it.
        let id = limits["limitId"]
        guard id as? String == "codex" || (named != nil && Self.isMissing(id)) else { return nil }
        // Spending limits from another provider aren't a ChatGPT limit.
        guard Self.isMissing(limits["individualLimit"]), Self.isMissing(general?["individualLimit"]) else { return nil }
        let week = ["primary", "secondary"]
            .compactMap { limits[$0] as? [String: Any] }
            .filter { Self.number($0["windowDurationMins"]) == Self.weekInMinutes }
        guard week.count == 1,
              let used = Self.number(week[0]["usedPercent"]),
              let resets = Self.number(week[0]["resetsAt"])
        else { return nil }
        percentUsed = used
        resetsAt = Date(timeIntervalSince1970: resets)
        self.readAt = readAt
    }

    private static func isMissing(_ value: Any?) -> Bool { value == nil || value is NSNull }

    /// Only a real, finite number. Foundation also hands over true and false as
    /// numbers (1 and 0), so those are told apart by their type and refused.
    private static func number(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
              number.doubleValue.isFinite else { return nil }
        return number.doubleValue
    }
}

/// What a file is, as far as macOS can tell without running it.
///
/// THE LIMIT OF THIS. The check shows that the file is a program signed with an
/// Apple Developer ID, notarized by Apple, unaltered and not revoked. It doesn't
/// show that the signer is OpenAI. No verified source for OpenAI's Team ID was at
/// hand, so none is written here. Instead the menu shows the signer, and the
/// person allows exactly that program. Whether that signer is the right one is
/// theirs to judge.
struct CodexIdentity: Codable, Equatable, Sendable {
    let path: String   // Where the file really is, with every link followed.
    let team: String   // The signer's Apple Team ID.
    let signer: String // The name on the signing certificate.
    let hash: String   // Of the signed code. Any change to the program changes it.
}

extension CodexIdentity {
    /// A Developer ID application, notarized. Apple's own programs don't pass.
    static let requirement = "anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists"
        + " and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and notarized"

    /// Where a file really is. Nil if there is nothing there.
    static func real(_ path: String) -> String? {
        guard let found = realpath(path, nil) else { return nil }
        defer { free(found) }
        return String(cString: found)
    }

    /// Checks a file and never runs it. Nil means refused: a missing file, a
    /// folder, a script, or a program that is unsigned, signed by nobody in
    /// particular, altered, revoked or not notarized. A link is followed first,
    /// so what is checked is the file that would run.
    init?(checking command: String) {
        var kind = stat(), code: SecStaticCode?, wanted: SecRequirement?, facts: CFDictionary?
        guard let path = Self.real(command), stat(path, &kind) == 0, kind.st_mode & S_IFMT == S_IFREG else { return nil }
        // Every part of the file, strictly, and not trusting a revoked certificate.
        let strict = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures
                                    | SecCSFlags.enforceRevocationChecks.rawValue)
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, [], &code) == errSecSuccess, let code,
              SecRequirementCreateWithString(Self.requirement as CFString, [], &wanted) == errSecSuccess, let wanted,
              SecStaticCodeCheckValidityWithErrors(code, strict, wanted, nil) == errSecSuccess,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &facts) == errSecSuccess,
              let facts = facts as? [String: Any],
              let team = facts[kSecCodeInfoTeamIdentifier as String] as? String, team.wholeMatch(of: #/[A-Z0-9]{10}/#) != nil,
              let hash = facts[kSecCodeInfoUnique as String] as? Data, !hash.isEmpty,
              let leaf = (facts[kSecCodeInfoCertificates as String] as? [SecCertificate])?.first
        else { return nil }
        // The name and team shown for approval must be the certificate's own,
        // not only what the signature says about itself.
        var name: CFString?, sameTeam: SecRequirement?
        guard SecCertificateCopyCommonName(leaf, &name) == errSecSuccess, let name = name as String?, !name.isEmpty,
              SecRequirementCreateWithString("certificate leaf[subject.OU] = \"\(team)\"" as CFString, [], &sameTeam) == errSecSuccess,
              let sameTeam, SecStaticCodeCheckValidity(code, [], sameTeam) == errSecSuccess
        else { return nil }
        self.init(path: path, team: team, signer: name, hash: hash.map { String(format: "%02x", $0) }.joined())
    }

    /// Whether the program running under that process number is the signed code
    /// with that hash, valid, and still what its file holds.
    static func isRunning(_ program: pid_t, hash: String) -> Bool {
        var code: SecCode?, wanted: SecRequirement?
        guard !hash.isEmpty, hash.allSatisfy(\.isHexDigit),
              SecCodeCopyGuestWithAttributes(nil, [kSecGuestAttributePid: program] as CFDictionary, [], &code) == errSecSuccess,
              let code,
              SecRequirementCreateWithString("cdhash H\"\(hash)\"" as CFString, [], &wanted) == errSecSuccess, let wanted
        else { return false }
        return SecCodeCheckValidity(code, [], wanted) == errSecSuccess
    }
}

/// How a file is checked, and then the program started from it. The tests put
/// pretend checks here, because no signed Codex can be made up.
struct CodexCheck: Sendable {
    var file: @Sendable (String) -> CodexIdentity? = { CodexIdentity(checking: $0) }
    var running: @Sendable (pid_t, String) -> Bool = { CodexIdentity.isRunning($0, hash: $1) }
}

/// Asks the user's own Codex once, then ends that process.
struct CodexSource: Sendable {
    let command: String
    var timeLimit: TimeInterval = 20
    /// Whether the program just started, by its process number, is the allowed one.
    let isAllowed: @Sendable (pid_t) -> Bool

    /// Why there is no figure. `wontStart`: it is missing, can't be run, or
    /// ended before saying anything. `swapped`: what started wasn't the allowed
    /// program. `signedOut`: its error says so itself.
    enum Problem: Error { case wontStart, swapped, signedOut, refused, noFigure, tooSlow }

    /// Stops early, and ends Codex, if the read is no longer wanted.
    func read() async throws -> CodexWeekLimit {
        let unwanted = OSAllocatedUnfairLock(initialState: false)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { answer in
                DispatchQueue.global(qos: .utility).async {
                    answer.resume(with: Result { try self.readNow { unwanted.withLock { $0 } } })
                }
            }
        } onCancel: {
            unwanted.withLock { $0 = true }
        }
    }

    private func readNow(_ unwanted: () -> Bool) throws -> CodexWeekLimit {
        if unwanted() { throw CancellationError() }
        let process = Process(), input = Pipe(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: command)
        process.arguments = ["app-server"]
        // System folders only. One checked program needs nothing from its own
        // folder, and whatever else lies there was never checked.
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"
        process.environment = environment
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice // Never kept or shown.
        do { try process.run() } catch { throw Problem.wontStart }
        defer { finish(process, input) }
        // The file was checked, but it could have been exchanged in the moment
        // before it started. So the running program is checked too, before it is
        // told anything. One that isn't the allowed program is ended at once.
        guard isAllowed(process.processIdentifier) else {
            guard process.isRunning else { throw Problem.wontStart }
            kill(process.processIdentifier, SIGKILL)
            throw Problem.swapped
        }

        let deadline = Date().addingTimeInterval(timeLimit)
        var unread = Data()
        send(["method": "initialize", "id": 0, "params": ["clientInfo":
            ["name": "hey_sky_usage", "title": "Hey Sky Usage", "version": "0.3"]]], to: input)
        _ = try answer(to: 0, from: output, &unread, deadline, unwanted)
        send(["method": "initialized", "params": [String: Any]()], to: input)
        send(["method": "account/rateLimits/read", "id": 1], to: input)
        let reply = try answer(to: 1, from: output, &unread, deadline, unwanted)
        guard let limit = CodexWeekLimit(answer: reply, readAt: Date()) else { throw Problem.noFigure }
        return limit
    }

    /// If Codex has ended, this does nothing, and the next read finds that out.
    private func send(_ message: [String: Any], to input: Pipe) {
        guard let line = try? JSONSerialization.data(withJSONObject: message) else { return }
        try? input.fileHandleForWriting.write(contentsOf: line + [10])
    }

    /// One message per line. Skips notices, and gives up at the deadline.
    private func answer(
        to id: Int, from output: Pipe, _ unread: inout Data, _ deadline: Date, _ unwanted: () -> Bool
    ) throws -> [String: Any] {
        let file = output.fileHandleForReading.fileDescriptor
        while true {
            while let end = unread.firstIndex(of: 10) {
                let line = unread[unread.startIndex..<end]
                unread = Data(unread[(end + 1)...])
                guard let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                      message["method"] == nil, (message["id"] as? NSNumber)?.intValue == id else { continue }
                if let error = message["error"] {
                    throw Self.saysSignedOut(error) ? Problem.signedOut : Problem.refused
                }
                return message
            }
            if unwanted() { throw CancellationError() }
            let left = deadline.timeIntervalSinceNow
            guard left > 0 else { throw Problem.tooSlow }
            guard unread.count < 4_000_000 else { throw Problem.noFigure }
            // Looks 5 times a second whether the read is still wanted.
            var wait = pollfd(fd: file, events: Int16(POLLIN), revents: 0)
            guard poll(&wait, 1, Int32(min(left, 0.2) * 1000) + 1) > 0 else { continue }
            var bytes = [UInt8](repeating: 0, count: 65_536)
            let size = Darwin.read(file, &bytes, bytes.count)
            // Ended. Before its first answer, it never really started.
            guard size > 0 else { throw id == 0 ? Problem.wontStart : Problem.noFigure }
            unread.append(contentsOf: bytes[0..<size])
        }
    }

    /// True only if the error plainly says that Codex isn't signed in. The
    /// error's words are looked at here and then dropped: never kept or shown.
    static func saysSignedOut(_ error: Any) -> Bool {
        guard let error = error as? [String: Any] else { return false }
        var words = error["message"] as? String ?? ""
        if let data = error["data"] as? String {
            words += " " + data
        } else if let data = error["data"], JSONSerialization.isValidJSONObject(data),
                  let text = try? JSONSerialization.data(withJSONObject: data) {
            words += " " + String(decoding: text, as: UTF8.self)
        }
        return words.contains(#/\b(unauthorized|unauthenticated|not (logged|signed) in|log ?in required|401)\b/#.ignoresCase())
    }

    /// Closing its input asks it to finish. It gets 2 seconds before being ended.
    private func finish(_ process: Process, _ input: Pipe) {
        try? input.fileHandleForWriting.close()
        if process.isRunning { process.terminate() }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 2) {
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
        }
    }

    /// Looks for a Codex command in the usual places, and among nvm's Node
    /// versions in the newest that has one. Only looks: nothing is run or opened.
    /// What it finds is only a candidate. Being found never lets a file be run.
    static func find(home: String = NSHomeDirectory(), root: String = "") -> String? {
        let files = FileManager.default, nvm = home + "/.nvm/versions/node"
        let versions = ((try? files.contentsOfDirectory(atPath: nvm)) ?? [])
            .sorted { $0.compare($1, options: .numeric) == .orderedDescending }
        let folders = [home + "/.local/bin", root + "/opt/homebrew/bin", root + "/usr/local/bin",
                       home + "/.npm-global/bin", home + "/.volta/bin", home + "/.bun/bin"]
            + versions.map { "\(nvm)/\($0)/bin" }
        return folders.map { $0 + "/codex" }.first { path in
            var isFolder: ObjCBool = false
            return files.fileExists(atPath: path, isDirectory: &isFolder) && !isFolder.boolValue
                && files.isExecutableFile(atPath: path)
        }
    }

    /// Changes when the command's file does: where it really is, and the dates
    /// of the link and of the file itself.
    static func stamp(of command: String) -> String {
        func date(_ path: String) -> String {
            let changed = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
            return changed.map { "\($0.timeIntervalSince1970)" } ?? "missing"
        }
        let real = (command as NSString).resolvingSymlinksInPath
        return "\(real) \(date(command)) \(date(real))"
    }
}

@MainActor
final class UsageModel: ObservableObject {
    nonisolated static let refreshSeconds = 120.0
    nonisolated static let staleAfterSeconds = 300.0
    nonisolated static let commandKey = "codexCommand", showKey = "showCodexLimit", allowedKey = "codexAllowed"

    enum Status: Equatable {
        case figure(CodexWeekLimit)
        case noCodex, unverified, off, changed, reading, stale
        case failed(CodexSource.Problem)
    }

    /// The file that would be asked: one named by hand, or else one found.
    /// Only a candidate. Nothing is run because it is here.
    @Published private(set) var command: String?
    /// What the last check of that file showed. Nil before the first check, and
    /// when it was refused.
    @Published private(set) var identity: CodexIdentity?
    @Published private(set) var refused = false
    /// The program the person allowed from the menu, while their switch is on.
    @Published private(set) var allowed: CodexIdentity?
    @Published private(set) var latest: CodexWeekLimit?
    @Published private(set) var problem: CodexSource.Problem?

    private let defaults: UserDefaults
    private let find: () -> String?
    private let check: CodexCheck
    private let interval: TimeInterval, timeLimit: TimeInterval
    private var showing = false
    private var reading: Task<Void, Never>?
    /// The file as it was when last checked.
    private var checked: String?
    /// A program that wouldn't start, or wasn't the allowed one, as its file was then.
    private var gaveUp: (stamp: String, problem: CodexSource.Problem)?

    init(
        defaults: UserDefaults = .standard, find: @escaping () -> String? = { CodexSource.find() },
        check: CodexCheck = CodexCheck(), every interval: TimeInterval = UsageModel.refreshSeconds,
        timeLimit: TimeInterval = 20
    ) {
        self.defaults = defaults
        self.find = find
        self.check = check
        self.interval = interval
        self.timeLimit = timeLimit
        look()
    }

    /// On only while the file is still exactly the program the person allowed.
    var isOn: Bool { identity != nil && identity == allowed }

    /// For the menu: where the candidate really is, with every link followed.
    var path: String? { identity?.path ?? command.map { CodexIdentity.real($0) ?? $0 } }

    /// Reads the settings and looks for Codex. Runs and checks nothing.
    ///
    /// FAIL CLOSED, ON PURPOSE. A path set by hand is only the candidate, and no
    /// longer switches anything on. A switch left on by an earlier version, with
    /// no program allowed, counts as off. Either way nothing runs until the
    /// person allows the program from the menu.
    private func look() {
        let named = defaults.string(forKey: Self.commandKey).flatMap { $0.hasPrefix("/") ? $0 : nil }
        let found = named ?? find()
        if command != found {
            command = found
            identity = nil
            refused = false
            checked = nil
        }
        let record = defaults.bool(forKey: Self.showKey) ? defaults.string(forKey: Self.allowedKey) : nil
        let allowed = record.flatMap { try? JSONDecoder().decode(CodexIdentity.self, from: Data($0.utf8)) }
        if self.allowed != allowed { self.allowed = allowed }
    }

    /// Codex is asked only while the square is on screen: at once when it
    /// appears, then every 2 minutes. Hidden, nothing runs and no figure is kept.
    func setShowing(_ showing: Bool) {
        guard showing != self.showing else { return }
        self.showing = showing
        restart()
    }

    /// From the square's menu, and the only place that records what is allowed.
    /// Switching on allows exactly the program whose file and signer the menu was
    /// showing. Nothing else writes, replaces or removes that record: not a
    /// refresh, not a failure, and not switching off.
    func setOn(_ on: Bool) {
        if on {
            let coder = JSONEncoder()
            coder.outputFormatting = .sortedKeys
            guard let identity, let record = try? coder.encode(identity) else { return }
            defaults.set(String(decoding: record, as: UTF8.self), forKey: Self.allowedKey)
        }
        defaults.set(on, forKey: Self.showKey)
        gaveUp = nil
        restart()
    }

    private func restart() {
        let before = reading
        before?.cancel() // Which also ends a Codex that is still being asked.
        reading = nil
        show(nil)
        look()
        guard showing else { return }
        reading = Task { [weak self, interval] in
            await before?.value // So that two are never asked at once.
            while !Task.isCancelled {
                await self?.refresh()
                if self == nil { return }
                try? await Task.sleep(for: .seconds(interval))
            }
        }
    }

    /// Looks again, checks the file and, only if it is still the program the
    /// person allowed, asks once. A failed read clears the old figure.
    func refresh() async {
        look()
        guard let command else { return show(nil) }
        // Switched on, the file is checked before every run. Otherwise only when
        // its dates change: nothing is run on the strength of that check, and it
        // saves reading a large file every 2 minutes. Not on the main thread,
        // because macOS may take a while over it.
        let stamp = CodexSource.stamp(of: command)
        if allowed != nil || checked != stamp {
            let found = await Task.detached(priority: .utility) { [check] in check.file(command) }.value
            guard !Task.isCancelled, command == self.command else { return }
            checked = stamp
            if identity != found { identity = found }
            if refused != (found == nil) { refused = found == nil }
        }
        guard isOn, let identity else { return show(nil) }
        // A program that wouldn't start isn't run again until its file changes.
        // macOS writes a crash report every time it stops a program it doesn't trust.
        if let gaveUp, gaveUp.stamp == stamp { return show(nil, problem: gaveUp.problem) }
        gaveUp = nil
        do {
            // The checked file itself is run, not a link that could lead elsewhere by now.
            let source = CodexSource(command: identity.path, timeLimit: timeLimit) { [check] in
                check.running($0, identity.hash)
            }
            let limit = try await source.read()
            if !Task.isCancelled { show(limit) }
        } catch {
            if Task.isCancelled { return }
            let problem = error as? CodexSource.Problem ?? .wontStart
            if problem == .wontStart || problem == .swapped { gaveUp = (stamp, problem) }
            show(nil, problem: problem)
        }
    }

    func status(at now: Date) -> Status {
        guard command != nil else { return .noCodex }
        if refused { return .unverified }
        guard let allowed else { return .off }
        if let identity, identity != allowed { return .changed }
        if let latest {
            return latest.isShowable(at: now, staleAfter: Self.staleAfterSeconds) ? .figure(latest) : .stale
        }
        return problem.map(Status.failed) ?? .reading
    }

    /// Also used by the tests.
    func show(_ limit: CodexWeekLimit?, problem: CodexSource.Problem? = nil) {
        latest = limit
        self.problem = problem
    }
}
