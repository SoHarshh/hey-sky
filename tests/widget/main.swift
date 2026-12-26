// Checks the widget's figures, words, placement and drawing. Shows no window.
// Built and run by tests/test_widget.sh, with a pretend Codex, made-up figures
// and pretend signature checks only. The real Codex is never looked for,
// checked or run.

import AppKit
import CryptoKit
import Security
import SwiftUI
import os

var passes = 0, failures = 0
func check(_ ok: Bool, _ name: String) {
    print(ok ? "PASS  \(name)" : "FAIL  \(name)")
    if ok { passes += 1 } else { failures += 1 }
}

signal(SIGPIPE, SIG_IGN)
let fakes = CommandLine.arguments[1], pictures = CommandLine.arguments[2], sources = CommandLine.arguments[3]
let files = FileManager.default
let now = Date()
let later = now.addingTimeInterval(86_400 * 2).timeIntervalSince1970
setenv("FAKE_CODEX_LOG", "\(fakes)/log", 1) // Each pretend Codex notes here that it was started.

// MARK: - Figures

/// One made-up limit, and an answer that lists limits under "codex".
func week(_ used: Any = 50, _ minutes: Any = 10080, resets: Any? = nil) -> [String: Any] {
    ["usedPercent": used, "windowDurationMins": minutes, "resetsAt": resets ?? later]
}
func listed(_ primary: Any, _ secondary: Any = NSNull(), _ more: [String: Any] = [:]) -> [String: Any] {
    ["result": ["rateLimitsByLimitId": ["codex": ["primary": primary, "secondary": secondary].merging(more) { $1 }]]]
}
/// An answer with only the general entry, which must name itself.
func general(_ more: [String: Any] = [:]) -> [String: Any] {
    ["result": ["rateLimits": ["primary": week()].merging(more) { $1 }]]
}
func limit(_ answer: [String: Any]) -> CodexWeekLimit? { CodexWeekLimit(answer: answer, readAt: now) }
/// The same, from JSON text as Codex would send it.
func text(_ result: String) -> CodexWeekLimit? {
    limit((try? JSONSerialization.jsonObject(with: Data(#"{"id":1,"result":\#(result)}"#.utf8))) as? [String: Any] ?? [:])
}
func weekText(used: String = "50", minutes: String = "10080", resets: String? = nil) -> String {
    #"{"usedPercent":\#(used),"windowDurationMins":\#(minutes),"resetsAt":\#(resets ?? String(Int(later)))}"#
}
func listedText(_ primary: String, _ more: String = "") -> String {
    #"{"rateLimits":{"primary":null,"secondary":null},"rateLimitsByLimitId":{"codex":{"primary":\#(primary),"secondary":null\#(more)}}}"#
}
func showable(_ used: Any, age: Double = 0, resets: Double = 86_400) -> Bool {
    CodexWeekLimit(answer: listed(week(used, resets: now.addingTimeInterval(resets).timeIntervalSince1970)),
                   readAt: now.addingTimeInterval(-age))?.isShowable(at: now, staleAfter: 300) ?? false
}

check(showable(0) && showable(100) && showable(36.4), "ordinary figures show")
check(!showable(-1) && !showable(101), "impossible figures don't show")
check(!showable(50, age: 301) && !showable(50, age: -60), "old and future readings don't show")
check(!showable(50, resets: -1) && !showable(50, resets: 86_400 * 9), "past or distant resets don't show")
check(limit(listed(week(1e300)))?.used == 100 && !showable(1e300), "a huge figure doesn't show, or crash")
check(limit([:]) == nil && limit(["result": 5]) == nil && text("null") == nil, "an empty answer gives nothing")
check((0...1000).allSatisfy { n in
    let a = limit(listed(week(Double(n) / 10)))!
    return a.used + a.left == 100
}, "used and left always add up to 100")
check(limit(listed(week(36.4)))?.used == 36 && text(listedText(weekText(used: "36.4")))?.used == 36,
      "a plain answer is read, as values and as JSON text")

// Only real numbers
check(limit(listed(week("50"))) == nil && text(listedText(weekText(used: "\"50\""))) == nil, "text isn't taken as a figure")
check(limit(listed(week(NSNull()))) == nil && text(listedText(weekText(used: "null"))) == nil, "a missing figure isn't zero")
check(limit(listed(week(true))) == nil && limit(listed(week(false))) == nil
      && limit(listed(week(NSNumber(value: true)))) == nil, "true or false isn't a figure: values")
check(text(listedText(weekText(used: "true"))) == nil && text(listedText(weekText(used: "false"))) == nil,
      "true or false isn't a figure: JSON text")
check(limit(listed(week(50, resets: true))) == nil && text(listedText(weekText(resets: "true"))) == nil,
      "true isn't a reset time")
check(limit(listed(week(50, true))) == nil && text(listedText(weekText(minutes: "true"))) == nil, "true isn't a length")
check(limit(listed(week(Double.nan))) == nil && limit(listed(week(Double.infinity))) == nil
      && limit(listed(week(50, resets: Double.infinity))) == nil && limit(listed(week(50, Double.nan))) == nil
      && text(listedText(weekText(used: "1e999"))) == nil, "a figure that isn't finite is refused")
check(limit(listed(week(50, resets: "soon"))) == nil && text(listedText(weekText(resets: "null"))) == nil,
      "a reset time must be a number")

// Exactly 7 days
check(limit(listed(week(50, 300))) == nil && text(listedText(weekText(minutes: "300"))) == nil, "a 5-hour limit is never used")
check(limit(listed(week(50, 10080.9))) == nil && limit(listed(week(50, 10079.5))) == nil
      && limit(listed(week(50, NSDecimalNumber(string: "10080.9")))) == nil, "10080.9 minutes isn't 7 days: values")
check(text(listedText(weekText(minutes: "10080.9"))) == nil && text(listedText(weekText(minutes: "10080.0000001"))) == nil,
      "10080.9 minutes isn't 7 days: JSON text")
check(limit(listed(week(50, "10080"))) == nil && text(listedText(weekText(minutes: "\"10080\""))) == nil,
      "a length written as text is refused")
check(limit(listed(week(50, 10080.0))) != nil && limit(listed(week(50, NSNumber(value: Int32(10080))))) != nil
      && text(listedText(weekText(minutes: "10080.0"))) != nil, "exactly 10080 minutes is accepted, however it is written")
check(limit(listed(week(50, 300), week(36.4)))?.used == 36, "the 7-day limit is found in either place")
check(limit(listed(week(), week())) == nil, "two 7-day limits: neither is guessed")

// Whose limits they are
check(limit(listed(week())) != nil && text(listedText(weekText())) != nil, "listed under \"codex\": accepted")
check(limit(listed(week(), NSNull(), ["limitId": "codex"])) != nil
      && limit(listed(week(), NSNull(), ["limitId": NSNull()])) != nil, "listed under \"codex\", named or not: accepted")
check(limit(listed(week(), NSNull(), ["limitId": "other"])) == nil, "listed under \"codex\" but named otherwise: refused")
check(limit(general()) == nil && text(#"{"rateLimits":{"primary":\#(weekText()),"secondary":null}}"#) == nil,
      "a general entry with no name: refused")
check(limit(general(["limitId": NSNull()])) == nil
      && text(#"{"rateLimits":{"primary":\#(weekText()),"limitId":null}}"#) == nil, "a general entry named null: refused")
check(limit(general(["limitId": "codex"])) != nil
      && text(#"{"rateLimits":{"primary":\#(weekText()),"limitId":"codex"}}"#) != nil, "a general entry named \"codex\": accepted")
check(limit(general(["limitId": "codex_other"])) == nil && limit(general(["limitId": "Codex"])) == nil
      && limit(general(["limitId": 7])) == nil && limit(general(["limitId": true])) == nil
      && text(#"{"rateLimits":{"primary":\#(weekText()),"limitId":"codex_other"}}"#) == nil, "any other name: refused")
check(text(#"{"rateLimits":null,"rateLimitsByLimitId":{"other":{"primary":\#(weekText())}}}"#) == nil,
      "listed only under another name: refused")
check(text(#"{"rateLimits":{"primary":\#(weekText())},"rateLimitsByLimitId":{"codex":null}}"#) == nil
      && text(#"{"rateLimits":{"primary":\#(weekText()),"limitId":"codex"},"rateLimitsByLimitId":{"codex":null}}"#) != nil,
      "an empty \"codex\" entry leaves the general one to name itself")

// Another provider's spending
let spend: [String: Any] = ["limit": "100", "used": "12"]
check(limit(listed(week(), NSNull(), ["individualLimit": spend])) == nil
      && text(listedText(weekText(), #","individualLimit":{"limit":"100"}"#)) == nil, "a provider's spending limit: refused")
check(limit(general(["limitId": "codex", "individualLimit": spend])) == nil
      && text(#"{"rateLimits":{"primary":null,"secondary":null,"individualLimit":{"limit":"100"}},"rateLimitsByLimitId":{"codex":{"primary":\#(weekText())}}}"#) == nil,
      "a spending limit in the general entry: refused")
check(limit(listed(week(), NSNull(), ["individualLimit": NSNull()])) != nil
      && text(listedText(weekText(), #","individualLimit":null"#)) != nil, "an empty spending limit is no objection")

// Errors: only one that says so counts as not signed in
check(CodexSource.saysSignedOut(["code": -1, "message": "Unauthorized"])
      && CodexSource.saysSignedOut(["message": "Not logged in"])
      && CodexSource.saysSignedOut(["message": "Login required."])
      && CodexSource.saysSignedOut(["message": "HTTP 401"])
      && CodexSource.saysSignedOut(["message": "failed", "data": ["status": 401]])
      && CodexSource.saysSignedOut(["message": "failed", "data": "you are not signed in"]),
      "an error that says it isn't signed in is recognized")
check(!CodexSource.saysSignedOut(["code": -32603, "message": "Internal error"])
      && !CodexSource.saysSignedOut(["message": "error 14013"]) && !CodexSource.saysSignedOut(["message": "authorized"])
      && !CodexSource.saysSignedOut(["code": 401]) && !CodexSource.saysSignedOut("Unauthorized") && !CodexSource.saysSignedOut([:]),
      "any other error isn't taken for it")

// MARK: - Reading, from a pretend Codex

func started(_ fake: String) -> [pid_t] {
    let log = (try? String(contentsOfFile: "\(fakes)/log", encoding: .utf8)) ?? ""
    var programs: [pid_t] = []
    for line in log.split(separator: "\n") {
        let parts = line.split(separator: " ")
        if parts.count == 2, parts[0] == fake, let program = pid_t(parts[1]) { programs.append(program) }
    }
    return programs
}
func read(_ fake: String, limit: TimeInterval = 5) async -> (figure: CodexWeekLimit?, problem: CodexSource.Problem?, time: TimeInterval) {
    let began = Date()
    do {
        let figure = try await CodexSource(command: "\(fakes)/\(fake)", timeLimit: limit, isAllowed: { _ in true }).read()
        return (figure, nil, Date().timeIntervalSince(began))
    } catch {
        return (nil, error as? CodexSource.Problem, Date().timeIntervalSince(began))
    }
}
for good in ["plus", "pro", "names-itself", "old"] {
    check(await read(good).figure?.used == 36, "reads the 7-day limit: \(good)")
}
let expected: [(String, CodexSource.Problem)] = [
    ("unnamed", .noFigure), ("other-limit", .noFigure), ("listed-elsewhere", .noFigure), ("short-only", .noFigure),
    ("two-weeks", .noFigure), ("bool", .noFigure), ("bool-reset", .noFigure), ("fraction", .noFigure),
    ("text", .noFigure), ("provider", .noFigure), ("provider-week", .noFigure), ("garbled", .noFigure),
    ("signed-out", .signedOut), ("signed-out-data", .signedOut), ("error", .refused),
    ("ends", .wontStart), ("missing", .wontStart), ("not-runnable", .wontStart),
]
for (fake, problem) in expected {
    let result = await read(fake)
    check(result.figure == nil && result.problem == problem && result.time < 4, "gives nothing, promptly, and says why: \(fake)")
}
let silent = await read("deaf", limit: 1)
check(silent.figure == nil && silent.problem == .tooSlow && silent.time < 2, "gives up on a silent program")

// MARK: - Looking for Codex, in a made-up home folder

let home = "\(fakes)/home", root = "\(fakes)/root"
/// A file that would leave a mark if anything ran it.
func place(_ path: String, runnable: Bool = true) {
    try? files.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
    files.createFile(atPath: path, contents: Data("#!/bin/sh\necho ran >> '\(fakes)/ran'\n".utf8),
                     attributes: [.posixPermissions: runnable ? 0o755 : 0o644])
}
func found() -> String? { CodexSource.find(home: home, root: root) }
check(found() == nil, "finds nothing in an empty home")
try? files.createDirectory(atPath: "\(home)/.local/bin/codex", withIntermediateDirectories: true)
place("\(home)/.bun/bin/codex", runnable: false)
place("\(home)/.nvm/versions/node/v23.0.0/bin/node")
check(found() == nil, "a folder, or a file that can't be run, isn't a Codex")
for version in ["v9.9.0", "v22.3.0", "v22.19.0"] { place("\(home)/.nvm/versions/node/\(version)/bin/codex") }
check(found() == "\(home)/.nvm/versions/node/v22.19.0/bin/codex", "takes the newest Node version that has one")
var order = true
try? files.removeItem(atPath: "\(home)/.local/bin/codex")
try? files.removeItem(atPath: "\(home)/.bun/bin/codex")
for folder in ["\(home)/.bun/bin", "\(home)/.volta/bin", "\(home)/.npm-global/bin", "\(root)/usr/local/bin",
               "\(root)/opt/homebrew/bin", "\(home)/.local/bin"] {
    place("\(folder)/codex")
    order = order && found() == "\(folder)/codex"
}
check(order, "looks in each usual place, in order")
check(!files.fileExists(atPath: "\(fakes)/ran"), "looking runs nothing")

let link = "\(fakes)/link"
try? files.createSymbolicLink(atPath: link, withDestinationPath: "\(fakes)/plus")
let linked = CodexSource.stamp(of: link)
try? files.removeItem(atPath: link)
try? files.createSymbolicLink(atPath: link, withDestinationPath: "\(fakes)/pro")
let moved = CodexSource.stamp(of: link)
try? files.setAttributes([.modificationDate: now.addingTimeInterval(-500)], ofItemAtPath: "\(fakes)/pro")
check(linked != moved && moved != CodexSource.stamp(of: link) && CodexSource.stamp(of: link) == CodexSource.stamp(of: link),
      "notices when a command, or the file its link leads to, changes")

// MARK: - Pretend signature checks
//
// No signed Codex can be made up. So the model is given a pretend check: every
// file that can be read passes as signed by a made-up signer, with a hash made
// from its contents. A file with a ".refused" file beside it fails. None of
// this says anything about a real signature. The real check is tried further down.

@Sendable func pretendIdentity(_ path: String) -> CodexIdentity? {
    let real = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
    guard let contents = FileManager.default.contents(atPath: real),
          !FileManager.default.fileExists(atPath: real + ".refused") else { return nil }
    return CodexIdentity(path: real, team: "PRETEND123", signer: "Pretend Signer",
                         hash: SHA256.hash(data: contents).map { String(format: "%02x", $0) }.joined())
}
/// Every file that was checked, and what was asked about every program that was started.
let fileChecks = OSAllocatedUnfairLock(initialState: [String]())
let runChecks = OSAllocatedUnfairLock(initialState: [(program: pid_t, hash: String)]())
let pretend = CodexCheck(
    file: { path in
        fileChecks.withLock { $0.append(path) }
        return pretendIdentity(path)
    },
    running: { program, hash in
        runChecks.withLock { $0.append((program, hash)) }
        return true
    })

/// A copy of a pretend Codex, to change or refuse without touching the others.
func copy(_ fake: String, as name: String) -> String {
    try? files.copyItem(atPath: "\(fakes)/\(fake)", toPath: "\(fakes)/\(name)")
    return "\(fakes)/\(name)"
}
/// Changes what a pretend Codex holds, and so its hash. It still works.
func change(_ path: String) {
    guard let file = FileHandle(forWritingAtPath: path) else { return }
    _ = try? file.seekToEnd()
    try? file.write(contentsOf: Data("# changed\n".utf8))
    try? file.close()
}
func refuse(_ path: String) { files.createFile(atPath: path + ".refused", contents: nil) }
func json(_ identity: CodexIdentity) -> String {
    let coder = JSONEncoder()
    coder.outputFormatting = .sortedKeys
    return String(decoding: (try? coder.encode(identity)) ?? Data(), as: UTF8.self)
}
/// How many of these the pretend Codex says were sent a message.
func asked(_ fake: String) -> Int {
    let log = (try? String(contentsOfFile: "\(fakes)/log", encoding: .utf8)) ?? ""
    return log.split(separator: "\n").filter { $0.hasPrefix("asked \(fake) ") }.count
}
refuse(copy("plus", as: "plus.unsigned"))

// MARK: - Allowing, switching on and off, and how often Codex is run

/// Made-up settings that live only in memory, so no real ones are read or written.
final class PretendSettings: UserDefaults {
    var values: [String: Any] = [:]
    override func object(forKey name: String) -> Any? { values[name] }
    override func string(forKey name: String) -> String? { values[name] as? String }
    override func bool(forKey name: String) -> Bool { values[name] as? Bool ?? false }
    override func set(_ value: Any?, forKey name: String) { values[name] = value }
    override func set(_ value: Bool, forKey name: String) { values[name] = value }
}
func settings(_ values: [String: Any] = [:]) -> PretendSettings {
    let made = PretendSettings(suiteName: nil)!
    made.values = values
    return made
}
func wait(_ seconds: Double, until done: () -> Bool) async -> Bool {
    let deadline = Date().addingTimeInterval(seconds)
    while !done() {
        if Date() > deadline { return false }
        try? await Task.sleep(for: .milliseconds(20))
    }
    return true
}
func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
func alive(_ programs: [pid_t]) -> Int { programs.filter { kill($0, 0) == 0 }.count }

// The program that starts is checked before it is told anything
let unasked = asked("plus")
let asking = Date()
var notAllowed: CodexSource.Problem?
do { _ = try await CodexSource(command: "\(fakes)/plus", timeLimit: 5, isAllowed: { _ in false }).read() }
catch { notAllowed = error as? CodexSource.Problem }
let prompt = Date().timeIntervalSince(asking) < 2
await pause(0.5)
check(notAllowed == .swapped && prompt && asked("plus") == unasked && alive(started("plus")) == 0,
      "a program that isn't the allowed one is ended at once, and told nothing")
let teller = "\(fakes)/says-path"
files.createFile(atPath: teller, contents: Data("#!/bin/sh\necho \"$PATH\" > \"$0.path\"\n".utf8),
                 attributes: [.posixPermissions: 0o755])
_ = await read("says-path")
check((try? String(contentsOfFile: teller + ".path", encoding: .utf8)) == "/usr/bin:/bin:/usr/sbin:/sbin\n",
      "Codex is given the system's folders to look in, and not its own")

@MainActor func switching() async {
    func hasFigure(_ model: UsageModel) -> Bool {
        if case .figure = model.status(at: Date()) { true } else { false }
    }
    func made(
        _ kept: UserDefaults, _ path: String?, check: CodexCheck = pretend,
        every: TimeInterval = UsageModel.refreshSeconds, timeLimit: TimeInterval = 5
    ) -> UsageModel {
        UsageModel(defaults: kept, find: { path }, check: check, every: every, timeLimit: timeLimit)
    }
    /// What happens when the square appears and its menu's switch is chosen:
    /// the file is checked, then the person allows what the menu names.
    func allow(_ model: UsageModel) async {
        await model.refresh()
        model.setOn(true)
    }
    func record(_ kept: UserDefaults) -> String? { kept.string(forKey: "codexAllowed") }
    func checks() -> Int { fileChecks.withLock { $0.count } }
    let plus = "\(fakes)/plus", plusIs = pretendIdentity(plus)

    // Found, but never allowed
    var kept = settings()
    var model = made(kept, plus, every: 0.3)
    var before = started("plus").count
    var checked = checks()
    check(!model.isOn && model.identity == nil && model.status(at: now) == .off && checks() == checked,
          "off by default, and nothing is checked or run before the square shows")
    model.setShowing(true)
    await pause(0.8)
    check(model.status(at: Date()) == .off && !model.isOn && started("plus").count == before,
          "found but never allowed: showing the square runs nothing")
    check(model.identity == plusIs && plusIs != nil && model.path == plusIs?.path && kept.values.isEmpty,
          "the file is checked for the menu, and that writes nothing down")
    check(checks() == checked + 1, "off: the file is checked once, not each time the interval passes")
    try? files.setAttributes([.modificationDate: Date().addingTimeInterval(-900)], ofItemAtPath: plus)
    await pause(0.6)
    check(checks() == checked + 2 && started("plus").count == before, "off: it is checked again when the file changes, and still not run")

    // Allowed from the menu
    checked = checks()
    model.setOn(true)
    let allowed = record(kept)
    check(model.isOn && kept.bool(forKey: "showCodexLimit") && allowed == plusIs.map(json) && kept.values.count == 2,
          "the menu switches it on, and the program it allowed is remembered")
    check(await wait(4) { hasFigure(model) } && started("plus").count == before + 1, "allowed: asks at once, with no restart")
    let ran = runChecks.withLock { $0.last }
    check(ran?.hash == plusIs?.hash && ran?.program == started("plus").last,
          "the program that started is checked against the hash that was allowed")
    await pause(1)
    check(started("plus").count >= before + 3, "then asks again each time the interval passes")

    model.setShowing(false)
    check(model.latest == nil, "hidden: the figure is dropped")
    await pause(0.4)
    check(checks() - checked >= started("plus").count - before, "the file is checked before every run")
    before = started("plus").count
    await pause(0.9)
    check(started("plus").count == before, "hidden: nothing is run")
    model.setShowing(true)
    check(model.status(at: Date()) == .reading, "shown again: says it is reading, not an old figure")
    check(await wait(4) { hasFigure(model) } && started("plus").count == before + 1, "shown again: asks at once")

    model.setOn(false)
    check(model.status(at: Date()) == .off && model.latest == nil && !kept.bool(forKey: "showCodexLimit"),
          "switched off: the figure goes at once, and that is remembered")
    check(record(kept) == allowed, "switched off: the record of what was allowed is left alone")
    await pause(0.4)
    before = started("plus").count
    await pause(0.8)
    check(started("plus").count == before, "switched off: nothing is run")
    model.setOn(true)
    check(await wait(4) { hasFigure(model) } && started("plus").count == before + 1 && record(kept) == allowed,
          "switched on again: the same program is allowed and asked again")
    model.setShowing(false)
    model = made(kept, plus)
    await model.refresh()
    check(hasFigure(model) && record(kept) == allowed, "the app starting again: what was allowed still is")

    // The program changes after it was allowed
    let changing = copy("plus", as: "plus.changing")
    kept = settings()
    model = made(kept, changing)
    await allow(model)
    await model.refresh()
    let first = record(kept), wasAsked = hasFigure(model) && started("plus.changing").count == 1
    // Changed with its dates put back, as someone hiding the change would. Only the check can tell.
    let dates = try? files.attributesOfItem(atPath: changing)[.modificationDate], stamp = CodexSource.stamp(of: changing)
    change(changing)
    try? files.setAttributes([.modificationDate: dates as Any], ofItemAtPath: changing)
    await model.refresh()
    check(wasAsked && stamp == CodexSource.stamp(of: changing) && model.status(at: Date()) == .changed && !model.isOn
          && model.latest == nil && started("plus.changing").count == 1,
          "contents changed, even with the file's dates kept: not run, no figure, and it reads as off")
    check(model.status(at: Date()).reason == "Codex changed" && model.identity == pretendIdentity(changing)
          && model.identity.map(json) != first, "it says why, and the menu names the program as it is now")
    for _ in 0..<3 { await model.refresh() }
    check(started("plus.changing").count == 1 && record(kept) == first && kept.bool(forKey: "showCodexLimit") && kept.values.count == 2,
          "however often it looks, nothing is run and the record stays as the person made it")
    var again = made(kept, changing, every: 0.2)
    again.setShowing(true)
    await pause(0.7)
    again.setShowing(false)
    check(again.status(at: Date()) == .changed && started("plus.changing").count == 1 && record(kept) == first,
          "the app starting again doesn't run it either")
    model.setOn(true)
    await model.refresh()
    check(hasFigure(model) && started("plus.changing").count == 2 && record(kept) == pretendIdentity(changing).map(json)
          && record(kept) != first, "allowed again from the menu: the program as it is now is asked")

    // Another file in its place
    var whereIs = plus
    kept = settings()
    model = UsageModel(defaults: kept, find: { whereIs }, check: pretend, timeLimit: 5)
    await allow(model)
    await model.refresh()
    let onPlus = hasFigure(model)
    whereIs = "\(fakes)/pro"
    before = started("pro").count
    for _ in 0..<2 { await model.refresh() }
    check(onPlus && model.status(at: Date()) == .changed && !model.isOn && model.latest == nil
          && started("pro").count == before && record(kept) == plusIs.map(json), "another file found in its place: not run")
    let moving = "\(fakes)/moving"
    try? files.createSymbolicLink(atPath: moving, withDestinationPath: plus)
    kept = settings()
    model = made(kept, moving)
    await allow(model)
    before = started("plus").count
    await model.refresh()
    check(hasFigure(model) && started("plus").count == before + 1 && model.path == plusIs?.path && record(kept) == plusIs.map(json),
          "a link: the file it leads to is the one named, allowed and run")
    try? files.removeItem(atPath: moving)
    try? files.createSymbolicLink(atPath: moving, withDestinationPath: "\(fakes)/pro")
    before = started("pro").count
    for _ in 0..<2 { await model.refresh() }
    check(model.status(at: Date()) == .changed && !model.isOn && started("pro").count == before,
          "a link that leads elsewhere now: not run")

    // A program that doesn't pass the check
    let failing = copy("plus", as: "plus.failing")
    kept = settings()
    model = made(kept, failing)
    await allow(model)
    await model.refresh()
    let passed = hasFigure(model) && started("plus.failing").count == 1, passing = record(kept)
    refuse(failing)
    await model.refresh()
    check(passed && model.status(at: Date()) == .unverified && !model.isOn && model.identity == nil && model.latest == nil
          && started("plus.failing").count == 1, "it stops passing the check: not run, though it was allowed before")
    check(model.status(at: Date()).reason == "Codex isn't verified" && model.path == CodexIdentity.real(failing),
          "it says why, and the menu still names the file")
    model.setOn(true) // The menu's switch is disabled then. Even so:
    await model.refresh()
    check(!model.isOn && started("plus.failing").count == 1 && record(kept) == passing && kept.bool(forKey: "showCodexLimit"),
          "and it can't be switched on, nor the record changed")
    again = made(kept, failing, every: 0.2)
    again.setShowing(true)
    await pause(0.7)
    again.setShowing(false)
    check(again.status(at: Date()) == .unverified && started("plus.failing").count == 1 && record(kept) == passing,
          "the app starting again doesn't run it either, however long the square shows")
    try? files.removeItem(atPath: failing + ".refused")
    await model.refresh()
    check(hasFigure(model) && started("plus.failing").count == 2, "once it passes again, unchanged, what was allowed still stands")

    /// Shows the square for a while with settings made by hand or left from
    /// before. `quiet` if nothing was run and no setting was touched.
    func shown(_ values: [String: Any], find path: String?, expect fake: String = "plus") async -> (model: UsageModel, quiet: Bool) {
        let kept = settings(values), before = started(fake).count
        let model = made(kept, path, every: 0.2)
        model.setShowing(true)
        await pause(0.7)
        model.setShowing(false)
        return (model, started(fake).count == before && NSDictionary(dictionary: kept.values).isEqual(to: values))
    }
    let unsigned = "\(fakes)/plus.unsigned"
    try? files.removeItem(atPath: unsigned + ".refused")
    let asIfSigned = pretendIdentity(unsigned).map(json) ?? ""
    refuse(unsigned)
    var idle = await shown(["showCodexLimit": true, "codexAllowed": asIfSigned], find: unsigned, expect: "plus.unsigned")
    check(!asIfSigned.isEmpty && idle.quiet && started("plus.unsigned").isEmpty && idle.model.status(at: Date()) == .unverified,
          "a file that fails the check is never run, even with a record that allows it")

    // Settings from before, and settings made by hand
    idle = await shown(["showCodexLimit": true], find: plus)
    check(idle.quiet && idle.model.status(at: Date()) == .off && !idle.model.isOn,
          "a switch left on from before, with nothing allowed: nothing is run, and it reads as off")
    idle = await shown(["codexCommand": plus], find: nil)
    check(idle.quiet && idle.model.command == plus && idle.model.status(at: Date()) == .off && !idle.model.isOn,
          "a full path set by hand is the candidate, and switches nothing on")
    idle = await shown(["codexCommand": plus, "showCodexLimit": true], find: nil)
    check(idle.quiet && idle.model.status(at: Date()) == .off && !idle.model.isOn, "nor does setting the switch by hand as well")
    idle = await shown(["showCodexLimit": true, "codexAllowed": "{\"path\":\"\(plus)\"}"], find: plus)
    check(idle.quiet && idle.model.status(at: Date()) == .off && !idle.model.isOn, "a record that can't be read allows nothing")
    let another = CodexIdentity(path: plusIs?.path ?? "", team: "PRETEND123", signer: "Pretend Signer", hash: "00")
    idle = await shown(["showCodexLimit": true, "codexAllowed": json(another)], find: plus)
    check(idle.quiet && idle.model.status(at: Date()) == .changed && !idle.model.isOn,
          "a record of a different program at the same place doesn't allow this one")
    kept = settings(["codexCommand": plus])
    model = made(kept, nil)
    await allow(model)
    await model.refresh()
    check(hasFigure(model) && record(kept) == plusIs.map(json), "a path set by hand is allowed from the menu like any other")
    kept = settings(["showCodexLimit": true])
    model = made(kept, nil)
    await allow(model)
    check(model.status(at: now) == .noCodex && kept.values.count == 1
          && made(settings(["codexCommand": "codex"]), nil).status(at: now) == .noCodex,
          "with no Codex found there is nothing to switch on, or to allow")

    // What starts isn't the allowed program
    let starts = OSAllocatedUnfairLock(initialState: 0)
    let wrong = CodexCheck(file: pretendIdentity, running: { _, _ in
        starts.withLock { $0 += 1 }
        return false
    })
    kept = settings()
    model = made(kept, plus, check: wrong)
    await allow(model)
    let untold = asked("plus")
    await model.refresh()
    await pause(0.5)
    check(model.status(at: Date()) == .failed(.swapped) && model.latest == nil && starts.withLock { $0 } == 1
          && asked("plus") == untold && alive(started("plus")) == 0,
          "what started isn't the allowed program: it is ended, told nothing, and no figure shows")
    for _ in 0..<3 { await model.refresh() }
    check(starts.withLock { $0 } == 1 && model.status(at: Date()) == .failed(.swapped) && record(kept) == plusIs.map(json),
          "and it isn't started again, while the record stays as it was")

    // A Codex that won't start isn't run over and over
    let ends = "\(fakes)/ends", on = settings()
    model = made(on, ends, every: 0.2)
    await allow(model)
    before = started("ends").count
    await model.refresh()
    check(model.status(at: Date()) == .failed(.wontStart) && started("ends").count == before + 1, "a Codex that won't start is tried once")
    for _ in 0..<3 { await model.refresh() }
    model.setShowing(true)
    await pause(1)
    check(started("ends").count == before + 1, "and not again, however long the square shows")
    check(model.status(at: Date()) == .failed(.wontStart), "while it still says why")
    model.setShowing(false)
    try? files.setAttributes([.modificationDate: Date().addingTimeInterval(60)], ofItemAtPath: ends)
    await model.refresh()
    await model.refresh()
    check(started("ends").count == before + 2, "it is tried once more when its file's date changes")
    model.setOn(false)
    model.setOn(true)
    await model.refresh()
    check(started("ends").count == before + 3, "and when it is switched off and on")
    model = made(on, ends)
    await model.refresh()
    check(started("ends").count == before + 4, "and when the app starts again")

    // A Codex installed later, and a read that fails after one that worked
    var installed: String?
    kept = settings()
    model = UsageModel(defaults: kept, find: { installed }, check: pretend, timeLimit: 5)
    await model.refresh()
    check(model.status(at: Date()) == .noCodex, "no Codex: nothing to ask")
    installed = "\(fakes)/pro"
    before = started("pro").count
    await model.refresh()
    check(model.status(at: Date()) == .off && model.identity == pretendIdentity("\(fakes)/pro") && started("pro").count == before,
          "a Codex installed later is found and checked, and not run")
    model.setOn(true)
    await model.refresh()
    check(hasFigure(model), "and asked once it is allowed")
    installed = "\(fakes)/error"
    before = started("error").count
    await model.refresh()
    check(model.latest == nil && model.status(at: Date()) == .changed && started("error").count == before,
          "another Codex in its place clears the old figure, and isn't run")
    model.setOn(true)
    await model.refresh()
    check(model.latest == nil && model.status(at: Date()) == .failed(.refused), "allowed, its failed read shows no figure")

    // A Codex that never answers
    model = made(settings(), "\(fakes)/deaf", every: 0.2, timeLimit: 30)
    await allow(model)
    let earlier = started("deaf").count
    model.setShowing(true)
    let began = await wait(4) { started("deaf").count == earlier + 1 }
    check(began && model.status(at: Date()) == .reading, "says it is reading while the first answer is awaited")
    let hidden = Date()
    model.setShowing(false)
    check(await wait(4) { alive(started("deaf")) == 0 } && Date().timeIntervalSince(hidden) < 2,
          "hiding the square ends a Codex that is still being asked")
    var most = 0
    for _ in 0..<5 {
        model.setShowing(true)
        await pause(0.8)
        most = max(most, alive(started("deaf")))
        model.setShowing(false)
        await pause(0.05)
    }
    let all = Array(started("deaf").dropFirst(earlier + 1))
    check(most == 1 && all.count == 5, "showing and hiding 5 times: 5 started, and 1 at a time when looked at (most seen: \(most))")
    check(await wait(4) { alive(started("deaf")) == 0 }, "and none is left running")
}
await switching()

// MARK: - The real check, on files made here
//
// It can only be seen to refuse. A program signed with a Developer ID and
// notarized can't be made offline, and no real Codex is touched. So the real
// check is never seen to accept anything.

let real = "\(fakes)/real", tiny = "\(real)/tiny" // test_widget.sh built the tiny program, signed by nobody in particular.
place("\(real)/script")
try? files.createDirectory(atPath: "\(real)/folder", withIntermediateDirectories: true)
try? files.createSymbolicLink(atPath: "\(real)/link", withDestinationPath: "\(real)/script")
try? files.createSymbolicLink(atPath: "\(real)/link-to-tiny", withDestinationPath: tiny)

/// What a file's signature says of itself: its hash, whether it is sound, and
/// whether nobody in particular signed it.
func signature(of path: String) -> (hash: String, sound: Bool, byNobody: Bool) {
    var code: SecStaticCode?, facts: CFDictionary?
    guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, [], &code) == errSecSuccess, let code,
          SecCodeCopySigningInformation(code, [], &facts) == errSecSuccess, let facts = facts as? [String: Any]
    else { return ("", false, false) }
    let flags = (facts[kSecCodeInfoFlags as String] as? NSNumber)?.uint32Value ?? 0
    return ((facts[kSecCodeInfoUnique as String] as? Data ?? Data()).map { String(format: "%02x", $0) }.joined(),
            SecStaticCodeCheckValidity(code, [], nil) == errSecSuccess, flags & SecCodeSignatureFlags.adhoc.rawValue != 0)
}
let tinyIs = signature(of: tiny)
check(tinyIs.hash.count == 40 && tinyIs.sound && tinyIs.byNobody, "the tiny program has a sound signature, by nobody in particular")
var rule: SecRequirement?
check(SecRequirementCreateWithString(CodexIdentity.requirement as CFString, [], &rule) == errSecSuccess && rule != nil
      && CodexIdentity.requirement.hasSuffix(" and notarized"), "macOS accepts the rule for a signed, notarized program as written")
/// What macOS says when a file is held to that rule alone.
func held(_ path: String) -> OSStatus {
    var code: SecStaticCode?
    guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, [], &code) == errSecSuccess, let code else { return -1 }
    return SecStaticCodeCheckValidity(code, [], rule)
}
check(held(tiny) == errSecCSReqFailed && held("\(real)/script") == errSecCSUnsigned,
      "by that rule alone, the tiny program fails for its signer and a script for having no signature")
for (name, what) in [("script", "a script"), ("tiny", "a program signed by nobody in particular"), ("missing", "a missing file"),
                     ("folder", "a folder"), ("link", "a link to a script"), ("link-to-tiny", "a link to that program")] {
    check(CodexIdentity(checking: "\(real)/\(name)") == nil && CodexCheck().file("\(real)/\(name)") == nil,
          "the real check refuses \(what)")
}
check(CodexIdentity.real("\(real)/link") == CodexIdentity.real("\(real)/script") && CodexIdentity.real("\(real)/link") != nil
      && CodexIdentity.real("\(real)/missing") == nil, "a link is followed to the file itself")

@MainActor func realCheck() async {
    // The model, with the real check and a record that would allow the file.
    for name in ["script", "tiny"] {
        let path = "\(real)/\(name)"
        let record = json(CodexIdentity(path: CodexIdentity.real(path) ?? "", team: "PRETEND123", signer: "Pretend Signer",
                                        hash: name == "tiny" ? tinyIs.hash : "00"))
        let kept = settings(["showCodexLimit": true, "codexAllowed": record])
        let model = UsageModel(defaults: kept, find: { path }, every: 0.2)
        model.setShowing(true)
        await pause(0.6)
        model.setOn(true)
        await pause(0.3)
        model.setShowing(false)
        check(model.status(at: Date()) == .unverified && !model.isOn && model.path == CodexIdentity.real(path)
              && kept.string(forKey: "codexAllowed") == record && kept.values.count == 2,
              "with the real check, the model never allows or runs \(name == "tiny" ? "that program" : "a script")")
    }
}
await realCheck()
check(!files.fileExists(atPath: "\(fakes)/ran"), "and no script here was run by being looked for or checked")

// The program that is running, by its hash
func asks(_ hash: String) async -> (problem: CodexSource.Problem?, time: TimeInterval) {
    let began = Date()
    do {
        _ = try await CodexSource(command: tiny, timeLimit: 1, isAllowed: { CodexIdentity.isRunning($0, hash: hash) }).read()
        return (nil, Date().timeIntervalSince(began))
    } catch {
        return (error as? CodexSource.Problem, Date().timeIntervalSince(began))
    }
}
let zeros = String(repeating: "0", count: 40)
let right = await asks(tinyIs.hash), other = await asks(zeros)
check(right.problem == .tooSlow, "started with the hash that was allowed, the tiny program passes and is asked (it never answers)")
check(other.problem == .swapped && other.time < 0.5, "started with another hash allowed, it is ended at once")

let running = Process(), held = Pipe()
running.executableURL = URL(fileURLWithPath: tiny)
running.standardInput = held
try? running.run()
let program = running.processIdentifier
check(running.isRunning && CodexIdentity.isRunning(program, hash: tinyIs.hash), "a running program is recognized by its hash")
check(!CodexIdentity.isRunning(program, hash: zeros) && !CodexIdentity.isRunning(program, hash: "")
      && !CodexIdentity.isRunning(program, hash: tinyIs.hash + "\" or cdhash H\"" + tinyIs.hash)
      && !CodexIdentity.isRunning(getpid(), hash: tinyIs.hash), "another hash, other words, or another program isn't taken for it")
try? files.removeItem(atPath: tiny)
try? files.copyItem(atPath: CommandLine.arguments[0], toPath: tiny)
check(signature(of: tiny).hash != tinyIs.hash && !CodexIdentity.isRunning(program, hash: tinyIs.hash)
      && !CodexIdentity.isRunning(program, hash: signature(of: tiny).hash),
      "a program whose file was exchanged after it started isn't taken for either")
try? held.fileHandleForWriting.close()
running.waitUntilExit()
check(!CodexIdentity.isRunning(program, hash: tinyIs.hash), "nor is a program that has ended")
print("NOTE  The real check was only seen to refuse. No signed, notarized program can be made offline, and no real Codex was looked for, checked or run.")

// MARK: - Words

/// The quoted text in a Swift file. Comments don't count, and nor does code.
func quoted(in source: String) -> [String] {
    var found: [String] = [], current = "", depth: [Int] = [] // Open brackets of each \( ) being read.
    var inText = false
    let letters = Array(source)
    var i = 0
    while i < letters.count {
        let letter = letters[i], next = i + 1 < letters.count ? letters[i + 1] : " "
        if inText {
            if letter == "\\" && next == "(" { inText = false; depth.append(1); found.append(current); current = ""; i += 1 }
            else if letter == "\\" { current.append(next); i += 1 }
            else if letter == "\"" { inText = false; found.append(current); current = "" }
            else { current.append(letter) }
        } else if letter == "/" && next == "/" {
            while i < letters.count && letters[i] != "\n" { i += 1 }
        } else if letter == "\"" {
            inText = true
        } else if !depth.isEmpty && letter == "(" {
            depth[depth.count - 1] += 1
        } else if !depth.isEmpty && letter == ")" {
            depth[depth.count - 1] -= 1
            if depth.last == 0 { depth.removeLast(); inText = true }
        }
        i += 1
    }
    return found.filter { !$0.isEmpty }
}
let sample = #"let a = NSWorkspace.shared; let b = "x \(c ?? "Shared one") y" // "shared two""#
check(quoted(in: sample) == ["x ", "Shared one", " y"], "the checker reads quoted text only")

var texts: [String: [String]] = [:], whole: [String: String] = [:]
for file in (try? files.contentsOfDirectory(atPath: sources))?.filter({ $0.hasSuffix(".swift") }) ?? [] {
    whole[file] = (try? String(contentsOfFile: "\(sources)/\(file)", encoding: .utf8)) ?? ""
    texts[file] = quoted(in: whole[file]!)
}
check(whole.count >= 5 && texts.values.allSatisfy { !$0.isEmpty }, "read the quoted text of \(whole.count) source files")
for (file, found) in texts.sorted(by: { $0.key < $1.key }) {
    check(!found.contains { $0.localizedCaseInsensitiveContains("shared") }, "no text says \"shared\": \(file)")
}
for file in ["Usage.swift", "UsageWidget.swift"] {
    let rest = (whole[file] ?? "shared").replacingOccurrences(of: ".shared", with: "")
    check(!rest.localizedCaseInsensitiveContains("shared") && !rest.localizedCaseInsensitiveContains("allowance")
          && !(texts[file] ?? ["weekly"]).contains { $0.localizedCaseInsensitiveContains("weekly") },
          "no words or comments about a shared or weekly allowance: \(file)")
}
let panel = whole["UsageWidget.swift"] ?? ""
check(panel.contains("caption(state.notice == nil ? Words.title : \"Sky\")") && panel.contains("caption(status.reason ?? \"\")")
      && panel.contains(".help(status.help)") && panel.contains(".help(\"Click to restore. \\(status.summary)\")")
      && panel.contains(".accessibilityLabel(\"Usage widget, minimized. \\(status.summary)\")"),
      "the square, its help, the dot and VoiceOver all use the words checked below")
check(panel.contains("@AppStorage(Launcher.alwaysContinueKey)") && panel.contains("Toggle(Words.keepGoingItem, isOn: $keepsGoing)")
      && panel.contains("Toggle(Words.showItem") && panel.contains("Button(Words.noCodexItem) {}.disabled(true)"),
      "the menu has both switches, and the one for Skydive's pause uses the launcher's setting")
check(panel.contains("Button((path as NSString).abbreviatingWithTildeInPath) {}.disabled(true)")
      && panel.contains("Button(Words.signedByItem(identity)) {}.disabled(true)")
      && panel.contains("Button(model.refused ? Words.unverifiedItem : Words.checkingItem) {}.disabled(true)")
      && panel.contains("Toggle(Words.showItem, isOn: Binding(get: { model.isOn }, set: { model.setOn($0) }))\n                .disabled(model.identity == nil)"),
      "above its switch the menu names the file and its signer, and the switch works only for a program that passed the check")
let signer = CodexIdentity(path: "/x", team: "PRETEND123", signer: "Pretend Signer", hash: "00")
let fullSigner = CodexIdentity(path: "/x", team: "PRETEND123", signer: "Developer ID Application: Pretend Signer (PRETEND123)", hash: "00")
check(Words.signedByItem(signer) == "Signed by Pretend Signer (PRETEND123)"
      && Words.signedByItem(fullSigner) == "Signed by Developer ID Application: Pretend Signer (PRETEND123)",
      "the menu names the signer and the team, once each")
check(Words.unverifiedItem == "This Codex isn't a signed, notarized program" && Words.checkingItem == "Checking Codex…",
      "the menu says in a few words why a Codex can't be switched on")

check(Words.title == "Codex 7-day limit" && Words.showItem == "Show Codex 7-day limit"
      && Words.noCodexItem == "No Codex found" && Words.keepGoingItem == "Keep going past Skydive’s pause",
      "the caption and the menu items read as intended")
let source = "The 7-day limit that your own Codex reports for your ChatGPT account."
check(Words.source == source, "the help says where the figure comes from, and no more")

/// Each state, reached by asking a pretend Codex, with the exact words it must show.
let states: [(name: String, fake: String?, on: Bool, reason: String?, fix: String?)] = [
    ("figures", "plus", true, nil, nil),
    ("no-codex", nil, true, "No Codex found",
     "No Codex command was found on this Mac. Once Codex is installed, right-click and choose Show Codex 7-day limit."),
    ("unverified", "plus.unsigned", true, "Codex isn't verified",
     "The Codex found here isn't a program signed with an Apple Developer ID and notarized by Apple, so it is never run. A Codex that starts through a script, as one installed with npm does, can't be checked. The right-click menu names the file."),
    ("unverified-missing", "missing", true, "Codex isn't verified", nil),
    ("off", "plus", false, "Right-click to turn on",
     "It is switched off, so nothing is run or read. To switch it on, right-click, read the file and signer named there, and choose Show Codex 7-day limit. That allows that program to be run, until it changes."),
    ("stale", "old", true, "No recent reading", "The last reading is too old or doesn't add up, so it isn't shown."),
    ("wont-start", "ends", true, "Codex won't start",
     "Codex didn't start, or ended before answering. Update Codex, then allow the new one from the right-click menu. This one is tried again when you switch this off and on."),
    ("wont-start-not-runnable", "not-runnable", true, "Codex won't start", nil),
    ("not-signed-in", "signed-out", true, "Codex isn't signed in",
     "Codex answered that it isn't signed in. Sign in with “codex login”. It is asked again every 2 minutes."),
    ("not-signed-in-data", "signed-out-data", true, "Codex isn't signed in", nil),
    ("error", "error", true, "Codex gave an error",
     "Codex answered with an error. It is asked again every 2 minutes. If this keeps happening, update Codex."),
    ("no-figure", "short-only", true, "No 7-day figure", "Codex answered, but without one 7-day limit of its own to show."),
    ("no-figure-unnamed", "unnamed", true, "No 7-day figure", nil),
    ("no-figure-other-limit", "other-limit", true, "No 7-day figure", nil),
    ("no-figure-provider", "provider", true, "No 7-day figure", nil),
    ("no-figure-fraction", "fraction", true, "No 7-day figure", nil),
    ("no-figure-bool", "bool", true, "No 7-day figure", nil),
    ("no-answer", "deaf", true, "Codex didn't answer", "Codex didn't answer in time. It is asked again every 2 minutes."),
]
var models: [String: UsageModel] = [:]
@MainActor func words() async {
    for state in states {
        let model = UsageModel(defaults: settings(), find: { state.fake.map { "\(fakes)/\($0)" } }, check: pretend,
                               timeLimit: state.fake == "deaf" ? 1 : 5)
        await model.refresh() // As when the square appears: the file is checked.
        if state.on { model.setOn(true) } // The menu's switch, which does nothing for a file that was refused.
        await model.refresh()
        let status = model.status(at: Date())
        var right = status.reason == state.reason
        if state.name == "figures" {
            right = right && status.help == source && status.summary == "Codex 7-day limit: 36% used"
        } else {
            right = right && status.summary == "Codex 7-day limit unavailable: \(state.reason!)"
            if let fix = state.fix { right = right && status.help == "\(source) \(fix)" }
        }
        check(right, "says exactly the right words: \(state.name)")
        models[state.name] = model
    }
    let reading = UsageModel(defaults: settings(), find: { "\(fakes)/plus" }, check: pretend)
    await reading.refresh()
    reading.setOn(true)
    check(reading.status(at: now).reason == "Reading…" && reading.status(at: now).help == "\(source) Asking Codex now."
          && reading.status(at: now).summary == "Codex 7-day limit unavailable: Reading…", "says exactly the right words: reading")
    models["reading"] = reading

    // Allowed, then changed
    let altered = copy("plus", as: "plus.changed-later")
    let changed = UsageModel(defaults: settings(), find: { altered }, check: pretend)
    await changed.refresh()
    changed.setOn(true)
    change(altered)
    await changed.refresh()
    check(changed.status(at: now) == .changed && changed.status(at: now).reason == "Codex changed"
          && changed.status(at: now).help == "\(source) Codex has changed since you allowed it, so it isn't run. To allow it as it is now, right-click, read the file and signer named there, and choose Show Codex 7-day limit."
          && changed.status(at: now).summary == "Codex 7-day limit unavailable: Codex changed", "says exactly the right words: changed")
    models["changed"] = changed

    // Allowed, but what started was another program
    let impostor = UsageModel(defaults: settings(), find: { "\(fakes)/plus" },
                           check: CodexCheck(file: pretendIdentity, running: { _, _ in false }))
    await impostor.refresh()
    impostor.setOn(true)
    await impostor.refresh()
    check(impostor.status(at: now) == .failed(.swapped) && impostor.status(at: now).reason == "Codex isn't verified"
          && impostor.status(at: now).help == "\(source) The program that started wasn't the Codex you allowed, so it was ended before anything was asked. It is tried again when you switch this off and on."
          && impostor.status(at: now).summary == "Codex 7-day limit unavailable: Codex isn't verified",
          "says exactly the right words: not the allowed program")
    let figures = models["figures"]!, readAt = figures.latest?.readAt ?? .distantPast
    check(figures.status(at: readAt.addingTimeInterval(299)).reason == nil
          && figures.status(at: readAt.addingTimeInterval(301)) == .stale
          && figures.status(at: readAt.addingTimeInterval(301)).reason == "No recent reading",
          "a figure more than 5 minutes old gives way to \"No recent reading\"")

    // Every small line fits the square's 116 points at full size, so none is squeezed or cut.
    let room = WidgetView.side - 2 * WidgetView.inset
    func width(_ text: String, _ size: Double, _ weight: NSFont.Weight) -> Double {
        NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight)]).size().width
    }
    let lines = [Words.title, "Sky"] + Set(states.compactMap(\.reason)) + ["Reading…", "Codex changed"]
    let widest = lines.map { width($0, 10, .medium) }.max() ?? 999
    check(widest <= room && width("Unavailable", 17, .light) <= room,
          "every line fits the square without shrinking (widest \(Int(widest.rounded(.up))) of \(Int(room)) points)")
}
await words()

// MARK: - Placement and pictures

await MainActor.run {
    let main = NSRect(x: 0, y: 0, width: 1512, height: 944), second = NSRect(x: 1512, y: 200, width: 1920, height: 1055)
    let far = NSPoint(x: 9000, y: 9000)
    check(WidgetController.nearest(to: far, in: [main]) == NSPoint(x: 1438, y: 870), "comes back onto the display")
    check(WidgetController.nearest(to: far, in: [main, second]) == NSPoint(x: 3358, y: 1181), "uses the nearest display")
    check(WidgetController.nearest(to: NSPoint(x: 700, y: 400), in: [main, second]) == NSPoint(x: 700, y: 400), "stays where it was put")
    check(WidgetController.nearest(to: far, in: []) == nil, "copes with no display")

    // Pictures, drawn without a window on screen, of the states the pretend Codex gave above.
    NSApplication.shared.setActivationPolicy(.prohibited)
    var drawn = 0
    for dark in [false, true] {
        for (name, from, hovering, small, notice) in [
            ("figures", "figures", false, false, nil), ("pointed-at", "figures", true, false, nil),
            ("minimized", "figures", false, true, nil), ("minimized-unavailable", "wont-start", false, true, nil),
            ("no-codex", "no-codex", false, false, nil), ("off", "off", false, false, nil),
            ("unverified", "unverified", false, false, nil), ("changed", "changed", false, false, nil),
            ("reading", "reading", false, false, nil), ("stale", "stale", false, false, nil),
            ("wont-start", "wont-start", false, false, nil), ("not-signed-in", "not-signed-in", false, false, nil),
            ("error", "error", false, false, nil), ("no-figure", "no-figure", false, false, nil),
            ("no-answer", "no-answer", false, false, nil), ("notice", "figures", false, false, "Opening Skydive…"),
        ] as [(String, String, Bool, Bool, String?)] {
            let state = WidgetState()
            state.arrived = true; state.hovering = hovering; state.minimized = small; state.notice = notice
            let view = NSHostingView(rootView: WidgetView(model: models[from]!, state: state, controller: WidgetController())
                .background(dark ? Color(white: 0.25) : Color(white: 0.85)))
            view.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            view.frame = NSRect(x: 0, y: 0, width: WidgetView.windowSide, height: WidgetView.windowSide)
            let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = view // Never ordered in.
            RunLoop.main.run(until: Date().addingTimeInterval(0.4))
            let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let file = "\(pictures)/\(name)-\(dark ? "dark" : "light").png"
            if (try? bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: file))) != nil { drawn += 1 }
        }
    }
    check(drawn == 32, "drew \(drawn) of 32 pictures")
}
print("\(passes) passed, \(failures) failed, of \(passes + failures).")
print(failures == 0 ? "All passed." : "\(failures) failed.")
exit(failures == 0 ? 0 : 1)
