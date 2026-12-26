// Sky only: hears "Open Sky", "Hey Sky" and "Close Sky", and "Sky, are you
// there?" for when Skydive's voice has stopped.
//
// Sound is cut into bursts that end in half a second of quiet. At each short pause
// in a burst, up to 2.2 seconds of it goes to Apple's speech recognizers on this
// Mac: the burst so far, and what was said since the pause before. So a phrase is
// heard even if someone, or Skydive, speaks right after it. A phrase counts only if
// nothing else was said with it, apart from repeating it or words like "okay".
// "Close Sky" ends a conversation, so it also needs a second opinion (see `Ear`).
// A phrase said during talk that goes on for more than 2.2 seconds without a
// pause is never tried: Sky can't pick words out of continuous speech.
// Sound stays in memory for a few seconds at most, and nothing heard is saved,
// logged or sent.
//
// The recognizers need Apple's English speech model. macOS gets it from Apple the
// first time, if this Mac doesn't have it (see `Ear.prepare`).

import AVFoundation
import CoreAudio
import Speech

/// `resume` is "Sky, are you there?": voice back on in a Skydive that is open.
/// `ask` is the same without Sky's name, which counts only just after voice stopped.
enum Phrase: String { case open, close, resume, ask }

// MARK: - The record

/// For finding out why a phrase was missed, or what Sky did about one. Off
/// unless someone turns it on with
/// `defaults write local.hey-sky.sky diagnose -bool true`. Then
/// ~/Library/Logs/Sky.log gets one line for each sound that was tried: the
/// time, which burst of sound it was from, how long and how loud it was,
/// whether it was a phrase, and whether it was passed on to be acted on. And
/// one line for each thing the launcher did and each message it showed, with
/// any usage figure left out. Never the sound, and never any words that were
/// heard.
enum Record {
    private static let lock = NSLock()

    static func add(_ line: String) {
        #if TESTING // A test copy keeps its own, where the test says, and nowhere else.
        guard let place = ProcessInfo.processInfo.environment["SKY_RECORD"] else { return }
        let file = URL(fileURLWithPath: place)
        #else
        guard UserDefaults.standard.bool(forKey: "diagnose"),
              let folder = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first else { return }
        let file = folder.appendingPathComponent("Logs/Sky.log")
        #endif
        let now = Calendar.current.dateComponents([.hour, .minute, .second, .nanosecond], from: .now)
        let text = String(format: "%02d:%02d:%02d.%d ", now.hour ?? 0, now.minute ?? 0, now.second ?? 0,
                          (now.nanosecond ?? 0) / 100_000_000) + line + "\n"
        lock.withLock { // The listener and the launcher write from different threads.
            if let log = try? FileHandle(forWritingTo: file) {
                _ = try? log.seekToEnd()
                try? log.write(contentsOf: Data(text.utf8))
                try? log.close()
            } else {
                try? Data(text.utf8).write(to: file)
            }
        }
    }
}

// MARK: - Cutting sound into bursts

struct Bursts {
    static let rate = 16_000
    private static let frame = 320 // 20 milliseconds
    private static let before = 20 // frames kept from before the burst
    private static let quietEnd = 25 // frames of quiet that end it
    private static let pause = 8 // frames of quiet that are a short pause inside it
    private static let shortest = 12, longest = 110 // frames

    /// Sound being kept, until it is longer than a phrase could be.
    private struct Take {
        var sound: [Int16]
        var frames = 0
        var isTooLong = false

        mutating func add(_ frame: ArraySlice<Int16>, quiet: Int) {
            frames += 1
            if frames - quiet > longest { isTooLong = true; sound = [] }
            if !isTooLong { sound += frame }
        }
        func ended(quiet: Int) -> [Int16]? { !isTooLong && frames - quiet >= shortest ? sound : nil }
    }

    private var waiting: [Int16] = []
    private var recent: [Int16] = []
    private var quietLevel = 0.0
    private var loud = 0, quiet = 0
    private var burst: Take?
    private var sincePause: Take?
    private var number = 0
    /// Bursts that went on for longer than a phrase could be. From then on only
    /// what follows a short pause in them is tried. Whoever reads this empties it.
    var wentOn: [Int] = []

    /// What a short pause ended: the sounds to try in turn, which are the burst so
    /// far and what followed the pause before, and which burst they are from.
    struct Heard {
        let burst: Int
        let sounds: [[Int16]]
    }

