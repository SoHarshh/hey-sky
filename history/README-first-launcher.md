> **History.** This was the front page while the first launcher, in `src/`, was being designed. The current one is [README.md](../README.md).

# Hey Sky

The goal: say "Hey Sky" to a Mac, through its built-in microphone, to open OpenAI's Skydive and start voice.

**Status: candidate, not working yet.** The source compiles, but the launcher, stop script and widget have never been run. The launcher ships uncalibrated and refuses to do anything until the tests in [TESTING.md](../TESTING.md) supply three missing values: Skydive's process name, and one control label each for listening and not listening. Those values may turn out not to exist, in which case this approach fails.

**Evidence so far:** Voice Control heard "Hey Sky" once and ran a harmless notification shortcut. Nothing has started Skydive.

**Likely next design:** Skydive's own Session menu has been read once, while collapsed, and offered "Stop Voice". If further read-only tests show that the menu always matches the real voice state, it would replace the window labels and both toggle keys. **Opening Skydive when it is closed is unresolved,** so by default that design would ask you to open it first. See [DESIGN.md](../DESIGN.md), a proposal that is not implemented.

**Current version:** [simple/](../simple/README.md) uses that menu and sends no keys. The rest of this page describes the older launcher in `src/`.

**Scope:** the Mac and its built-in microphone first. AirPods come later, and phones after that.

## How it works

```
"Hey Sky" -> Voice Control -> "Hey Sky" shortcut -> 1. opens the usage widget
                                                    2. runs start.applescript
```

There is no app to open day to day. The pieces are two shortcuts, two Voice Control commands and one small background helper that draws the widget, because a shortcut cannot keep a panel on screen.

`start.applescript` launches ChatGPT if needed, then uses two keys that OpenAI documents:

- **Control-Space** opens Skydive. Pressed again, it minimizes it.
- **Command-D** switches an active Skydive between Voice and Typing.

Both are toggles, so the script reads Skydive's on-screen control labels first and acts only on a state it recognizes:

| State | What it does |
|---|---|
| Skydive closed | Control-Space once, then reads the state |
| Listening | Nothing; voice is already on |
| Showing, not listening | Brings Skydive to the front, checks again, sends Command-D once |
| Minimized | Control-Space once to reopen it, then as above |
| Running, but no readable window | Sends nothing and shows a notice |
| Unknown, or more than one match | Sends nothing and shows a notice |

It counts as started only when the listening state is then seen.

### What the inspector has shown so far

One run, with Skydive collapsed, found no controls. That version couldn't tell these cases apart, so the result is inconclusive. The inspector now reports them separately:

| Result | Meaning | What the launcher does in that case |
|---|---|---|
| NO PROCESS | Nothing runs under that exact name: Skydive is closed, or is named differently | Treats Skydive as closed, but only once the name has been confirmed while Skydive is open |
| NO WINDOW | Running, but macOS reports no window: collapsed, hidden, on another desktop, or not exposed | Sends nothing |
| NO CONTROLS | A window, but no readable controls | Sends nothing |
| UNREADABLE | macOS refused, usually a missing permission | Sends nothing |

Separately, Activity Monitor showed a process named Skydive while a session was connected and collapsed. That confirms the name in the process list, and makes NO PROCESS a less likely explanation for the empty result. It doesn't show that Accessibility sees the same process or any of its controls, or that the process disappears when Skydive is closed. The name therefore stays blank in the launcher until the inspector reports the same process ID as Activity Monitor.

An empty result never counts as "minimized". If a collapsed Skydive always looks empty, the launcher can't reopen it safely, and you would need to click it.

Only one run is allowed at a time. If a run fails after sending a key, later runs are refused, because a retry could reverse the first key. Look at Skydive, put it in the state you want, then clear the lock:

```bash
rmdir "$(getconf DARWIN_USER_TEMP_DIR)hey-sky-$(sysctl -n kern.bootsessionuuid).lock"
```

Restarting the Mac also clears it. "Stop Skydive" cancels a start that is still waiting.

## Files

| File | Purpose |
|---|---|
| `src/start.applescript` | The "Hey Sky" shortcut's script |
| `src/stop.applescript` | The "Stop Skydive" shortcut's script; asks Skydive to quit |
| `src/inspect-state.applescript` | Lists control labels for calibration. Its output can contain personal text |
| `src/inspect-menu.applescript` | Checks for a Start or Stop Voice item in a Skydive menu. Names no other item |
| `widget/` | Usage widget source, and a static mockup |
| `TESTING.md` | Staged tests, permissions and results |
| `DESIGN.md` | Proposed fail-closed launcher using the Session menu; not implemented |
| `TRIGGERS.md` | Voice Control compared with building our own detector |
| `candidate/` | First candidate, which the stand-in tests: start and stop source using the Session menu, with its own tests and rollback. Compiles; never run |
| `simple/` | **Test this first:** the smallest start and stop, with its tests and cold-start plan. Works in tests on one Mac, run by hand, with ChatGPT open or closed. Works from the Shortcuts app and, by voice through Voice Control, including one launch with only ChatGPT open and two with both closed; refused once when started through Siri, though a later read-only check worked that way (`simple/SKY-CHECK.md`). Switched on |
| `candidate-2/` | Stricter version: uses record files, and refuses late triggers, sleep and a possibly locked Mac. Compiles; never run, and its account check would always refuse (see `simple/README.md`) |
| `model/` | Test-only model of the start and stop races, using a pretend Mac. Not part of the launcher. Run once; it confirms six open dangers |
| `standin/` | Pretend app and test runner for the candidate scripts. No test has been run |
| `signals/` | Read-only check of whether Skydive is using the microphone, partly copied from Skywake. Never built or run |
| `PROVENANCE.md` | Exactly what was copied or adapted from other projects, and the notices that apply |
| `PRIOR_ART.md` | Skywake and Skyvoice: gaps, matched test plan, ideas to adopt, and license duties |

