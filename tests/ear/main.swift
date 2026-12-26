// For test_ear.py. Runs sound files through Sky's own listening code. Nothing is
// played, no microphone is used, and nothing is opened or closed.
//
// Reads one line at a time and answers each with one line:
//     <path>           a file of one continuous stretch of sound. Answers with the
//                      number of pauses tried, then the phrases heard
//     live <path>...   the same files through the whole listener, as the app uses
//                      it. "restart" among them stops and starts listening at once.
//                      Answers with the phrases acted on
//     stuck            a recognizer that never answers, three times. Answers with
//                      how long each took to give up, and how many are unfinished
//     full <path>      ten recognizers at once that ignore being cancelled until
//                      released. Answers with how many were let in, how long a
//                      refused one took, what the listener said, and what happened
//                      once they were released
//     never            recognizers that never end at all
//     order <path>     a recognizer held back until told. Answers with what acted
//                      when listening stopped first, when it stopped after a phrase
//                      was handed over but before it acted, and when two phrases
//                      were handed over one after the other
//     silence <path>   a microphone that stops sending sound, with a pretend clock, a
//                      pretend recognizer and no sound device. Answers with what the
//                      watch decides for a list of silences, then everything the
//                      listener did, in order
//     both <path>      the microphone stops and the recognizers hang, overlapping, in
//                      both orders. Then a change of hearing that is on its way when
//                      listening stops. Answers with everything the listener did
//     gate             the rule for "Are you there?" without Sky's name, with a pretend
//                      clock. Answers with whether it would count at each moment asked
//     cancel <path>    recognizes a long file to the end, then gives up on it at
//                      once. Answers with the seconds each took, the second until
//                      Apple's recognizer had really stopped
import Foundation

func samples(_ path: String) throws -> [Int16] {
    try Data(contentsOf: URL(fileURLWithPath: path)).withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
}

final class Acted: @unchecked Sendable {
    private let lock = NSLock()
    private var all: [String] = []
    func add(_ phrase: Phrase) { note(phrase.rawValue) }
    func note(_ word: String) { lock.withLock { all.append(word) } }
    var list: String { lock.withLock { all.joined(separator: ",") } }
    var count: Int { lock.withLock { all.count } }
    private var taken = 0
    /// Counts calls: 0 the first time.
    func take() -> Int { lock.withLock { defer { taken += 1 }; return taken } }
    func reset() { lock.withLock { taken = 0; all = [] } }
}

/// Waits, without letting go of the main actor, until a phrase has been handed over.
func arrived(_ passed: DispatchSemaphore) -> Bool { passed.wait(timeout: .now() + 5) == .success }

/// A clock that moves only when a test moves it.
final class Time: @unchecked Sendable {
    private let lock = NSLock()
    private var at = Date(timeIntervalSince1970: 0)
    var now: Date { lock.withLock { at } }
    func pass(_ seconds: Double) { lock.withLock { at += seconds } }
}

/// Holds a pretend recognizer back until it is opened.
final class Gate: @unchecked Sendable {
    private let lock = NSLock()
    private var isOpen = false
    func open() { lock.withLock { isOpen = true } }
    func close() { lock.withLock { isOpen = false } }
    func wait() async {
        while !lock.withLock({ isOpen }) { try? await Task.sleep(for: .milliseconds(10)) }
    }
}