    mutating func add(_ samples: [Int16]) -> [Heard] {
        waiting += samples
        var ended: [Heard] = []
        var at = 0
        while waiting.count - at >= Self.frame {
            if let burst = step(waiting[at..<at + Self.frame]) { ended.append(burst) }
            at += Self.frame
        }
        waiting.removeFirst(at)
        return ended
    }

    private mutating func step(_ frame: ArraySlice<Int16>) -> Heard? {
        let power = frame.reduce(0.0) { $0 + Double($1) * Double($1) } / Double(frame.count)
        let level = 10 * log10(power / 1_073_741_824 + 1e-9) // 0 is as loud as possible.
        // Follows the room: drops to a quieter level at once and rises 2 dB a second,
        // or 10 once a burst is too long, which may be a new noise and not speech.
        quietLevel = max(-80, min(level, quietLevel + (burst?.isTooLong == true ? 0.2 : 0.04)))
        let isLoud = level > max(quietLevel + 10, -68)
        recent += frame
        recent.removeFirst(max(0, recent.count - Self.before * Self.frame))

        if burst == nil {
            loud = isLoud ? loud + 1 : 0
            if loud == 3 {
                burst = Take(sound: recent, frames: loud)
                sincePause = nil
                quiet = 0
                number += 1
            }
            return nil
        }

        let wasTooLong = burst!.isTooLong
        burst!.add(frame, quiet: isLoud ? 0 : quiet + 1)
        if burst!.isTooLong && !wasTooLong { wentOn.append(number) }
        if isLoud && quiet >= Self.pause {
            sincePause = Take(sound: Array(recent.suffix(Self.pause * Self.frame)), frames: 1)
        } else {
            sincePause?.add(frame, quiet: isLoud ? 0 : quiet + 1)
        }
        quiet = isLoud ? 0 : quiet + 1
        if quiet == Self.quietEnd {
            burst = nil
            sincePause = nil
            loud = 0
        }
        guard quiet == Self.pause else { return nil }
        let toTry = [burst, sincePause].compactMap { $0?.ended(quiet: quiet) }
        return toTry.isEmpty ? nil : Heard(burst: number, sounds: toTry)
    }
}

// MARK: - Recognizing a burst

enum Ear {
    private static let locale = Locale(identifier: "en_US")
    private static let format = AVAudioFormat(
        commonFormat: .pcmFormatInt16, sampleRate: Double(Bursts.rate), channels: 1, interleaved: true)!

