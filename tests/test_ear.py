"""Counts how often Sky's listening code gets its phrases right, and checks that it
copes with recognizers that hang, a microphone that stops, and listening being stopped.

    python3 -B tests/test_ear.py          the voices and speeds the rules were adjusted on
    python3 -B tests/test_ear.py fresh    other voices, speeds and sentences
    python3 -B tests/test_ear.py third    other speeds, a noisier room, other near-phrases, ordinary talk,
                                          and phrases spoken over a long sentence (see tests/ear_more.py)

Besides "Open Sky", "Hey Sky" and "Close Sky" it counts "Sky, are you there?" and the like, which get voice back
on in a Skydive that is open, and "Are you there?" without Sky's name, which counts only just after voice stopped.
The listening code only says which it heard. Whether voice had just stopped is the launcher's part
(tests/test_sky_live.py resume), and the rule for that is checked here with a pretend clock.

Uses the Mac's computer voices, silently, through files. No microphone, no sound is
played, and nothing is opened or closed. Takes a few minutes.

Every result is for computer voices in a made-up room. They are clearer than people,
so a good result here is needed but says little about a real voice in a real room.
The floors below only catch the code getting worse. They aren't a claim of quality.
"""
import array, collections, random, subprocess, sys, tempfile, threading, time, wave
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FRESH, THIRD = "fresh" in sys.argv, "third" in sys.argv
VOICES = ["Samantha", "Daniel", "Karen", "Moira", "Rishi", "Tara", "Tessa", "Aman", "Fred", "Kathy", "Ralph", "Junior",
          "Reed (English (US))", "Sandy (English (UK))", "Shelley (English (US))", "Flo (English (UK))",
          "Rocko (English (US))", "Eddy (English (UK))", "Grandma (English (US))", "Grandpa (English (UK))"]
if FRESH: # Not used for adjusting. Most are the same speakers with another accent, so not fully independent.
    VOICES = ["Albert", "Eddy (English (US))", "Flo (English (US))", "Reed (English (UK))", "Rocko (English (UK))",
              "Sandy (English (US))", "Shelley (English (UK))", "Grandma (English (UK))", "Grandpa (English (US))"]
PHRASES = {"Open Sky": "open", "Close Sky": "close", "Hey Sky": "open"}
# Voice back on: "resume" with Sky's name, "ask" without it.
# Three more were tried and failed tests fixed beforehand: "Sky, you dare" was taken for "Sky, you there?" in 2 of 4
# clips of the third set, and "Are you there, Sky?" and "You there?" were heard in 7 and 6 of 27 on the other voices.
THERE = {"Sky, are you there?": "resume", "Sky, are you still there?": "resume",
         "Are you there?": "ask", "Are you still there?": "ask", "Is someone there?": "ask", "Is anyone there?": "ask"}
THERE_REQUIRED = ("Sky, are you there?", "Are you there?") # The two the README names. The others are reported.
THERE_AROUND = ("Sky, are you there?", "Is someone there?")
# How loud the speaker and a steady room noise are. 1 and 0 are perfect.
ROOMS = [("clear", 1, 0), ("quiet voice", 0.08, 8), ("noisy room", 0.5, 250)]
REPLY, TALK = "Alright, closing now. Talk to you later.", "so yeah that was pretty much the whole plan for today"
# What else is heard around the phrase: (said before it, then a pause), (a pause, then said after it).
# "" stands for the phrase itself, and "over" for the phrase spoken while someone else speaks.
AROUND = {
    "then someone speaks 0.35 s later": (None, (REPLY, 0.35)),
    "then someone speaks 0.6 s later": (None, (REPLY, 0.6)),
    "0.3 s after other talk": ((TALK, 0.3), None),
    "after okay": (("okay", 0.15), None),
    "said twice, 0.3 s apart": (None, ("", 0.3)),
}
KNOWN_LIMITS = { # Reported, not required: Sky needs about a quarter second of quiet after the phrase.
    "then someone speaks 0.2 s later": (None, (REPLY, 0.2)),
    "spoken while someone else is speaking": "over",
}
NOT_US = ["Open Skype", "Open the sky", "The open sky was so blue", "Close the door", "Close the skylight", "Open Safari",
          "Hey Siri", "Hey guys", "Open FaceTime", "Oh, open sky mall was closed", "Open sky blue paint please",
          "Those guys are here", "Hey, Skyler", "Clothes dry", "Open this", "Okay, bye", "Close this guy's account", "Hope and sky",
          "We drove under open sky all day, and then we went home to make some dinner before it got dark",
          "I told her to open sky and then close sky, but she was not listening to me at all"]