while let line = readLine() {
    let words = line.split(separator: " ").map(String.init)
    switch words.first {
    case "live":
        let acted = Acted()
        let listener = Listener { acted.add($0) }
        listener.start()
        for word in words.dropFirst() {
            if word == "restart" {
                listener.stop()
                listener.start()
            } else {
                listener.feed(try samples(word))
            }
        }
        try await Task.sleep(for: .seconds(4))
        print(acted.list)
    case "stuck":
        var times: [String] = []
        for _ in 0..<3 {
            let began = Date()
            let found: Int? = await Ear.first(within: 0.3) {
                while !Task.isCancelled { try? await Task.sleep(for: .seconds(60)) }
                return nil
            }
            times.append(String(format: "%.2f", Date().timeIntervalSince(began)) + (found == nil ? "" : "!"))
        }
        try await Task.sleep(for: .seconds(0.5))
        print(times.joined(separator: " "), "unfinished", Ear.unfinished.value)
    case "full":
        // Ten at once, held back by a gate, and deaf to being cancelled.
        let gate = Gate(), began = Date()
        let answers = await withTaskGroup(of: Bool.self) { group in
            for _ in 0..<10 {
                group.addTask {
                    let found: Int? = await Ear.first(within: 0.5) { await gate.wait(); return 1 }
                    return found != nil
                }
            }
            var all: [Bool] = []
            for await answer in group { all.append(answer) }
            return all
        }
        let took = Date().timeIntervalSince(began), stuck = Ear.unfinished.value
        let refusedAt = Date()
        let late: Int? = await Ear.first(within: 0.5) { 1 }
        let lateTook = Date().timeIntervalSince(refusedAt)
        // The listener says so, and hears again once the stuck work has really ended.
        let told = Acted()
        let listener = Listener(heard: { _ in told.note("acted") }, cannotHear: { told.note($0 ? "cannot-hear" : "hears-again") })
        listener.start()
        listener.feed(try samples(words[1]))
        try await Task.sleep(for: .seconds(1))
        let whileStuck = told.list
        gate.open()
        while Ear.unfinished.value > 0 && Date().timeIntervalSince(began) < 10 { try await Task.sleep(for: .milliseconds(10)) }
        let after = Ear.unfinished.value
        listener.feed(try samples(words[1]))
        try await Task.sleep(for: .seconds(3))
        print("answered \(answers.filter { $0 }.count) of 10 in \(String(format: "%.2f", took)) s, unfinished \(stuck) of at most \(Ear.most),",
              "next \(late == nil ? "refused" : "let-in") in \(String(format: "%.3f", lateTook)) s, while stuck: \(whileStuck),",
              "after release: unfinished \(after), then: \(told.list)")
    case "never":
        // Work that never ends at all. Kept apart: nothing can free these.
        for _ in 0..<5 {
            let _: Int? = await Ear.first(within: 0.2) {
                await withCheckedContinuation { (_: CheckedContinuation<Void, Never>) in }
                return 1
            }
        }
        let began = Date()
        let late: Int? = await Ear.first(within: 0.2) { 1 }
        print("unfinished \(Ear.unfinished.value) of at most \(Ear.most), next \(late == nil ? "refused" : "let-in") in \(String(format: "%.3f", Date().timeIntervalSince(began))) s")
    case "order":
        // A pretend recognizer answers only when its gate is opened. `handedOver`
        // says when a phrase has been passed to the main actor, which this code
        // is holding, so the phrase can't act until this code lets go.
        let acted = Acted(), gate = Gate(), passed = DispatchSemaphore(value: 0)
        let phrases = Acted()
        let listener = Listener(heard: { acted.add($0) }, recognize: { _ in
            await gate.wait()
            return phrases.take() == 0 ? .open : .close
        })
        listener.handedOver = { passed.signal() }
        var results: [String] = []
        func result(_ name: String) { results.append("\(name):\(acted.list.isEmpty ? "nothing" : acted.list)") }
        let open = try samples(words[1])
        // 1. Listening stops while the recognizer is still working.
        listener.start(); listener.feed(open)
        try await Task.sleep(for: .seconds(1))
        listener.stop(); gate.open()
        try await Task.sleep(for: .seconds(1))
        result("stop-first")
        // 2. The answer has been handed over, and listening stops before it can act.
        gate.close(); listener.start(); listener.feed(open)
        try await Task.sleep(for: .seconds(1))
        gate.open()
        let reached = arrived(passed)
        listener.stop()
        try await Task.sleep(for: .seconds(1))
        result(reached ? "stop-after-handover" : "HANDOVER-NOT-REACHED")
        // 3. Two phrases are handed over one after the other while the main actor
        //    is held, then both act. They must act in the order heard.
        gate.close(); listener.start(); phrases.reset()
        listener.feed(open); listener.feed(open)
        gate.open()
        let both = arrived(passed) && arrived(passed)
        try await Task.sleep(for: .seconds(1))
        listener.stop()
        result(both ? "two-in-order" : "HANDOVER-NOT-REACHED")
        print(results.joined(separator: " "))
    case "silence":
        // The watch by itself: what it decides for each silence, in seconds, looked at in turn.
        var watch = Silence()
        let steps = [0.0, 6, 6, 6, 0, 0, 6, 0, 4.9, 5].map { "\(watch.look(silentFor: $0))" }.joined(separator: " ")
        // The listener around it. Time passes only when this says so, and the
        // microphone is pretend: "mic-opened" is each time Sky would open one.
        let time = Time(), did = Acted(), turns = Acted()
        let listener = Listener(heard: { did.add($0) }, cannotHear: { did.note($0 ? "cannot-hear" : "hears-again") },
                                recognize: { _ in turns.take() == 1 ? .close : .open })
        listener.opened = { did.note("mic-opened") }
        listener.setClock { time.now }
        let sound = try samples(words[1])
        var expected = 0, late = false
        /// Waits for `more` things to have happened, or for a quarter second if nothing should.
        func after(_ more: Int, _ act: () -> Void) async throws {
            act()
            expected += more
            let began = Date()
            while did.count < expected && Date().timeIntervalSince(began) < 5 { try await Task.sleep(for: .milliseconds(5)) }
            if more == 0 { try await Task.sleep(for: .milliseconds(250)) }
            if did.count != expected { late = true }
        }
        func look(after seconds: Double) { time.pass(seconds); listener.look() }
        try await after(1) { listener.start() }           // mic-opened
        try await after(1) { listener.feed(sound) }       // open
        try await after(0) { look(after: 4) }             // 4 s of silence is nothing yet
        try await after(1) { look(after: 8) }             // 12 s: mic-opened, and nothing said
        try await after(1) { listener.feed(sound) }       // close: that reopening helped
        try await after(0) { look(after: 1) }
        try await after(1) { look(after: 10) }            // silent again: mic-opened
        try await after(2) { look(after: 10) }            // still silent: mic-opened, cannot-hear
        try await after(1) { look(after: 10) }            // mic-opened, and not said twice
        try await after(1) { listener.feed(sound) }       // open: sound is back
        try await after(1) { look(after: 1) }             // hears-again
        try await after(0) { listener.stop(); look(after: 600) } // stopped, as for sleep: the microphone stays closed
        try await after(1) { listener.start() }           // mic-opened
        try await after(0) { look(after: 3) }
        try await after(1) { look(after: 10) }            // counts afresh: mic-opened, nothing said
        print(steps, "|", did.list, late ? "| NOT-AS-TIMED" : "")
    case "both":
        // As "silence", with recognizers that hang until a gate is opened.
        let time = Time(), did = Acted(), turns = Acted(), gate = Gate()
        let listener = Listener(heard: { did.add($0) }, cannotHear: { did.note($0 ? "cannot-hear" : "hears-again") },
                                recognize: { _ in turns.take() % 2 == 0 ? .open : .close })
        listener.opened = { did.note("mic-opened") }
        listener.setClock { time.now }
        let sound = try samples(words[1])
        var expected = 0, late = false
        func after(_ more: Int, _ act: () -> Void) async throws {
            act()
            expected += more
            let began = Date()
            while did.count < expected && Date().timeIntervalSince(began) < 5 { try await Task.sleep(for: .milliseconds(5)) }
            if more == 0 { try await Task.sleep(for: .milliseconds(250)) }
            if did.count != expected { late = true }
        }
        func look(after seconds: Double) { time.pass(seconds); listener.look() }
        /// Three recognizers that were given up on and haven't ended: the most there can be.
        func hang() async {
            gate.close()
            for _ in 0..<Ear.most { let _: Int? = await Ear.first(within: 0.05) { await gate.wait(); return 1 } }
        }
        func release() async throws {
            gate.open()
            while Ear.unfinished.value > 0 { try await Task.sleep(for: .milliseconds(5)) }
        }
        try await after(1) { listener.start() }           // mic-opened
        try await after(1) { listener.feed(sound) }       // open
        // 1. The recognizers hang first. Then the microphone stops, and comes back first.
        await hang()
        try await after(1) { listener.feed(sound) }       // cannot-hear
        try await after(1) { look(after: 10) }            // mic-opened
        try await after(1) { look(after: 10) }            // mic-opened: it can't hear for two reasons now, said once
        try await after(0) { listener.feed(sound); look(after: 1) } // The microphone is back. The recognizers aren't.
        try await release()
        try await after(2) { listener.feed(sound) }       // hears-again, close
        // 2. The microphone stops first. The recognizers hang meanwhile, and the microphone comes back first.
        try await after(1) { look(after: 10) }            // mic-opened
        try await after(2) { look(after: 10) }            // mic-opened, cannot-hear
        await hang()
        try await after(0) { listener.feed(sound); look(after: 1) } // Sound again, but nothing can recognize it.
        try await release()
        try await after(2) { listener.feed(sound) }       // hears-again, open
        // 3. The other way round: the recognizers come back while the microphone is still silent.
        await hang()
        try await after(1) { listener.feed(sound) }       // cannot-hear
        try await after(1) { look(after: 10) }            // mic-opened
        try await after(1) { look(after: 10) }            // mic-opened
        try await release()
        try await after(1) { look(after: 10) }            // mic-opened: still silent, so nothing new is said
        try await after(2) { listener.feed(sound); look(after: 1) } // hears-again, close
        // 4. Hearing changes, and listening stops before that is passed on: it is dropped.
        //    Starting again clears what was said before, and finds out afresh.
        try await after(1) { look(after: 10) }            // mic-opened
        try await after(2) { look(after: 10) }            // mic-opened, cannot-hear
        try await after(0) { listener.feed(sound); look(after: 1); listener.stop() }
        try await after(2) { listener.start() }           // hears-again, mic-opened
        try await after(1) { listener.stop(); listener.start(); listener.stop() } // mic-opened, and nothing to clear
        try await after(0) {}
        print(did.list, late ? "| NOT-AS-TIMED" : "")
    case "gate":
        // Time passes only when this says so. Each look is what the app does every 2 seconds.
        var stop = VoiceStop(), now = Date(timeIntervalSince1970: 0), counts: [String] = []
        func look(after seconds: Double, _ voiceOn: Bool?) { now += seconds; stop.look(voiceOn: voiceOn, at: now) }
        func ask(after seconds: Double) { now += seconds; counts.append(stop.isRecent(at: now) ? "yes" : "no") }
        ask(after: 0)                                          // no: nothing seen yet
        look(after: 2, false); ask(after: 0)                   // no: off, and never seen on
        look(after: 2, true); ask(after: 0)                    // no: voice is on
        look(after: 2, false); ask(after: 0)                   // yes: it has just stopped
        look(after: 2, false); ask(after: 87.9)                // yes: 89.9 seconds after, and looking again changed nothing
        ask(after: 0.2)                                        // no: 90.1 seconds after
        look(after: 0, true); look(after: 2, false); ask(after: 30) // yes: it stopped again
        look(after: 0, true); ask(after: 0)                    // no: it is back on
        look(after: 2, false); look(after: 2, nil); ask(after: 0) // no: Skydive quit
        look(after: 2, false); ask(after: 0)                   // no: another Skydive, never seen on
        look(after: 2, true); look(after: 60, false); ask(after: 0) // no: not looked at for a minute, as after sleep
        look(after: 2, true); look(after: 10, false); ask(after: 0) // yes: seen on 10 seconds before
        now -= 5; ask(after: 0)                                // no: the clock went back
        print(counts.joined(separator: " "))
    case "cancel":
        let sound = try samples(words[1])
        _ = await Ear.phrase(in: [sound], within: 120) // The first use also loads the model.
        var began = Date()
        _ = await Ear.phrase(in: [sound], within: 120)
        let whole = Date().timeIntervalSince(began)
        began = Date()
        let found = await Ear.phrase(in: [sound], within: 0.02)
        while Ear.unfinished.value > 0 && Date().timeIntervalSince(began) < 60 { try await Task.sleep(for: .milliseconds(10)) }
        print("whole", String(format: "%.2f", whole), found == nil ? "gave-up" : "answered", String(format: "%.2f", Date().timeIntervalSince(began)),
              "unfinished", Ear.unfinished.value)
    default:
        let all = try samples(line)
        var bursts = Bursts(), heard: [String] = [], count = 0
        for at in stride(from: 0, to: all.count, by: 512) { // The size a microphone sends.
            for found in bursts.add(Array(all[at..<min(at + 512, all.count)])) {
                count += 1
                if let phrase = await Ear.phrase(in: found.sounds) { heard.append(phrase.rawValue) }
            }
        }
        print("\(count) \(heard.joined(separator: ","))")
    }
    fflush(stdout)
}