    /// Two recognizers, because each hears what the other misses.
    private static func recognizers() -> (DictationTranscriber, SpeechTranscriber?) {
        (DictationTranscriber(locale: locale, contentHints: [.shortForm], transcriptionOptions: [],
                              reportingOptions: [], attributeOptions: []),
         SpeechTranscriber.isAvailable
            ? SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [], attributeOptions: [])
            : nil)
    }

    /// True if this Mac already has Apple's English speech model. Only looks.
    static func isReady() async -> Bool {
        func has(_ installed: [Locale]) -> Bool {
            installed.contains { $0.identifier(.bcp47) == locale.identifier(.bcp47) }
        }
        guard has(await DictationTranscriber.installedLocales) else { return false }
        guard SpeechTranscriber.isAvailable else { return true }
        return has(await SpeechTranscriber.installedLocales)
    }

    /// Asks macOS to get Apple's English speech model from Apple, only if this Mac
    /// doesn't have it. Nothing else in Sky downloads anything.
    static func prepare() async throws {
        if await isReady() { return }
        let (first, second) = recognizers()
        let modules: [any SpeechModule] = [first] + (second.map { [$0] } ?? [])
        try await AssetInventory.assetInstallationRequest(supporting: modules)?.downloadAndInstall()
    }

    /// Gives up after `seconds`, so that a recognizer that never answers can't
    /// leave Sky deaf. Recognizing normally takes well under a second.
    static func phrase(in sounds: [[Int16]], within seconds: Double = 8) async -> Phrase? {
        await first(within: seconds) {
            // "Open Sky" and "Close Sky" in any of the sounds come first, so that
            // the other phrases can't take the place of one that was heard before.
            var other: Phrase?
            for sound in sounds where !Task.isCancelled {
                guard let phrase = await phrase(in: sound) else { continue }
                if phrase == .open || phrase == .close { return phrase }
                other = other ?? phrase
            }
            return other
        }
    }

    /// Work that was started and hasn't ended, including work given up on. At
    /// most 3 at a time: if cancelled work never ends, no more is piled on it.
    static let unfinished = Count()
    static let most = 3
    static var isFull: Bool { unfinished.value >= most }

    /// The work's answer. Nil at the time limit, when the work is cancelled, and
    /// at once if 3 are unfinished already.
    static func first<T: Sendable>(within seconds: Double, _ work: @escaping @Sendable () async -> T?) async -> T? {
        guard unfinished.add(1, upTo: most) else { return nil }
        let once = Count()
        return await withCheckedContinuation { (answer: CheckedContinuation<T?, Never>) in
            let working = Task {
                let found = await work()
                unfinished.add(-1)
                if once.add(1) == 1 { answer.resume(returning: found) }
            }
            let limit = Task {
                try? await Task.sleep(for: .seconds(seconds))
                if !Task.isCancelled, once.add(1) == 1 {
                    working.cancel()
                    answer.resume(returning: nil)
                }
            }
            Task {
                await working.value
                limit.cancel()
            }
        }
    }

    final class Count: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        var value: Int { lock.withLock { count } }
        @discardableResult func add(_ change: Int) -> Int { lock.withLock { count += change; return count } }
        /// Adds only if that doesn't pass the limit. Checking and adding are one step.
        func add(_ change: Int, upTo limit: Int) -> Bool {
            lock.withLock {
                guard count + change <= limit else { return false }
                count += change
                return true
            }
        }
    }

    private static func phrase(in burst: [Int16]) async -> Phrase? {
        let (first, second) = recognizers()
        async let one = try? text(of: burst, with: first, results: { try await joined(first.results.map(\.text)) })
        async let two = second == nil ? nil
            : try? text(of: burst, with: second!, results: { try await joined(second!.results.map(\.text)) })
        let heard = (plain(await one ?? ""), plain(await two ?? ""))
        guard let found = decide(heard.0, heard.1) else { return asks(heard.0, heard.1) }
        // Closing ends a conversation, and the first recognizer is told to expect
        // the phrases, which is how "close guy" once became "close sky". So a close
        // needs a second opinion: the second recognizer wrote it too, or the first
        // still writes it when asked again without being told what to expect.
        guard found == .close, !isClose(heard.1) else { return found }
        let again = recognizers().0
        let unprompted = try? await text(of: burst, with: again, hints: false,
                                         results: { try await joined(again.results.map(\.text)) })
        return isClose(plain(unprompted ?? "")) ? .close : nil
    }

    static func isClose(_ heard: String) -> Bool { heard == "close sky" || heard.hasPrefix("close sky ") }

    /// Without words people put around a phrase, and without repeats.
    static func plain(_ heard: String) -> String {
        var words = heard.replacingOccurrences(of: "opensky", with: "open sky").split(separator: " ")
        while words.count > 2, ["okay", "ok", "um", "uh", "so", "please", "now", "yeah"].contains(words[0])
                || words[0] == "hey" && ["open", "close"].contains(words[1]) { words.removeFirst() }
        while words.count > 2, ["please", "now"].contains(words.last!) { words.removeLast() }
        while words.count >= 4, words.prefix(2) == words[2..<4] { words.removeFirst(2) }
        return words.joined(separator: " ")
    }

    /// Either may recognize an opening phrase, unless the other heard a word that
    /// doesn't belong, as in "open the sky". Closing needs the first, which is better
    /// at it, unless the second plainly heard something else, such as "close by",
    /// and then a second opinion (see `phrase(in:)`).
    static func decide(_ first: String, _ second: String) -> Phrase? {
        let opening = ["open sky", "hey sky", "hey skye"]
        if first == "close sky" {
            let other = second.hasPrefix("hey ") || second.hasPrefix("close the") || ["close by", "closed by", "close buy", "close bye"].contains(second)
            return other ? nil : .close
        }
        guard opening.contains(first) || opening.contains(second) else { return nil }
        let heard = [first, second].map { $0.split(separator: " ") }
        let others: Set<Substring> = ["and", "high", "close"]
        if heard.contains(where: { !others.isDisjoint(with: $0) || $0.starts(with: ["open", "the"]) || $0.count > 3 }) { return nil }
        return .open
    }

    /// "Sky, are you there?" and the like. The recognizers aren't told to expect
    /// these, and both must have written one, word for word: a question like this
    /// is close to everyday talk. With Sky's name it is `resume`, and without it
    /// `ask`. Shorter ones were tried and left out. People say "Hello?" to each
    /// other all the time, "Sky, you dare" was taken for "Sky, you there?", and
    /// "You there?" and "Are you there, Sky?" were heard less than half the time.
    static func asks(_ first: String, _ second: String) -> Phrase? {
        func kind(_ heard: String) -> Phrase? {
            let words = heard.replacingOccurrences(of: "skye", with: "sky")
            if ["sky are you there", "sky are you still there"].contains(words) { return .resume }
            return ["are you there", "are you still there", "is someone there", "is anyone there"].contains(words) ? .ask : nil
        }
        let found = kind(first)
        return found == kind(second) ? found : nil
    }

    private static func joined<S: AsyncSequence>(_ parts: S) async throws -> String where S.Element == AttributedString {
        var all = ""
        for try await part in parts { all += String(part.characters) + " " }
        return all.lowercased().filter { $0.isLetter || $0 == " " }.split(separator: " ").joined(separator: " ")
    }

    private static func text(
        of burst: [Int16], with module: any SpeechModule, hints: Bool = true,
        results: @escaping @Sendable () async throws -> String
    ) async throws -> String {
        let quiet = Bursts.rate / 2
        let count = burst.count + 2 * quiet
        // Quiet speech, or a microphone turned down, is made louder.
        let peak = burst.reduce(1.0) { max($0, abs(Double($1))) }, gain = min(40, max(1, 10_000 / peak))
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
        buffer.frameLength = AVAudioFrameCount(count)
        let sound = buffer.int16ChannelData![0]
        sound.update(repeating: 0, count: count)
        for (i, sample) in burst.enumerated() { sound[quiet + i] = Int16(Double(sample) * gain) }

        let analyzer = SpeechAnalyzer(modules: [module])
        if hints {
            let context = AnalysisContext()
            context.contextualStrings = [.general: ["Open Sky", "Close Sky", "Hey Sky"]]
            try await analyzer.setContext(context)
        }
        let (input, feed) = AsyncStream<AnalyzerInput>.makeStream()
        feed.yield(AnalyzerInput(buffer: buffer))
        feed.finish()
        async let answer = results()
        _ = try await analyzer.analyzeSequence(input)
        try await analyzer.finalizeAndFinishThroughEndOfInput()
        return try await answer
    }
}