## Setup

Follow TESTING.md the first time; it introduces these one at a time.

1. In Shortcuts, create **Hey Sky** with *Open App: Hey Sky Usage*, then *Run AppleScript* containing `start.applescript`. Create **Stop Skydive** with *Run AppleScript* containing `stop.applescript`.
2. In Shortcuts > Settings > Advanced, select **Allow Running Scripts**.
3. In System Settings > Accessibility > Voice Control, turn it on. The first time, it downloads a file from Apple.
4. Set Voice Control to **Command mode**. In its default Dictation mode, it types what you say into whatever field is active, including while you talk to Skydive.
5. For **Microphone**, choose the Mac's built-in one, not Automatic. Under **Commands**, turn off the standard ones you don't need, including "Stop listening" if tests show it interferes.
6. Under **Commands**, click Add. Enter `Hey Sky` in "When I say", choose any app, then *Run Shortcut* and **Hey Sky**. Repeat for `Stop Skydive`.

### Voice Control or Vocal Shortcuts?

macOS has a second feature that learns a custom phrase, Vocal Shortcuts. In a look at its action list on one Mac, there was no direct way to pick a shortcut, only a Siri Request. That makes a longer chain: phrase, then Siri, then the shortcut. Apple documents each half but not the combination, so **it is a hypothesis until tested**.

| | Voice Control | Vocal Shortcuts with Siri |
|---|---|---|
| Runs a shortcut | Directly; documented | Through Siri. Apple documents saying a shortcut's name to Siri, but not this combination |
| Learning your voice | Not needed | You repeat the phrase aloud. Apple doesn't say where that is stored |
| Internet | Only for the first download | Siri needs it every time |
| Also needs | Command mode, so it doesn't type what you say | Siri turned on |
| Delay | Not documented | Not documented; Siri adds a step |
| Side effects | Many other spoken commands become active, and normal Dictation is unavailable | Siri announces the result, possibly while Skydive starts listening |
| Microphone | You can choose | "The microphone on your Mac"; no choice documented |
| Mac | Any that runs macOS 26 | Apple silicon only |
| Locked screen | Not documented | Not documented. Siri asks to unlock before a shortcut opens an app, and this one does |

**Start with Voice Control:** it has fewer steps that can fail and no Siri in the way. Vocal Shortcuts is the fallback if Voice Control triggers by accident too often or its other commands get in the way. A third option, our own small detector, is compared in [TRIGGERS.md](../TRIGGERS.md). TESTING.md compares the first two with harmless shortcuts that never touch Skydive. Either way, starting Skydive still needs the permissions below. Apple doesn't say whether they can be on together, so use one at a time.

If the Siri route is used, enter the shortcut's exact name as the request. "Run Hey Sky" is not wording Apple documents.

### Permissions

| Who | Permission | Why |
|---|---|---|
| Shortcuts | Allow Running Scripts | Run the AppleScript |
| Shortcuts | Accessibility | Read control labels and send keys |
| Shortcuts | Automation: System Events | Same |
| Shortcuts | Automation: Skydive | Stop only |
| Skydive | Screen Recording, Accessibility, Microphone | Skydive's own setup |

macOS may name a different process than Shortcuts; that is untested. These permissions cover **every** script Shortcuts runs, not just this one. If that is too broad, the same script can go in an Automator application, which would hold its own permission.

## Limits

**Voice start**
- OpenAI doesn't document whether Skydive opens already listening, and publishes no control labels. The labels, and even the process name, can change with an update or language. Repeat the calibration after every ChatGPT update.
- If Skydive shows no distinct label for listening and not listening, the launcher must stay uncalibrated.
- A small gap remains between the last check and the key. Another window could take the keyboard within it.
- Control-Space is also Apple's shortcut for switching input sources. If they clash, change Skydive's shortcut in ChatGPT and in `sendOpenShortcut`.

**Microphone**
- Neither company documents Voice Control and Skydive using the microphone together.
- Without headphones, Skydive's own speech could set off a voice command.
- Voice Control listens continuously, and anyone nearby can trigger it.
- "Stop listening" is Voice Control's own pause command. Saying it to Skydive may also stop "Hey Sky" and "Stop Skydive" from working.