if FRESH:
    NOT_US = ["Open Spotify", "Open the skylight", "The sky is open", "Close the sky", "Close Slack", "Close Safari", "Hey Scott",
              "Hey Sam", "Open Slack", "Open the car", "Close by", "Oh my sky", "Hey, it's a nice sky", "Open source", "Clear sky",
              "Blue sky", "Close call", "Hey buddy", "The night sky looked amazing from the top of the hill last weekend",
              "Can you open sky news on the television and then close the kitchen window please"]
# Near the newer phrases. Written before anything was recorded. "Hello?" was tried as a phrase and left out.
NEAR_THERE = ["The sky is over there", "Sky's the limit", "Is anyone home", "Why are you there",
              "The sky up there is clear", "Guys, are you there", "Skyler, are you there", "Scott, you there",
              "See you there", "It's scary there", "Sky news is on there", "Are you there yet",
              "What are you doing there", "Who's there", "Put it over there", "Sky, you swear", "Is the sky there",
              "Hello there", "Hello everyone", "Is someone at the door", "Anyone want coffee", "You were there",
              "Are you sure", "I was there"]
PAUSED_THERE = [["I looked at the sky", "are you there"], ["so", "is anyone there yet"],
                ["the sky", "you know", "over there"], ["hello", "this is Sam speaking"],
                ["okay", "are you there on Monday"], ["wait", "who is there"], ["blue sky", "you see it there"],
                ["yes", "I am still there"], ["hang on", "is someone at the door"],
                ["honestly", "the sky there is huge"], ["hello", "how are you"],
                ["you there", "move the car please"]]
if FRESH:
    NEAR_THERE = ["The sky looks nice over there", "Sky is the limit", "Is anybody home", "How are you there",
                  "Up there in the sky", "Kai, are you there", "Guy, you there", "Meet you there", "Is it fair",
                  "Sky, you care", "Are you there tomorrow", "What is over there", "Is someone coming",
                  "Hello world", "Hello again", "Are you their teacher", "Sky high prices there", "Who goes there",
                  "Stay right there", "Is anyone hungry", "You're there already", "Are you okay", "Someone is there",
                  "Hey, are you there"]
    PAUSED_THERE = [["well", "are you there for the weekend"], ["look", "the sky up there"],
                    ["hello", "is that you"], ["I asked", "is anyone there to help"],
                    ["so", "you there and me here"], ["right", "is someone picking you up"],
                    ["anyway", "are you still there on Friday"], ["sky", "that is a nice name"],
                    ["hello", "nice to meet you"], ["no", "nobody was there"]]
# Ordinary talk with pauses in it, as people speak. Each part is followed by 0.3 s of quiet.
PAUSED = [["so what do you think", "open the window", "it's nice outside"], ["I looked up", "the sky was open", "and blue"],
          ["okay", "close the door please"], ["let's close", "this guy is done"], ["he flies", "in the open sky"],
          ["yeah", "that's a close call"], ["hey", "this guy again"], ["can you open", "sky news"], ["please", "open Skype"],
          ["we should close", "the skylight"], ["um", "hope and pray"], ["now", "open source"], ["I said", "high in the sky"],
          ["okay", "those guys"], ["so", "close by"], ["right", "oh my god"]]