// MARK: - Noticing a microphone that has stopped

/// A microphone sends sound all the time, even in a silent room. If none has
/// come for 5 seconds, something stopped it without telling Sky. Each look says
/// what to do: open the microphone again, and say so if that hasn't helped by
/// the second look. Once sound is back, it says that too.
struct Silence {
    enum Step: Equatable { case fine, hearsAgain, reopen, reopenAndSay }
    private var looks = 0

    mutating func look(silentFor seconds: TimeInterval) -> Step {
        if seconds < 5 {
            defer { looks = 0 }
            return looks > 1 ? .hearsAgain : .fine
        }
        looks += 1
        return looks == 2 ? .reopenAndSay : .reopen
    }
}

// MARK: - Noticing that Skydive's voice has just stopped

/// "Are you there?" without Sky's name is an everyday sentence. It counts only
/// for 90 seconds after Skydive's voice was seen to go from on to off, and only
/// while Skydive stays open with its voice off. Each look says how voice is
/// now: nil if Skydive isn't running. Voice must have been seen on in the 10
/// seconds before it was seen off. After sleep, nobody knows when it stopped.
struct VoiceStop {
    static let lasts = 90.0
    private var seenOn: Date?
    private var stopped: Date?

    mutating func look(voiceOn: Bool?, at now: Date) {
        if voiceOn != false {
            stopped = nil
        } else if let seenOn, (0...10).contains(now.timeIntervalSince(seenOn)) {
            stopped = now
        }
        seenOn = voiceOn == true ? now : nil
    }

    func isRecent(at now: Date) -> Bool {
        stopped.map { (0..<Self.lasts).contains(now.timeIntervalSince($0)) } ?? false
    }
}

// MARK: - Microphone

