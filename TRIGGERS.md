# Hearing "Hey Sky": Voice Control or our own detector?

**Status: comparison, with one real try.** Voice Control heard "Hey Sky" once and ran a notification-only shortcut about 2 seconds later. That shows it can work, not how often. No detector has been built. It covers only hearing the phrase. Starting voice is covered in [DESIGN.md](DESIGN.md), and the Siri route in [README.md](README.md#voice-control-or-vocal-shortcuts).

## Recommendation

**Test Voice Control first,** with as many standard commands as possible turned off and the microphone set to built-in. It needs no speech code and can be tested with a harmless notification. **Build a detector only if Voice Control fails a test below.** It would need less control over the Mac and fit easy setup better, but it is a real software project.

## Comparison

"Apple" means Apple documents it. "Skywake" means another project's code or results, not ours.

| | Voice Control | Our own local detector |
|---|---|---|
| **Runs our shortcut** | Yes, as a custom command (Apple) | Yes, but we would build and maintain the app |
| **Hears the exact phrase** | Accuracy not documented. **1 of 1 on this Mac,** which says nothing about reliability | Adjustable, but must be measured. Skywake: 16 of 24 computer voices it wasn't tuned on |
| **Accidental commands** | **Main weakness.** Most standard commands start on, and any of them can act on the Mac (Apple). Each can be turned off; whether all can is not documented | Can do only what we give it: start, and perhaps stop. False triggers are still possible |
| **Typing what you say** | Dictation mode is the default and types it. Command mode ignores other words (Apple) | Never types |
| **Delay** | Not documented. About 2 seconds, once | Not measured by us |
| **While Skydive is on** | Keeps listening, and hears you and Skydive | Could release the microphone, as Skywake's does. Then it can't hear "Stop Skydive" |
| **Microphone** | Selectable. Automatic picks the one you're most likely to use (Apple), so it could change | Ours to choose and check |
| **Privacy** | Works offline after one download (Apple). The pages read say nothing more about how audio is handled | Can be built to keep audio in memory only. People would have to trust our code |
| **Permissions** | Voice Control for hearing; Shortcuts still needs broad permissions to act | Microphone, plus Accessibility for one small app |
| **Setup** | Several steps, plus turning commands off one by one. Custom commands can be exported and imported (Apple); whether that includes the on/off choices is not documented | One app and two approvals, but only once it is signed and packaged |
| **Battery** | Not documented | Must be measured |
| **Locked screen** | Not documented | Ours to block |
| **Work needed** | None for hearing | Speech engine, tuning, microphone handling, signing, updates, license notices |

Speech engines for a detector have not been chosen. Apple's developer pages could not be read for this comparison, so whether Apple's own frameworks suit a wake phrase is unverified. Skywake uses sherpa-onnx, under Apache 2.0.

## A conflict to settle first

**"Stop listening" pauses Voice Control** (Apple). It is also a natural thing to say to Skydive. If you say it, Voice Control may pause too, and then **"Hey Sky" and "Stop Skydive" could both stop working** until you say "Start listening".

Tests V3a to V3c check this without Skydive, and Stage 7 checks it with Skydive. The successful try didn't test it. If turning that one command off doesn't solve it, voice can't be relied on to end a session: use the Dock.

## Choosing

| Result | Then |
|---|---|
| Voice Control passes everything required in stage 2A | Use it for the first personal version |
| It misses the phrase or triggers by accident | Try the Siri route, or build a detector |
| Standard commands can't be limited enough, or V3c, V4 or V5 fails | Build a detector |
| It works for you, but setup is too long for others | Keep it for yourself; build a detector before sharing |

**What the numbers mean,** at 95% confidence. Hearing 18 of 20 could still be a true rate near 72%. No false trigger in 10 minutes could still be up to 18 an hour; none in 8 hours, about 1 every 3 hours. The short tests can rule a listener out, but only the long one can support daily use.

## If we build a detector

1. Its first version shows a notification and nothing else. It has the Microphone permission only.
2. It faces the same M1 to M5 as Voice Control, plus the 8-hour test.
3. It keeps no audio, writes no transcripts and has no network access. That is checked, not just stated.
4. It pauses when the Mac locks or sleeps, or the chosen microphone disappears.
5. It handles "Stop Skydive", or says plainly that it can't.
6. Battery and memory are measured over a day.
7. It is written independently, with notices for any engine or model it includes.

## Sources

Apple, read December 25, 2026: [customize Voice Control](https://support.apple.com/guide/mac-help/customize-voice-control-mchl9899c8a5/27/mac/27), [commands and modes](https://support.apple.com/guide/mac-help/use-voice-control-commands-mh40719/27/mac/27), [turning it on](https://support.apple.com/guide/mac-help/turn-voice-control-on-or-off-mchl63d14732/27/mac/27). These are the macOS 27 pages; this project targets macOS 26, so check that the options match on screen. Skywake: [PRIOR_ART.md](PRIOR_ART.md).