WORKERS = 3 # Recognizers at once. More slows the Mac for whoever is using it.
# The fewest right answers allowed, as a share of each group. None for groups that are only reported.
FLOORS = {"clear": 0.85, "quiet voice": 0.85, "noisy room": 0.6, **{name: 0.75 for name in AROUND}, **{name: None for name in KNOWN_LIMITS},
          "rate 135": 0.85, "rate 215": 0.7}
MOST_FALSE = {"not a phrase": 4, "talk with pauses": 3} # Out of 80 each: one more than was measured.
if THIRD: # Out of 80, 80, 250, 60 and 24. Measured: 8 and 9 in two runs, and none in the others.
    MOST_FALSE = {"not a phrase": 11, "talk with pauses": 1, "ordinary short": 1, "ordinary sentence": 1, "ordinary talk, about 25 s": 1}
# Near the newer phrases, out of 96 and 60 (50 in the other two sets). One more than was measured: 6 and 5, none
# on the other voices, 3 and none in the third set. All were "ask", from clips that have "are you there" in them
# after a pause: the sentence itself, which acts only just after Skydive's voice stopped.
NEAR, NEAR_PAUSED = "near “are you there”", "talk with pauses, near “are you there”"
MOST_FALSE |= {NEAR: 4, NEAR_PAUSED: 1} if THIRD else {NEAR: 1, NEAR_PAUSED: 1} if FRESH else {NEAR: 7, NEAR_PAUSED: 6}
MOST_RESUME = {NEAR: 1, NEAR_PAUSED: 1} # A false "resume" needs no such moment. Anywhere else, none is allowed.
OVER = "over a long sentence" # Known limit: talk that goes on for more than 2.2 s without a pause is never tried.


def spoken(folder, voice, text, rate):
    file = folder / f"{abs(hash((voice, text, rate)))}.wav"
    for attempt in range(6): # `say` now and then fails when several run at once.
        if not file.exists():
            mine = folder / f"{threading.get_ident()}-{attempt}.wav" # Whole before any other thread sees it.
            subprocess.run(["say", "-v", voice, "-r", str(rate), "-o", mine, "--data-format=LEI16@16000", text])
            if mine.exists():
                mine.replace(file)
        try:
            with wave.open(str(file)) as sound:
                samples = array.array("h", sound.readframes(sound.getnframes())).tolist()
        except (OSError, EOFError, wave.Error):
            samples = []
        loud = [i for i, s in enumerate(samples) if abs(s) > 200]
        if loud:
            return samples[loud[0]:loud[-1] + 1]
        file.unlink(missing_ok=True)
    raise SystemExit(f"The Mac's voice {voice} gave no sound for {text!r}.")


def clip(folder, number, voice, phrase, rate, gain, noise, around):
    """One second of quiet, what is said, then quiet. Returns the file."""
    said = spoken(folder, voice, phrase, rate)
    sound = [0.0] * 16000
    if around == "over":
        other = spoken(folder, "Samantha", "Hey, what can I help you with today?", 180)
        sound += [s * 0.35 for s in other]
        sound += [0.0] * (16000 + 9000 + len(said) - len(sound)) # A phrase that outlasts the other speaker.
        for i, s in enumerate(said):
            sound[16000 + 9000 + i] += s
    else:
        before, after = around or (None, None)
        if before:
            sound += [s * 0.5 for s in spoken(folder, voice, before[0], 180)] + [0.0] * int(before[1] * 16000)
        sound += said
        if after:
            sound += [0.0] * int(after[1] * 16000)
            sound += said if after[0] == "" else [s * 0.5 for s in spoken(folder, "Samantha", after[0], 180)]
    sound += [0.0] * 12800
    room = random.Random(number)
    file = folder / str(number)
    array.array("h", (int(max(-32768, min(32767, s * gain + room.gauss(0, noise)))) for s in sound)).tofile(open(file, "wb"))
    return str(file)