/// Prefers the Mac's own microphone. Listening through Bluetooth headphones
/// would lower the quality of what plays in them, all day.
final class Listener: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let queue = DispatchQueue(label: "local.hey-sky.listener")
    private let heard: @MainActor (Phrase) -> Void
    private let cannotHear: @MainActor (Bool) -> Void
    private let recognize: @Sendable ([[Int16]]) async -> Phrase?
    private var session: AVCaptureSession?
    private var bursts = Bursts()
    /// Goes up the moment listening is started or stopped. A phrase acts only if
    /// this still has the number its sound came in under. Starting, stopping and
    /// that check all happen on the main actor, and the check and the action are
    /// one step there, so stopping comes either wholly before a phrase or after it.
    @MainActor private var turn = 0
    private var soundTurn = 0 // On `queue`: the turn that sound arriving now belongs to.
    private var recognizing = false
    private var waiting: [Bursts.Heard] = []
    private var acted: (burst: Int, phrase: Phrase)?
    // Two things can leave Sky unable to hear, and either can end first. On `queue`.
    private var deaf = false // Recognizers have stopped answering.
    private var micSilent = false // The microphone sends nothing, and opening it again hasn't helped.
    private var said = false // What was last passed on: that Sky can't hear.
    @MainActor private var told = false // What `cannotHear` was last told.
    /// True unless listening was stopped on purpose, as for sleep.
    @MainActor private var wanted = false
    // On `queue`: for noticing a microphone that has stopped sending sound.
    private var listening = false
    private var lastSound = Date.distantPast
    private var watch: DispatchSourceTimer?
    private var silence = Silence()
    private var clock: @Sendable () -> Date = { .now }

    /// `cannotHear` is told when recognizers have stopped answering or the
    /// microphone has stopped sending sound, and again once neither is so. The
    /// last argument is for tests.
    init(heard: @escaping @MainActor (Phrase) -> Void, cannotHear: @escaping @MainActor (Bool) -> Void = { _ in },
         recognize: @escaping @Sendable ([[Int16]]) async -> Phrase? = { await Ear.phrase(in: $0) }) {
        self.heard = heard
        self.cannotHear = cannotHear
        self.recognize = recognize
    }

    /// Asks for the microphone the first time. False if it isn't allowed.
    static func allowed() async -> Bool { await AVCaptureDevice.requestAccess(for: .audio) }

    /// Starts again if it is already listening, because the microphone may have changed.
    @MainActor func start() {
        wanted = true
        turn += 1
        // Listening afresh. If it still can't hear, it finds that out and says so again.
        if told {
            told = false
            cannotHear(false)
        }
        let now = turn
        queue.async { [self] in
            forget(now)
            listening = true
            lastSound = clock()
            silence = Silence()
            openMicrophone()
            #if !TESTING // Tests step the watch themselves.
            watchForSilence()
            #endif
        }
    }

    /// For when the microphones changed: starts again, unless it was stopped on purpose.
    @MainActor func restart() {
        if wanted { start() }
    }

    @MainActor func stop() {
        wanted = false
        turn += 1
        let now = turn
        queue.async { [self] in forget(now) }
    }

    /// Runs on `queue`. Drops the microphone and everything heard so far.
    private func forget(_ now: Int) {
        Record.add("listening started or stopped")
        listening = false
        watch?.cancel()
        watch = nil
        session?.stopRunning()
        session = nil
        soundTurn = now
        bursts = Bursts()
        waiting = []
        recognizing = false
        acted = nil
        (deaf, micSilent, said) = (false, false, false)
    }

    /// Runs on `queue`. Sky can't hear while either cause lasts, and hears again
    /// only once both have ended. Like a phrase, this is passed on in order, and
    /// only to the listening it belongs to: not after it was stopped or restarted.
    private func tellIfHearingChanged() {
        let cannot = deaf || micSilent
        guard cannot != said else { return }
        said = cannot
        let began = soundTurn
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                guard self.turn == began else { return }
                self.told = cannot
                self.cannotHear(cannot)
            }
        }
    }

    /// Runs on `queue`. Opens the microphone, in place of one that was open.
    private func openMicrophone() {
        #if TESTING // Tests hand over sound files and never open a microphone.
        opened?()
        #else
        session?.stopRunning()
        session = makeSession()
        session?.startRunning()
        #endif
    }

    /// Looks every 10 seconds, for as long as Sky is listening.
    private func watchForSilence() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 10, repeating: 10, leeway: .seconds(2))
        timer.setEventHandler { [weak self] in self?.lookForSilence() }
        timer.resume()
        watch = timer
    }

    /// Runs on `queue`. Does nothing once listening has stopped, as it does for sleep.
    private func lookForSilence() {
        guard listening else { return }
        let step = silence.look(silentFor: clock().timeIntervalSince(lastSound))
        if step == .reopen || step == .reopenAndSay {
            Record.add("no sound from the microphone: opening it again")
            openMicrophone()
        }
        if step == .reopenAndSay { micSilent = true }
        if step == .hearsAgain { micSilent = false }
        tellIfHearingChanged()
    }

    private func makeSession() -> AVCaptureSession? {
        let builtIn = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone], mediaType: .audio, position: .unspecified
        ).devices.first { $0.transportType == Int32(bitPattern: kAudioDeviceTransportTypeBuiltIn) }
        guard let device = builtIn ?? AVCaptureDevice.default(for: .audio),
              let input = try? AVCaptureDeviceInput(device: device) else { return nil }
        let session = AVCaptureSession(), output = AVCaptureAudioDataOutput()
        output.audioSettings = [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: Bursts.rate, AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false,
        ]
        output.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddInput(input), session.canAddOutput(output) else { return nil }
        session.addInput(input)
        session.addOutput(output)
        return session
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let data = buffer.dataBuffer else { return }
        var samples = [Int16](repeating: 0, count: data.dataLength / 2)
        _ = samples.withUnsafeMutableBytes {
            CMBlockBufferCopyDataBytes(data, atOffset: 0, dataLength: $0.count, destination: $0.baseAddress!)
        }
        take(samples)
    }

    /// Runs on `queue`. While one is being recognized, only the latest 3 others wait.
    private func take(_ samples: [Int16]) {
        lastSound = clock()
        waiting = (waiting + bursts.add(samples)).suffix(3)
        for burst in bursts.wentOn {
            Record.add("burst \(burst): longer than a phrase, so from here only what follows a pause in it is tried")
        }
        bursts.wentOn = []
        if !recognizing { recognizeNext() }
    }

    private func recognizeNext() {
        guard !waiting.isEmpty else { return }
        if Ear.isFull != deaf { // Recognizers that were given up on are still running.
            deaf.toggle()
            Record.add(deaf ? "recognizers aren't answering" : "recognizers answer again")
            tellIfHearingChanged()
        }
        if deaf { return waiting = [] }
        let found = waiting.removeFirst(), began = soundTurn
        recognizing = true
        Task {
            let phrase = await recognize(found.sounds)
            queue.async { [self] in
                // One burst acts once, however often the phrase is repeated in it.
                let isRepeat = phrase != nil && acted?.burst == found.burst && acted?.phrase == phrase
                Record.add("burst \(found.burst): " + found.sounds.map { sound in
                    let peak = sound.reduce(1) { max($0, abs(Int($1))) }
                    return String(format: "%.1f s at %.0f dB", Double(sound.count) / Double(Bursts.rate), 20 * log10(Double(peak) / 32768))
                }.joined(separator: " and ") + ": " + (phrase?.rawValue ?? "no phrase")
                    + (phrase == nil ? "" : began != soundTurn ? ", too late to act"
                        : isRepeat ? ", already passed on for this burst" : ", passed on"))
                guard began == soundTurn else { return } // Listening stopped or started again meanwhile.
                recognizing = false
                recognizeNext()
                guard let phrase, !isRepeat else { return }
                acted = (found.burst, phrase)
                // In the order heard: the main queue runs these one after another.
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { if self.turn == began { self.heard(phrase) } }
                }
                #if TESTING
                handedOver?()
                #endif
            }
        }
    }

    #if TESTING
    /// Called on `queue` once a phrase has been passed to the main actor to act on.
    var handedOver: (@Sendable () -> Void)?
    /// Called on `queue` each time Sky would open the microphone.
    var opened: (@Sendable () -> Void)?

    /// Tests set the time, and look for silence when they choose, as the watch
    /// does every 10 seconds.
    func setClock(_ time: @escaping @Sendable () -> Date) { queue.sync { clock = time } }
    func look() { queue.sync { lookForSilence() } }

    /// Tests put sound files in a folder instead of using a microphone.
    @MainActor func pretend(from folder: URL) {
        start()
        Task {
            let file = folder.appendingPathComponent("say.raw")
            while true {
                let said = (try? Data(contentsOf: file)) ?? Data()
                try? FileManager.default.removeItem(at: file)
                let samples = said.withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
                feed(samples + [Int16](repeating: 0, count: 1600))
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    func feed(_ samples: [Int16]) {
        queue.async { self.take(samples) }
    }
    #endif
}