**Stopping**
- "Stop Skydive" by voice is feasible but untested. Skydive will hear the phrase too.
- Always available: right-click Skydive in the Dock and choose Quit.

**Cost**
- **Included usage:** OpenAI says background listening counts against it, even in silence.
- **Paid credits:** *when Skydive is using credits*, OpenAI lists 50 per minute at Default speed and 500 at Fastest, charged by the second. No conversion between the two is given here, and nothing in this project can tell which one you are using.

**Known gaps in Start and Stop**, left alone until the Session menu tests decide the design:
- **Start sends Control-Space when it finds no Skydive process.** If Skydive opens in that instant, the key could minimize it instead. No check can fully prevent this.
- `LISTENING` in Start's result means a label was seen. It doesn't prove that Skydive hears you.
- Stop writes a marker file before it quits Skydive. If that write fails, it never asks Skydive to quit.
- A Stop during Start's last check may not prevent Command-D. A Stop in the first instant of a Start can be missed.
- After Stop interrupts a Start that already sent a key, the next "Hey Sky" is refused until the lock is cleared.
- Start can take over 20 seconds to report that it was stopped.

## Later

- **AirPods as the microphone:** expected to work once the laptop microphone does, but unverified. Voice Control lets you choose a microphone, but Skydive's own choice isn't documented. Using a Bluetooth headset's microphone also lowers its sound quality on a Mac.
- **AirPods press-and-hold to end the session:** wanted, but deferred so it doesn't hold up the laptop version. Apple lists only listening modes and Siri for this gesture, not a custom action.
- **Phone:** OpenAI documents Skydive only for Mac and Windows.

## Usage figures

The widget is a small square at the top right, or top left by right-clicking it. It uses no microphone and keeps running whether or not Skydive is listening. It can't update while the Mac is asleep.

**It is a placeholder for now: nothing is connected, so every figure reads "Unavailable".** Once a source is verified, it is built to show the percentage used and left, and the reset time, labelled "ChatGPT/Codex shared". "Skydive-only credits" stays a separate line.

| Figure | Published live source |
|---|---|
| Skydive-only credits | None found |
| Share of plan used | One possible source, not confirmed |

OpenAI documents that Skydive shares its allowance with ChatGPT and Codex. Codex's app-server has a documented method, `account/rateLimits/read`, that returns a percentage used and a reset time. The docs don't say that it reports the same shared allowance, or that its reset time matches. It also needs the Codex command-line tool and a signed-in account, and OpenAI recommends that local and open-source apps move from app-server sign-in to Sign in with ChatGPT, which has no documented usage reading.

Before connecting it: approve the sign-in, then compare its percentage and reset time with ChatGPT > Settings > Usage several times, including across Skydive use. If they ever disagree, leave it disconnected. Even if they match, it is shared usage, not Skydive usage.

No session estimate is shown. It would need to know when Skydive was listening and at what speed, and neither is published.

## Setup for other people

The goal is one click and about ten seconds. Only part of that is possible:

| Step | Can it be one click? |
|---|---|
| Add a shortcut | Yes, from an iCloud link |
| Add the voice commands | Nearly: Voice Control can import a commands file |
| Install the widget | Needs a signed app to avoid security warnings |
| Allow scripts, Accessibility and Automation | No, each person must approve these |
| Turn on Voice Control | No, and the first download takes as long as it takes |
| Set up Skydive and its permissions | No |

The control labels would also need to be supplied per Skydive version and language. No timings have been measured. Nothing has been published and no license has been chosen.

## Sources

OpenAI: [Using Skydive](https://help.openai.com/en/articles/20001745-using-skydive-on-your-mac), [Skydive guide](https://learn.chatgpt.com/docs/features/skydive.md), [rate card](https://help.openai.com/articles/12642688), [shared usage](https://help.openai.com/articles/20001625), [Codex app-server](https://learn.chatgpt.com/docs/app-server.md), [Sign in with ChatGPT](https://developers.openai.com/siwc)

Apple: [custom voice commands](https://support.apple.com/guide/mac-help/mchl9899c8a5/26/mac/26), [turn on Voice Control](https://support.apple.com/guide/mac-help/mchl63d14732/26/mac/26), [Voice Control modes](https://support.apple.com/guide/mac-help/mh40719/26/mac/26), [scripts in Shortcuts](https://support.apple.com/guide/shortcuts-mac/advanced-shortcuts-settings-apdfeb05586f/mac), [sharing shortcuts](https://support.apple.com/guide/shortcuts-mac/apdf01f8c054/mac), [input sources](https://support.apple.com/guide/mac-help/mchlp1406/26/mac/26), [AirPods controls](https://support.apple.com/en-us/108764), [Bluetooth sound quality](https://support.apple.com/en-us/102217), [Vocal Shortcuts](https://support.apple.com/guide/mac-help/use-vocal-shortcuts-mchlf4548bb6/26/mac/26), [shortcuts with Siri](https://support.apple.com/guide/shortcuts-mac/run-shortcuts-with-siri-apd07c25bb38/mac), [turn on Siri](https://support.apple.com/guide/mac-help/turn-on-and-activate-siri-mchlb66b4ad6/26/mac/26)