def over_talk(folder, number, voice, phrase, level, other):
    """The phrase, begun half a second into a long sentence from someone else, who is `level` times as loud."""
    said, talk = spoken(folder, voice, phrase, 170), spoken(folder, other[0], other[1], 180)
    sound = [0.0] * 16000 + [s * level for s in talk] + [0.0] * 12800
    for i, s in enumerate(said):
        sound[16000 + 8000 + i] += s
    room = random.Random(number)
    file = folder / str(number)
    array.array("h", (int(max(-32768, min(32767, s * 0.3 + room.gauss(0, 8)))) for s in sound)).tofile(open(file, "wb"))
    return str(file)


def paused_talk(folder, number, voice, parts):
    sound = [0.0] * 16000
    for text in parts:
        sound += [s * 0.3 for s in spoken(folder, voice, text, 170)] + [0.0] * 4800
    room = random.Random(number)
    file = folder / str(number)
    array.array("h", (int(max(-32768, min(32767, s + room.gauss(0, 8)))) for s in sound + [0.0] * 12800)).tofile(open(file, "wb"))
    return str(file)


problems = []
with tempfile.TemporaryDirectory(prefix="hey-sky-ear-") as folder:
    folder = Path(folder)
    program = folder / "ear"
    built = subprocess.run(["swiftc", "-O", "-D", "TESTING", "-target", "arm64-apple-macos26.0", ROOT / "widget/Listener.swift",
                            ROOT / "tests/ear/main.swift", "-o", program], capture_output=True, text=True)
    print(f"compiler exit {built.returncode}" + (f"\n{built.stderr}" if built.stderr else ", no warnings"))
    if built.returncode:
        sys.exit(1)

    # (wanted, group, what was said, how to make the file)
    jobs = []
    if THIRD:
        import ear_more as more
        for voice in more.ALL:
            for phrase, want in PHRASES.items():
                for rate in (135, 215):
                    jobs.append((want, f"{phrase}, rate {rate}", f"{phrase} [{voice}]",
                                 lambda n, v=voice, p=phrase, r=rate: clip(folder, n, v, p, r, 0.3, 30, None)))
        for voice in more.OVER_VOICES:
            for phrase in ("Open Sky", "Close Sky"):
                for level, louder in ((0.2, 14), (0.35, 9), (0.6, 4)):
                    jobs.append((PHRASES[phrase], f"{phrase}, {OVER}, {louder} dB louder than it", f"{phrase} [{voice}]",
                                 lambda n, v=voice, p=phrase, l=level: over_talk(folder, n, v, p, l, more.OTHER)))
        for i, text in enumerate(more.NEAR):
            for j in range(4):
                voice = more.ALL[(i * 7 + j * 5 + 2) % len(more.ALL)]
                jobs.append(("", "not a phrase", f"{text} [{voice}]", lambda n, v=voice, t=text: clip(folder, n, v, t, 165, 0.6, 4, None)))
        for i, parts in enumerate(more.PAUSED3):
            for j in range(5):
                voice = more.ALL[(i * 5 + j * 3 + 1) % len(more.ALL)]
                jobs.append(("", "talk with pauses", f"{' / '.join(parts)} [{voice}]", lambda n, v=voice, p=parts: paused_talk(folder, n, v, p)))
        for i, text in enumerate(more.SHORT):
            for j in range(2):
                voice = more.ALL[(i * 11 + j * 13) % len(more.ALL)]
                jobs.append(("", "ordinary short", f"{text} [{voice}]",
                             lambda n, v=voice, t=text, r=(160, 200)[j]: clip(folder, n, v, t, r, 0.5, 6, None)))
        for i, text in enumerate(more.LONG):
            for j in range(3):
                voice = more.ALL[(i * 7 + j * 9 + 4) % len(more.ALL)]
                jobs.append(("", "ordinary sentence", f"{text[:40]}… [{voice}]", lambda n, v=voice, t=text: clip(folder, n, v, t, 185, 0.5, 6, None)))
        for i, text in enumerate(more.TALK):
            for j in range(6):
                voice = more.ALL[(i * 4 + j * 5) % len(more.ALL)]
                jobs.append(("", "ordinary talk, about 25 s", f"talk {i + 1} [{voice}]",
                             lambda n, v=voice, t=text: clip(folder, n, v, t.replace("\n", " "), 175, 0.5, 6, None)))
    for i, voice in enumerate([] if THIRD else VOICES):
        rate = (150, 190)[(i + FRESH) % 2]
        for phrase, want in PHRASES.items():
            for room, gain, noise in ROOMS:
                jobs.append((want, f"{phrase}, {room}", f"{phrase} [{voice}]",
                             lambda n, v=voice, p=phrase, r=rate, g=gain, z=noise: clip(folder, n, v, p, r, g, z, None)))
    for voice in [] if THIRD else VOICES[:8]:
        for phrase in ("Open Sky", "Close Sky"):
            for name, around in {**AROUND, **KNOWN_LIMITS}.items():
                jobs.append((PHRASES[phrase], f"{phrase}, {name}", f"{phrase} [{voice}]",
                             lambda n, v=voice, p=phrase, a=around: clip(folder, n, v, p, 170, 0.3, 8, a)))
    for i, text in enumerate([] if THIRD else NOT_US):
        for j in range(4):
            voice = VOICES[(i * 3 + j * 5) % len(VOICES)]
            jobs.append(("", "not a phrase", f"{text} [{voice}]", lambda n, v=voice, t=text: clip(folder, n, v, t, 175, 1, 0, None)))
    for i, parts in enumerate([] if THIRD else PAUSED):
        for j in range(5):
            voice = VOICES[(i * 3 + j) % len(VOICES)]
            jobs.append(("", "talk with pauses", f"{' / '.join(parts)} [{voice}]", lambda n, v=voice, p=parts: paused_talk(folder, n, v, p)))

    # The newer phrases come after everything else, so that every older clip keeps its number, and so its room noise.
    if THIRD:
        for voice in more.ALL:
            for phrase, want in THERE.items():
                for rate in (135, 215):
                    jobs.append((want, f"{phrase}, rate {rate}", f"{phrase} [{voice}]",
                                 lambda n, v=voice, p=phrase, r=rate: clip(folder, n, v, p, r, 0.3, 30, None)))
        NEAR_THERE, PAUSED_THERE = more.NEAR_THERE, more.PAUSED_THERE
        voices, step, near = more.ALL, 7, lambda n, v, t: clip(folder, n, v, t, 165, 0.6, 4, None)
    else:
        for i, voice in enumerate(VOICES):
            rate = (150, 190)[(i + FRESH) % 2]
            for phrase, want in THERE.items():
                for room, gain, noise in ROOMS:
                    jobs.append((want, f"{phrase}, {room}", f"{phrase} [{voice}]",
                                 lambda n, v=voice, p=phrase, r=rate, g=gain, z=noise: clip(folder, n, v, p, r, g, z, None)))
        for voice in VOICES[:8]:
            for phrase in THERE_AROUND:
                for name, around in {**AROUND, **KNOWN_LIMITS}.items():
                    jobs.append((THERE[phrase], f"{phrase}, {name}", f"{phrase} [{voice}]",
                                 lambda n, v=voice, p=phrase, a=around: clip(folder, n, v, p, 170, 0.3, 8, a)))
        voices, step, near = VOICES, 3, lambda n, v, t: clip(folder, n, v, t, 175, 1, 0, None)
    for i, text in enumerate(NEAR_THERE):
        for j in range(4):
            voice = voices[(i * step + j * 5 + step // 2) % len(voices)]
            jobs.append(("", NEAR, f"{text} [{voice}]", lambda n, v=voice, t=text: near(n, v, t)))
    for i, parts in enumerate(PAUSED_THERE):
        for j in range(4, 9):
            voice = voices[(i * step + j * 5 + step // 2) % len(voices)]
            jobs.append(("", NEAR_PAUSED, f"{' / '.join(parts)} [{voice}]", lambda n, v=voice, p=parts: paused_talk(folder, n, v, p)))

    def listen(program, numbered, limit=120):
        """Hands each clip to one copy of the program. Returns its answers, and how it ended:
        0 only if it answered every clip in time and then ended well."""
        ear = subprocess.Popen([program], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
        results = []
        for i, (want, group, said, make) in numbered:
            file = make(i)
            hung = threading.Timer(limit, ear.kill) # An answer that never comes must not hang the test.
            hung.start()
            try:
                ear.stdin.write(file + "\n")
                ear.stdin.flush()
                answer = ear.stdout.readline().rstrip("\n").split(" ", 1)
            except OSError:
                answer = []
            hung.cancel()
            if len(answer) < 2: # It ended, or was stopped, without answering.
                break
            results.append((want, group, said, answer[1]))
        try:
            ear.stdin.close()
            code = ear.wait(timeout=30)
        except (OSError, subprocess.TimeoutExpired):
            ear.kill()
            code = ear.wait()
        return results, code if len(results) == len(numbered) or code else "ended early"

    began = time.time()
    with ThreadPoolExecutor(WORKERS) as pool:
        parts = list(pool.map(lambda n: listen(program, list(enumerate(jobs))[n::WORKERS]), range(WORKERS)))
    results = [r for part, _ in parts for r in part]
    ends = [code for _, code in parts]
    print(f"PROGRAMS: {WORKERS} at a time answered {len(results)} of {len(jobs)} clips and ended with {ends}"
          + ("" if ends == [0] * WORKERS and len(results) == len(jobs) else "   FAILED"))
    if ends != [0] * WORKERS or len(results) != len(jobs):
        problems.append("a listening program failed or didn't answer every clip")

    # Right means the phrase that was said was heard, and no other. Hearing it twice in one stretch of sound is
    # fine: it acts once. So is "ask" beside "resume", which asks for the same thing with less weight.
    right, total, nameless, asks, resumes = (collections.Counter() for _ in range(5))
    for want, group, said, heard in results:
        total[group] += 1
        acted = set(heard.split(","))
        ok = want in acted and acted <= {want, "ask" if want == "resume" else want}
        right[group] += ok
        asks[group] += want == "" and acted == {"ask"}
        resumes[group] += want == "" and "resume" in acted
        if want == "resume" and acted == {"ask"}: # Heard, but as if Sky's name hadn't been said.
            nameless[group] += 1
            print(f"  ONLY WITHOUT THE NAME: {said}, {group}")
        elif not ok and heard: # These acted when they shouldn't have.
            print(f"  {'FALSE TRIGGER' if want == '' else 'WRONG PHRASE'} ({heard}): {said}, {group}")
        elif not ok and OVER not in group and "someone else" not in group:
            print(f"  MISSED: {said}, {group}")

    def floor(group):
        """The share of a group that must be right, or None if it is a known limit. Then whether it is only reported."""
        kind = next(k for k in FLOORS if group.endswith(", " + k))
        phrase = group[:-len(kind) - 2]
        if phrase not in THERE:
            return FLOORS[kind], (FRESH or THIRD) and phrase == "Hey Sky" # Heard less well than "Open Sky".
        # The newer phrases are heard less well too: measured 17, 17 and 12 of 20, so the floors are a tenth lower.
        # With Sky's name, the comma is a pause, so straight after other talk the name is cut off: 3 of 8.
        known = FLOORS[kind] is None or THERE[phrase] == "resume" and kind == "0.3 s after other talk"
        return None if known else FLOORS[kind] - 0.1, FRESH or THIRD or phrase not in THERE_REQUIRED
    which = "third set" if THIRD else "fresh voices" if FRESH else "adjusted-on voices"
    print(f"\nHEARD, of the times a phrase was said ({which}, {time.time() - began:.0f} s):")
    for group in sorted(g for g in total if total[g] and g not in MOST_FALSE):
        least, only_said = (None, False) if OVER in group else floor(group)
        low = least is not None and right[group] < least * total[group]
        print(f"  {right[group]:3} of {total[group]:<3} {group}" + ("" if least is not None else "   (known limit, not required)")
              + (f"   and {nameless[group]} only without the name" if nameless[group] else "")
              + ("   BELOW FLOOR" if low else "") + ("   (not required)" if only_said and least is not None else ""))
        if low and not only_said:
            problems.append(group)
    print("FALSE TRIGGERS, of the times no phrase was said:")
    for group, most in MOST_FALSE.items():
        wrong = total[group] - right[group]
        too_many = wrong > most or resumes[group] > MOST_RESUME.get(group, 0)
        print(f"  {wrong:3} of {total[group]:<3} {group}" + (f", {asks[group]} of them only “ask”" if asks[group] else "")
              + (f", {resumes[group]} of them “resume”" if resumes[group] else "") + ("   TOO MANY" if too_many else ""))
        if too_many:
            problems.append(group)

    # The listener around the recognizers, with pretend recognizers where it says so.
    def ask(line, program=program, limit=60):
        """The program's answer, and how it ended: 0, another exit status, or "no answer in time"."""
        try:
            done = subprocess.run([program], input=line + "\n", capture_output=True, text=True, timeout=limit)
        except subprocess.TimeoutExpired:
            return "", f"no answer in {limit} s"
        return done.stdout.strip(), done.returncode

    def passes(wanted, answer, ended):
        """The answer counts only from a program that ended well. Its words are looked at after that, never instead."""
        return ended == 0 and wanted(answer)

    files = {name: clip(folder, 9000 + i, "Samantha", text, 175, 1, 0, None)
             for i, (name, text) in enumerate({"open": "Open Sky", "close": "Close Sky", "long": " ".join(NOT_US * 3)}.items())}
    files["twice"] = clip(folder, 9100, "Samantha", "Open Sky", 175, 1, 0, AROUND["said twice, 0.3 s apart"])
    files["resume"] = clip(folder, 9101, "Samantha", "Sky, are you there?", 175, 1, 0, None)
    files["ask"] = clip(folder, 9102, "Samantha", "Are you there?", 175, 1, 0, None)

    def stopped_early(answer): # Giving up must end the recognizer much sooner than it would end by itself.
        words = answer.split()
        return len(words) == 6 and words[2] == "gave-up" and float(words[1]) > 1 and float(words[3]) < float(words[1]) / 3 and words[5] == "0"

    SILENCE = ("fine reopen reopenAndSay reopen hearsAgain fine reopen fine fine reopen | mic-opened,open,mic-opened,close,"
               "mic-opened,mic-opened,cannot-hear,mic-opened,open,hears-again,mic-opened,mic-opened")
    BOTH = ("mic-opened,open,cannot-hear,mic-opened,mic-opened,hears-again,close,mic-opened,mic-opened,cannot-hear,hears-again,open,"
            "cannot-hear,mic-opened,mic-opened,mic-opened,hears-again,close,mic-opened,mic-opened,cannot-hear,hears-again,mic-opened,mic-opened")
    print("LISTENER:")
    for name, line, wanted in [
        ("acts on each phrase, in order", f"live {files['open']} {files['close']}", lambda a: a == "open,close"),
        ("a phrase said twice in one stretch of sound acts once", f"live {files['twice']}", lambda a: a == "open"),
        ("the newer phrases are passed on by name, in order", f"live {files['resume']} {files['ask']} {files['close']}",
         lambda a: a == "resume,ask,close"),
        # A pretend clock. The app looks at Skydive's voice every 2 seconds; that timer, and how it sees voice, aren't covered here.
        ("“Are you there?” counts only for 90 s after voice was seen to stop, with Skydive still open", "gate",
         lambda a: a == "no no no yes yes no yes no no no no yes no"),
        ("sound from before listening restarted doesn't act", f"live {files['open']} {files['close']} restart", lambda a: a == ""),
        ("stopping before the recognizer answers, or before the phrase acts, wins; two phrases act in order",
         f"order {files['open']}", lambda a: a == "stop-first:nothing stop-after-handover:nothing two-in-order:open,close"),
        ("a recognizer that never answers is given up on, and cancelled", "stuck", lambda a: a.endswith("unfinished 0") and "!" not in a),
        ("at most 3 unfinished at once; says it can't hear; hears again once they end", f"full {files['open']}",
         lambda a: "answered 0 of 10" in a and "unfinished 3 of at most 3" in a and "next refused in 0.0" in a
         and "while stuck: cannot-hear," in a and a.endswith("after release: unfinished 0, then: cannot-hear,hears-again,acted")),
        ("work that never ends stays at 3 and is refused at once", "never", lambda a: a.startswith("unfinished 3 of at most 3, next refused in 0.0")),
        ("giving up stops Apple's recognizer long before it would finish", f"cancel {files['long']}", stopped_early),
        # The next two use a pretend microphone, clock and recognizer. They don't cover the real
        # microphone, or the timer that looks every 10 seconds.
        ("a microphone that stops is opened again, said at the second look, and unsaid when sound is back",
         f"silence {files['open']}", lambda a: a == SILENCE),
        ("it can't hear until both the microphone and the recognizers are back; a change on its way when listening stops is dropped",
         f"both {files['open']}", lambda a: a == BOTH),
    ]:
        answer, ended = ask(line)
        ok = passes(wanted, answer, ended)
        print(f"  {'PASS' if ok else 'FAIL'}  {name}: {answer}" + ("" if ended == 0 else f"   [program ended with: {ended}]"))
        if not ok:
            problems.append(name)

    # The checks above trust how a program ended. These hand them programs that
    # give the right answer and then fail, or never answer, to see that they are caught.
    def pretend(name, script):
        file = folder / name
        file.write_text("#!/bin/sh\n" + script + "\n")
        file.chmod(0o755)
        return file

    one = [(0, ("open", "", "", lambda n: "a clip"))]
    whole = lambda a: a == "open,close" # As the checks above compare: the whole answer,
    prefix = lambda a: a.startswith("unfinished 3 of at most 3, next refused in 0.0") # or how it starts.
    fails = pretend("fails", "read line; echo open,close; exit 3")
    fails_prefix = pretend("fails-prefix", "read line; echo 'unfinished 3 of at most 3, next refused in 0.000 s'; exit 3")
    hangs = pretend("hangs", "read line; echo open,close; sleep 5")
    good = pretend("good", "read line; echo open,close")
    print("RUNNER:")
    for name, caught, shown in [
        ("the right answer from a program that ends well passes", passes(whole, *(end := ask("live", good))), end),
        ("the right answer from a program that then fails doesn't pass", not passes(whole, *(end := ask("live", fails))) and end[1] == 3, end),
        ("nor does it where only the start of the answer is compared",
         not passes(prefix, *(end := ask("never", fails_prefix))) and prefix(end[0]) and end[1] == 3, end),
        ("a program that doesn't end in time is given up on, and doesn't pass",
         not passes(whole, *(end := ask("live", hangs, limit=1))) and end[1] != 0, end),
        ("a listening program that answers and then fails is reported",
         (end := listen(pretend("fails-late", "read line; echo 1 open; exit 3"), one))[1] == 3 and len(end[0]) == 1, f"ended with {end[1]}"),
        ("a listening program that stops answering is stopped and reported",
         (end := listen(pretend("hangs-late", "read line; sleep 5"), one, limit=1))[1] != 0 and not end[0], f"ended with {end[1]}"),
        ("a listening program that ends early without failing is reported",
         (end := listen(pretend("ends-early", "exit 0"), one))[1] == "ended early", f"{end[1]}"),
    ]:
        print(f"  {'PASS' if caught else 'FAIL'}  {name}: {shown}")
        if not caught:
            problems.append(name)

print("\nAll within the floors." if not problems else f"\nFAILED: {problems}")
sys.exit(1 if problems else 0)
