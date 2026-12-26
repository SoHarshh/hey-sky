# Provenance

What this project takes from other people's code. Checked on December 25, 2026.

## Copied

| From | To | Changes | Notice |
|---|---|---|---|
| [Skywake](https://github.com/wjayesh/skywake/tree/7c73c6356ee9fb042cd1dddcca5022860e01c47f), revision `7c73c63`, `Sources/SkydiveState.h`: the functions `inputState` and `skydiveMic` | `signals/skydive-signals.mm`, between the COPIED marks | None. Compared with the original and identical | MIT, copyright (c) 2026 casperamy |
| Same revision, `Sources/Activation.hpp`: the one line defining `MicState` | Same place | None | Same |
| Same revision, `LICENSE` | `signals/LICENSE-skywake.txt` | None | This is the notice |

**Nothing else is copied.** The rest of `signals/skydive-signals.mm` was written here.

**Duty:** keep `LICENSE-skywake.txt` and the header comment with that code, including in any built version.

Skywake is itself based on [Hey Skydive](https://github.com/casperamy/hey-skydive), which has the same license and copyright holder.

## Ideas used, code written here

An idea needs no license notice, but it deserves credit.

| Idea from Skywake | Where ours uses it | Evidence in Skywake | Ours |
|---|---|---|---|
| Read and press Skydive's Session menu instead of sending keys | `candidate/` | In its source; live check still listed as needed | Menu read once on this Mac; never pressed |
| Press once, then wait for proof. Never press again | `candidate/start.applescript`, through its record files | Decision logic passes the authors' offline tests | Modeled offline; script never run |
| Treat "couldn't complete" as "may have worked" | `candidate/`, as UNKNOWN | In its source | Never run |
| Recheck the process and item just before pressing | `candidate/start.applescript` | In its source | Never run |

### Added in `candidate-2/`

No code was copied for it. It is our first candidate plus code written here. `simple/` is a cut-down version of the same code, and uses the same ideas except the late-trigger time. It also names Skywake's Skydive identifier, `com.openai.sky.dive`, as a second way to open Skydive if the name fails.

| Idea | Source | Evidence there | Ours |
|---|---|---|---|
| Ignore a trigger that arrives late | Skywake `7c73c63`, `Sources/Activation.hpp`, `eligible`: under 1.5 seconds from hearing the phrase | Passes the authors' offline tests | Measured from the shortcut's start, with longer limits. Never run |
| Recheck the conditions during the whole attempt, not once | Same revision, `Sources/VoiceControl.mm`, `beginWhile` and `advance` | In its source | Checked before each action and while confirming. Never run |
| Require this user's session to be on screen | Same revision, `Sources/Main.mm`, `unlockedConsole` | In its source | Same Apple call, written here in AppleScript. Never run |
| Compare ordinary time with awake time | Apple's documentation of `systemUptime` | Documented | Never run |
| Use protected data as a sign of locking | [Apple engineer's forum answer](https://developer.apple.com/forums/thread/850327) | Supported, but not guaranteed to follow the lock | Used only to refuse. Never run |

### Used in Sky (`widget/`)

No code was copied. Speech recognition is Apple's, built into macOS.

| Idea | Source | Ours |
|---|---|---|
| Tell from macOS's list of sound programs whether Skydive is using a microphone | Skywake `7c73c63`, `Sources/SkydiveState.h`, `skydiveMic`, including that a Skydive helper may hold it | Written separately from Apple's interface, in `Launcher.swift` |
| An app that listens for a phrase and opens Skydive | Skywake and Hey Skydive | Different speech engine and opening method |

## Worth adopting in the launcher, not applied

None of our versions has these. Each needs your approval.

| Solution | Proposed change | Evidence |
|---|---|---|
| Identify Skydive by its app identifier, not its name | Open with `open -b com.openai.sky.dive`, and match processes on that identifier. A same-named app could then not be hit | In its source, not covered by its tests. We haven't confirmed the identifier |
| Open a closed Skydive while ChatGPT is running | It does this through the identifier, without creating a second copy. Ours tries the name | In its source, not covered by its tests. It says nothing about voice being on, because it checks for that first |
| Use the microphone as a second signal | Run `signals/` beside the menu check, first in tests only | Logic tested offline. Its authors found macOS can credit the use to another process |

## Looked at and left out

| Solution | Why |
|---|---|
| Its way of detecting a locked screen (`CGSSessionScreenIsLocked`, `com.apple.screenIsLocked`) | Apple doesn't document these names, and an Apple engineer says such notifications aren't supported API. `candidate-2/` uses a supported but weaker signal |
| Pausing on sleep notifications | It needs a program that is always running. Ours runs only when triggered, so it compares clocks instead |
| Accepting 13 "start" labels, and searching window buttons | More ways to press the wrong thing. Ours accepts one exact name |
| Wake-word detector | Would bring in sherpa-onnx, its model and ONNX Runtime, each under its own terms. Voice Control comes first |

## Other code

- **Skyvoice:** no license found, so nothing is copied from it.
- **Skywake's dependencies** (sherpa-onnx, its speech model, ONNX Runtime): none are used. Its `THIRD_PARTY.md` lists separate terms for them.
- **Apple and OpenAI:** no code copied. Their documentation is linked from `README.md`.
