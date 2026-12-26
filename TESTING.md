# Test plan

**Status: only the race model, which uses a pretend Mac, has been run.** No numbered stage has been carried out. Expected results come from the code and published documentation. Earlier observations are in [Results](#results).

Go in order. If a stage fails, stop.

## Ground rules

- **[YOU SPEAK]** marks steps that need your voice.
- Use the Mac's built-in microphone; disconnect all others.
- Run Start (`start.applescript`) and Stop (`stop.applescript`) only from Shortcuts; in Script Editor they fail with error -1721. Run the inspector (`inspect-state.applescript`) and the menu inspector (`inspect-menu.applescript`) in Script Editor.
- In Script Editor, paste the script into a **new document**. Don't open the files in `src/`: they may be updated while open, and saving would overwrite the newer version.
- Put calibrated values only in the copies inside Shortcuts, never in `src/`.
- Background listening counts against included usage, even in silence. Separately, *when Skydive is using credits*, the listed rates are 50 credits per minute at Default speed and 500 at Fastest, charged by the second. Use Default, and check in ChatGPT which one applies to you.
- "Closed" means quit from the Dock. "Minimized" means collapsed but still open. "Listener": Voice Control or Vocal Shortcuts.

**Clean state:** Skydive closed, both listeners off, Focus off, no lock, and an empty throwaway document or an empty Finder window in front with nothing selected. Never use real files: Command-D duplicates files in Finder.

**Clean up** is the undo for every stage: quit Skydive from the Dock, turn both listeners off, clear any lock, restore the real signatures, remove test notifications.

### Abort, at any time

1. Right-click Skydive in the Dock and choose **Quit**.
2. Stop any running shortcut in Shortcuts.
3. In System Settings > Accessibility, turn off **Voice Control** and **Vocal Shortcuts**.
4. Wait 60 seconds. Check that Skydive is still closed and not using the microphone.
5. Clear any lock.

### The lock

Set this once per Terminal window, and again after a restart:

```bash
LOCK="$(getconf DARWIN_USER_TEMP_DIR)hey-sky-$(sysctl -n kern.bootsessionuuid).lock"
```

- **Check:** `ls -d "$LOCK"`. "No such file or directory" means no lock.
- **Clear:** `rmdir "$LOCK"`, only after checking Skydive and that no Start is running.

## Permissions

| Permission | Who | From | Why |
|---|---|---|---|
| Allow Running Scripts (Shortcuts > Settings > Advanced) | Shortcuts | Stage 1 | Run AppleScript |
| Notifications | Shortcuts* | Stage 1 | Show notices |
| Voice Control, Command mode | macOS | 2A | Hear the phrase |
| Vocal Shortcuts, a recording of your voice, Siri | macOS | 2B | Hear the phrase, alternative |
| Accessibility; Automation: System Events | Script Editor | Session menu test, Stage 3 | Inspectors. **Remove after each use** |
| Screen Recording, Accessibility (may be called Device Control and Data Access), Microphone | Skydive | Session menu test | Skydive's own setup |
| Automation: System Events | Shortcuts* | Stage 4 | See which apps are open |
| Accessibility | Shortcuts* | Stage 4 | Read labels, send keys |
| Automation: Skydive | Shortcuts* | Stage 4 | Stop only |

*Not verified; macOS may name a helper process. **Write down the name in each prompt** so you can remove it later. Permissions cover every script that app runs.

First, note your settings for Allow Running Scripts, Voice Control (with mode and microphone), Vocal Shortcuts, Siri and any keyboard shortcut you may change.

## What Start returns

Read the text under the action in Shortcuts. F1 to F11 also end with ` (-2700)`. Every failure shows a notice titled **Hey Sky**. "Maybe" means only if a key was tried.

| Code | Text | Lock left? |
|---|---|---|
| S1 | `LISTENING: voice was already on.` | No |
| S2 | `LISTENING: voice started.` | No |
| F1 | `FAILED: Not calibrated. Nothing was sent.` | No |
| F2 | `FAILED: Another run is active, or an earlier one needs checking. This one sent nothing.` | The other run's |
| F3 | `FAILED: Skydive's state was not recognized, so voice was left alone.` | Maybe |
| F4 | `FAILED: Skydive could not be brought to the front, so voice was left alone.` | Maybe |
| F5 | `FAILED: Skydive's state changed, so voice was left alone.` | Maybe |
| F6 | `FAILED: Skydive lost focus, so voice was left alone.` | Maybe |
| F7 | `FAILED: Voice was requested, but listening was not detected.` | Yes |
| F8 | `FAILED: ChatGPT did not launch.` | No |
| F9 | `FAILED: Skydive did not open.` | Yes |
| F10 | `FAILED: Skydive is running but shows no readable window, so voice was left alone.` | Maybe |
| F11 | `FAILED: Stop was requested, so this start gave up. If Skydive is open, quit it from the Dock.` | Maybe |
| FX | `FAILED: ` + a macOS message + ` (number)` | Maybe |

S1 can also follow Start's own Control-Space. F3 and F10 take 20 seconds or more.

**Was a key sent?** Film the screen. After a failure, a lock means yes and no lock means no. Control-Space opens or minimizes Skydive; Command-D switches Voice and Typing. S2 and F7 always mean Command-D was tried.

---

## Stage 0. Safe now, even during a live session

**Why:** catch mistakes without running anything. **Permissions:** none. **Start:** any state.

1. Read the sources and `README.md`. The "READING CONTROLS" sections of Start and the inspector should match below the heading.
2. From the project folder, compile without running. Do not open the output.

```bash
OUT="$(mktemp -d)"
for f in start stop inspect-state inspect-menu; do osacompile -o "$OUT/$f.scpt" "src/$f.applescript"; done
swiftc -typecheck -parse-as-library -target "$(uname -m)-apple-macos26.0" widget/UsageWidget.swift
```

**Pass:** no errors. If macOS offers developer tools, cancel and record "Blocked".
**Undo:** `rm -r "$OUT"` in the same window.

## GATE

**Do nothing below until you have ended your own Skydive session yourself.** Save your work.

## Session menu test. Do this first after the gate

**Why:** another project says Skydive has a Session menu that offers Start Voice or Stop Voice (`PRIOR_ART.md`). If that is true and reliable, the launcher should be redesigned around it, and Stages 1, 3 and 4 will change.
**Permissions:** Script Editor's, and Skydive's own. **Start:** clean state, then a fresh throwaway session opened by hand.

`inspect-menu.applescript` only reads. **You set every state by hand.** Judge the real voice state from Skydive's own controls and the macOS microphone indicator, never from the script.

One earlier reading, while connected and collapsed, gave OFFERS STOP (see Results). It is half the evidence: a menu that always says "Stop Voice" would look the same.

### Order

**All voice, Siri and menu tests are on hold while a live Skydive session is open.**

Do these in order and stop at the first failure. R1 to R4 only read. [DESIGN.md](DESIGN.md) explains what each one decides.

| # | Do | Needed |
|---|---|---|
| R1 | **The missing half.** Voice off, collapsed, then expanded: N5, then N1. 3 times each | OFFERS START every time |
| R2 | **Delay.** Run the script and change voice by hand about 1 second before it reads, then again about 4 seconds before. Off to on and on to off, 5 times each. Also let Skydive stop by asking it to stop listening | Always the new state at 4 seconds. At 1 second, record how often it is late |
| R3 | The full table below, including after opening the menu by hand | As listed |
| R4 | **Cold launch.** (a) Skydive quit from the Dock, ChatGPT open. (b) Quit ChatGPT too, then reopen only ChatGPT by hand. Read at about 5, 10 and 30 seconds. (c) Open Skydive by hand; read at once and after 30 seconds | (a), (b): record whether a Skydive process or Session menu appears by itself. (c): matches the real state |
| R5 | **By hand, no script.** Choose *Start Voice* in the menu yourself: expanded, collapsed, and with another app in front before you click Skydive. Then *Stop Voice*. 3 times each. Read after each | Start Voice starts voice and Stop Voice ends it, every time. Record whether Skydive expands |
| R6 | **One scripted press.** The code is not written. Needs R1 to R5, your decision on the remaining races, an approved design and separate approval | Decided at that review. Must include **[YOU SPEAK]** "What is seven plus five?" answered "twelve": MENU ON alone doesn't show that Skydive hears you |

**R2 matters most for safety.** If the menu still says "Start Voice" while voice is on, a press could turn voice off. Any such reading at 4 seconds ends this approach.

### Sidebar button, a possible cold start

OpenAI documents a Skydive button at the bottom of ChatGPT's sidebar. During a live session its tooltip said "Stop Skydive", so it may stop as well as start. Do these after R4, in order. Stop at the first failure.

| # | Do | Needed |
|---|---|---|
| H1 | **By hand: no code, no permissions, no click.** Hover over the button and note only its tooltip: Skydive quit; open with voice off; open with voice on; collapsed with voice off and on; and just after each change. 3 times each | One label that appears **only** when Skydive is quit, and is right every time |
| H2 | **Read-only probe. Not written.** Only if H1 passes. See the limits below | The same labels as H1, in every state |
| H3 | **By hand.** With Skydive quit, click the button once. 3 times. Then review before anything else | Skydive opens. Record whether voice is on |

**Limits for the H2 probe,** to be reviewed before it is written:
- It may look only for a button with one of the exact labels from H1, and report its role, whether it is enabled, and its action names.
- It must never read, count or print other sidebar items. Chat titles sit nearby.
- It must not search the whole window, because that reads everything in it. **If the button can't be reached any other way, there is no probe and this route is rejected.**
- It must not press, focus, hover, scroll, open the sidebar or bring ChatGPT forward.

**Rejected if** the label is the same in two states, is ever late, or exists only while the sidebar is open and that can't be relied on.

### State table

1. Note Skydive's PID in Activity Monitor.
2. **Do not open the Session menu yet.** An unopened menu may show an old state, and that is part of the test.
3. For each row, set the state, run the script, and return to that state within 5 seconds. Do N1 to N8 three times.

| # | State | Needed first line |
|---|---|---|
| N1 | Expanded, not listening | `RESULT: OFFERS START` |
| N2 | Expanded, listening, silent | `RESULT: OFFERS STOP` |
| N3 | Listening, Skydive speaking | `RESULT: OFFERS STOP` |
| N4 | Microphone muted | Record only |
| N5 | Collapsed, not listening | `RESULT: OFFERS START` |
| N6 | Collapsed, listening | `RESULT: OFFERS STOP` |
| N7 | Behind the throwaway window: not listening, then listening | START, then STOP |
| N8 | Harmless task running: voice off, then on | START, then STOP |
| N9 | Fresh open, untouched: at once, and after 30 seconds | Matches the real state both times |
| N10 | Quit from the Dock, wait 15 seconds | `RESULT: 0 PROCESSES NAMED Skydive`. Otherwise, record it: the process outlives the session |

4. Reopen Skydive. Open the Session menu by hand, read the exact wording, and click elsewhere to close it **without choosing anything**. Repeat N1, N2, N5 and N6 once.

In every reading except N10, also check:

- `Owner:` shows the PID from Activity Monitor.
- The START or STOP line has `enabled: true`, and its actions include `AXPress`. This shows that pressing is offered, not that it works.

| Other first line | Meaning |
|---|---|
| `RESULT: OFFERS NEITHER` | No enabled item has that exact name. Compare with the wording you read |
| `RESULT: OFFERS BOTH` | Contradictory: **fail** |
| `RESULT: 0 MENUS NAMED Session`, `RESULT: NO MENU BAR` | The claim does not hold in this version |
| `RESULT: UNREADABLE while ...` | macOS refused or timed out. Check permissions, repeat |

**Pass:** N1 to N3 and N5 to N9 right every time, before and after opening the menu. **One wrong reading is a fail:** the launcher would act on it.
**Then stop and review,** pass or fail. On a pass, `DESIGN.md` is updated and approved before any code changes. On a fail, review whether Stage 1 is still worth doing: window labels may not be readable either (see Results). If only the wording differs, bring the exact wording to the review.
**Undo:** clean up, and **remove Script Editor's permissions now**. The output should hold no personal text; check before sharing.

## Stage 1. Uncalibrated scripts do nothing

**Why:** prove the shipped scripts refuse to act. **Permissions:** Allow Running Scripts. **Start:** clean state.

1. Create a shortcut **Hey Sky** with only *Run AppleScript*, containing Start unchanged. *Open App* waits until Stage 8.
2. Create **Stop Skydive** the same way, with Stop.
3. Click Run on each. Check for a lock.

**Expected:** Start gives F1. Stop gives `FAILED: Not calibrated. Quit Skydive from the Dock. (-2700)` and a notice titled **Stop Skydive failed**. No lock; Skydive stays closed.
**Pass:** exactly that. Any Accessibility or Automation prompt is a **fail**; decline it.
**Undo:** if stopping here, do Teardown.

## Stage 2. The phrase alone

**Why:** choose a listener with nothing at stake. Voice Control (2A) is preferred because it runs a shortcut directly; Vocal Shortcuts (2B) goes through Siri. **Never have both on.**
**Start:** clean state, with the Finder window. Create **Sky Trigger Test** with only *Show Notification*, and click Run once. It never touches Skydive.

| # | Test | Suggested pass |
|---|---|---|
| M1 | **[YOU SPEAK]** "Hey Sky" 20 times from your usual seat, 10 seconds apart | 18 notifications |
| M2 | Film M1; record all 20 times from phrase to notification | Middle value under 5 seconds |
| M3 | Any confirmation, speech or window? For how long? | No confirmation needed |
| M4 | **[YOU SPEAK]** 10 minutes of ordinary speech, with "hey, Skyler" and "high sky" | No false notifications |
| M5 | **[YOU SPEAK]** "Hey Siri" 10 times | No false notifications |
| M6 | **[YOU SPEAK]** Phrase 3 times with the screen locked | Record only; undocumented |
| M7 | **[YOU SPEAK]** Phrase 3 times with Wi-Fi off | Record only |

### 2A. Voice Control

**Permissions:** Voice Control. It downloads a file the first time, and replaces normal Dictation while on.

1. With Vocal Shortcuts off, turn on Voice Control and switch to **Command mode** at once; the default mode types what you say.
2. Set Microphone to the built-in one, **not Automatic**, which may switch devices.
3. In Commands, note which are selected **and export any custom commands you already have**, so they can be restored. Then clear as many standard ones as you can. Record how long it takes and any that can't be cleared.
4. Commands > Add. "When I say": `Hey Sky`. Any app. *Run Shortcut*: **Sky Trigger Test**.
5. Do M1 to M7, then V1 to V7. `TRIGGERS.md` explains why.

| # | Isolation test, with an empty throwaway document in front | Needed |
|---|---|---|
| V1 | **[YOU SPEAK]** Two minutes of ordinary speech | Nothing typed |
| V2 | **[YOU SPEAK]** Say the names of 5 harmless commands you turned off | Nothing happens |
| V3a | **[YOU SPEAK]** With the standard command "Stop listening" **on**: say it, then "Hey Sky" 3 times. Say "Start listening", then "Hey Sky" once | Record: does it pause, does "Hey Sky" fail, and does it recover? |
| V3b | **[YOU SPEAK]** The same, but in a sentence: "please stop listening now" | Record whether that also pauses it |
| V3c | **[YOU SPEAK]** Turn that command **off**. Say "Stop listening" and the sentence, 5 times each, with "Hey Sky" after each | "Hey Sky" works 10 of 10 |
| V4 | Play a recording of someone reading aloud, through the speakers, for 10 minutes | No command, no notification |
| V5 | Turn Voice Control off and on, then restart the Mac | Still Command mode, built-in microphone and the same commands |
| V6 | **[YOU SPEAK]** Near misses, 5 each: "Hey Sky, what's up", "Hey Skydive", "Hey, look at the sky" | Record all. "Hey Sky" inside a longer sentence may count as a trigger |
| V7 | Leave it on for 8 hours of normal use. Save your work first | No false notification and no unwanted command |

**Expected:** one notification per phrase, no confirmation. **Pass:** M1 to M5, V1, V2, V3c, V4, V5 and V7. If "Stop listening" can't be turned off, V3c fails. **Undo:** delete the test command, restore the commands, microphone and mode you noted, turn Voice Control off.

### 2B. Vocal Shortcuts with Siri

**This chain is a hypothesis.** Apple documents each half: Vocal Shortcuts can send a Siri Request, and Siri can run a shortcut by name. It doesn't document them working together, or how fast.

**It never touches Skydive, but only run it after the gate:** a live Skydive session would hear you and Siri.

**Permissions:** Siri, Vocal Shortcuts and a voice recording; no Accessibility, Automation or scripts. Apple silicon only.
**Start:** Voice Control off. Also create **Calculator Test** with only *Open App: Calculator*, and click Run once.

Go in order. Stop at the first failure, undo, and use 2A. If the setup window is already open at T4, cancel it, do T1 to T3, then start T4 again with the wording that worked.

| # | Do | Needed |
|---|---|---|
| T1 | Note every Siri setting. Turn Siri on if needed. Decline sharing recordings unless you want to | Record what changed |
| T2 | **Siri alone, no phrase.** Type `Sky Trigger Test` to Siri 5 times, or ask aloud if typing is not offered. Only if that fails, try `Run Sky Trigger Test`, which Apple does not document | Notification 5 of 5, right shortcut, no question asked |
| T3 | The same with `Calculator Test` | Calculator opens 5 of 5 |
| T4 | **Your go-ahead is needed: this records your voice.** **[YOU SPEAK]** System Settings > Accessibility > Speech > Vocal Shortcuts > Set Up. Choose *Siri Request*, enter the wording that worked in T2, and train "Hey Sky" | Setup finishes. An orange dot shows while it listens |
| T5 | **[YOU SPEAK]** M1 to M7 | M1 to M5 |
| T6 | Film 20 tries from T5. For each, time the end of the phrase to (a) Siri responding, (b) the notification, (c) Siri silent and gone | (b) middle value under 5 seconds. Record (a), (c) and the slowest |
| T7 | **Locked screen. [YOU SPEAK]** 3 times each, first as is, then with the vocal shortcut's request changed to `Calculator Test` | Record only. Apple says Siri asks to unlock before a shortcut opens an app |

**Reading the results**
- **T6 (c):** if Siri is still speaking or listening, it could overlap Skydive's microphone. Skydive must not start before (c).
- **T7:** the real shortcut opens apps, so expect to unlock first. Don't change Siri's lock-screen settings to get around it. Hands-free from a locked Mac is not a goal of this route.
- **M7:** expected to fail, because Siri needs the internet.
- A pass proves only the trigger. It says nothing about Skydive.

**Pass:** T2 to T5, and (b) in T6.
**Undo:** delete the vocal shortcut (Info button > Delete), turn Vocal Shortcuts off, restore Siri as noted, delete **Calculator Test**. Apple doesn't say where training recordings are kept or whether deleting removes them.

### Choose one route

| 2A | 2B | Route |
|---|---|---|
| Pass | Fail, not tried, or not clearly better | 2A |
| Pass | Better on M1, M2 or M4, and worse on none of M1 to M5 | 2B |
| Fail | Pass | 2B |
| Fail | Fail or not tried | Stop: no voice trigger. Consider a detector (`TRIGGERS.md`) |

Delete the other route's command. Keep both listeners off until Stage 6.

## Stage 3. Calibrate the name and states

The scripts call this "test 3".

**Why:** find Skydive's process name and labels that tell its states apart. They may not exist.
**Permissions:** Script Editor's, and Skydive's own.
**Start:** clean state, then a fresh throwaway session with nothing personal in it.

**You set every state by hand; no script sends a key.** For each sample, set the state, run the inspector, and return to that state within its 5-second countdown.

> **The output is private.** Labels can contain personal text, such as chat titles. Remove those lines before sharing, and never use one as a signature.

| First line | Meaning | Does not prove |
|---|---|---|
| `RESULT: NO PROCESS` | Nothing runs under this exact name | Closed, until 3A confirms the name |
| `RESULT: NO WINDOW` | Running; macOS reports no window | Minimized |
| `RESULT: NO CONTROLS` | A window, but no known controls | Closed or silent |
| `RESULT: CONTROLS` | Labels follow: `role`, `name`, `description`, `value`, separated by ` \| ` | |
| `RESULT: UNREADABLE: ...` | macOS refused or failed; check permissions, repeat | Anything |

**Only CONTROLS can supply a signature.** Other lines, where readable: `Matching process names:`, `Process ID:`, `In front:`, `Visible:`, `Windows:`, `Elements:`, and `PRIVATE: remove personal text before sharing.`

### Identity and visibility

Do 3A to 3F **three times**. Rounds must agree (IDs and counts may differ); a state that varies is unrecognizable.

| # | You do | Needed |
|---|---|---|
| 3A Identity | Open Skydive, expanded and in front. Note its PID in Activity Monitor | One matching name, same process ID |
| 3B Expanded | Same sample. Record windows, elements, visible, in front | CONTROLS, `In front: true` |
| 3C Minimized | With the X button, then separately with the keyboard shortcut; each not listening and listening | Record all 4 |
| 3D Not in front | Expanded: behind another app; on another desktop; behind a full-screen app | Record all 3. Can NO WINDOW happen without minimizing? |
| 3E Closed | Quit from the Dock, wait 15 seconds, check Activity Monitor, run the inspector | Process gone, and NO PROCESS |
| 3F Reopened | Open by hand, repeat 3A | New ID, matching Activity Monitor; same name |

- **3A, NO PROCESS:** wrong name. If one clear match is listed, use it in Script Editor's copy and repeat; otherwise stop.
- **3A, different ID:** stop; that is another process.
- **3C, NO WINDOW or NO CONTROLS:** leave the minimized signature blank. Start refuses any such state, including in 3D.
- **3E, process stays:** closed cannot be told from minimized. Calibrate nothing.

### Voice signatures

Only if 3A, 3B, 3E and 3F passed.

1. Open Skydive and touch nothing for 30 seconds. Is it listening, and **does that change by itself**?
2. Sample each state on 3 fresh opens. 3C and 3D samples count. Discard any changed by clicking. Without CONTROLS, count "none".

| State | May match |
|---|---|
| Open, not listening | inactive only |
| Listening, silent | listening only |
| Listening, Skydive speaking | listening or none |
| Microphone muted | none |
| Harmless task, voice on | listening or none |
| Harmless task, voice off | inactive or none |
| Expanded, not in front | listening or inactive, whichever is true, or none |
| Minimized, not listening | minimized or none |
| Minimized, listening | minimized or listening (not both), or none |
| Asking to continue at 50% allowance, if it happens | none |

- A signature must be identical in every sample of its state and fit this table elsewhere.
- **Inactive must never match while voice is on, muted or paused:** Command-D could turn voice off.
- No times, counts or percentages.
- Copy the whole line, including any space at the end. Put a backslash before any `"` or `\`.
- **If a fresh open shows "not listening" and later listens by itself, use no voice signatures.** Start judges "inactive" from two quick reads and a recheck, so it could switch voice off.

### Decision

| First finding that fits | Fill in | Allows |
|---|---|---|
| 3A, 3E or 3F fails or varies | Nothing | **Stop.** Use the Dock |
| 3B fails, or no valid listening or inactive signature | Name, in Stop only | Stage 7 step 3 only. Start stays uncalibrated |
| Listening and inactive valid, minimized not | Name in both; two signatures in Start | Start from closed or expanded |
| All three valid | Name in both; three signatures | Also start from minimized |

**Pass:** one of the last two rows. **Undo:** delete private output, **remove Script Editor's permissions now**.

## Stage 4. State-aware start, by clicking Run

> **ON HOLD.** Stages 4 to 6 test the current launcher, which uses toggle keys and sends Control-Space when it finds no Skydive process. That is unresolved, so don't run them. They will be rewritten if the design in `DESIGN.md` is approved.

**Why:** check every branch while you watch. **Permissions:** the three Shortcuts* rows from Stage 4.
**Start:** clean state, ChatGPT open.

**Never test a wrong process name with Skydive open:** Start would send Control-Space.

1. If Input Sources also uses Control-Space, or Skydive uses another shortcut, stop: Skydive and Start must change together.
2. Fill in both shortcuts from the decision table.
3. Open Skydive, run Stop, allow its prompts. Expected: `CLOSED: Skydive quit.`
4. With Skydive listening, run Start and allow its prompts until it gives S1. Expect FX without a lock while a permission is missing.
5. Duplicate **Hey Sky** as **Hey Sky B**.

Record the text, lock, and Skydive before and after. If clicking changes the state, record "Not reached" and repeat in Stage 6. Restore signatures after A5 to A9.

| # | Must send nothing | Expected |
|---|---|---|
| A1 | Listening, lock made by hand: `mkdir "$LOCK"` | F2. S1 means Start uses another lock folder: **fail**. Clear the lock |
| A2 | Listening, silent | S1 |
| A3 | Listening, Skydive speaking | S1 or F3, no lock |
| A4 | Microphone muted | F3, no lock |
| A5 | Unknown: both required signatures `NO SUCH CONTROL`; expanded | F3, no lock |
| A6 | Overlap: listening set to the inactive line; not listening | F3, no lock |
| A7 | Overlap: listening set to a line present in every sample; not listening | F3, no lock |
| A8 | As A7, but with the minimized signature | F3, no lock |
| A9 | Minimized, minimized signature blank | F3 or F10, no lock, still minimized. S1 if the listening signature shows there |
| A10 | Any state that gave NO WINDOW in 3C or 3D | F10, no lock |

For A5 to A8, open Skydive first; from closed, Start sends Control-Space. F2 without a known lock may mean Start cannot write its lock: stop.

| # | Should send keys | Expected |
|---|---|---|
| B1 | Open, not listening | Command-D once, S2 |
| B2 | Closed | Control-Space once, then S1; or also Command-D once, S2 |
| B3 | Minimized, not listening, if calibrated | Control-Space once, Command-D once, S2 |
| B4 | Minimized, listening, if calibrated | Control-Space once, S1. No key if the listening signature shows |
| B5 | Harmless task, voice on, then off | S1, S2, or F3 without a lock, as sampled in Stage 3 |

| # | Interruptions | Expected |
|---|---|---|
| C1 | Not listening. Run, then click the throwaway document as soon as Skydive comes forward | F6, no lock, document unchanged |
| C2 | Minimized, if calibrated. Run, then reopen it by hand at once | Any text, but never S1 or S2 with Skydive minimized |
| C3 | Not listening. Run, then run Stop | Stop: `CLOSED: Skydive quit.` Start: F4, F5, F6, F11 or FX |
| C4 | Closed. Run, then run Stop as soon as Skydive appears | Start: F11 **with a lock**; this can take over 20 seconds. Skydive may be open or even listening: **quit it from the Dock** |
| C5 | Closed. Run **Hey Sky**, then **Hey Sky B** within 2 seconds | First S1 or S2, second F2. Skydive listening |
| C6 | Closed, both signatures `NO SUCH CONTROL` | Control-Space once, F3 **with a lock** |
| C7 | Run again straight after C6 | F2 |
| C8 | Restore signatures, look at Skydive, clear the lock, run | S1 or S2 |

- **C1:** try 5 times; if Start always finishes first, record "Not reached". The tiny gap before each key cannot be tested by hand.
- **C4:** Stop returns CLOSED, or "not found" (Stage 7) if too early. Start may give F9 if it never saw Skydive. S1 or S2 after Stop is a **fail**.

**Pass:** every row reached matches. Any unexpected key, or voice switched off, **fails the stage**.

## Stage 5. Cold launch

> **ON HOLD**, as for Stage 4. No safe way to open a closed Skydive has been shown.

**Why:** the 10-second wait after opening ChatGPT is a guess. **Permissions:** as before.
**Start:** clean state, with ChatGPT quit by you. Repeat before every run.

| # | Do | Expected |
|---|---|---|
| D1 | Click Run; time it. 5 runs | S1 or S2. F9 means the wait was too short |
| D2 | Run **Hey Sky B** 5 seconds after **Hey Sky** | First S1 or S2, second F2 |
| D3 | Open Skydive by hand before the wait ends | No Control-Space; S1 or S2 |
| D4 | Run Stop 5 seconds after **Hey Sky** | Stop: "not found" (Stage 7). Start: F11, no lock. **Skydive stays closed** |

**Pass:** D1 5 of 5, and the rest as described. **Undo:** delete **Hey Sky B**.

## Stage 6. End to end by voice

> **ON HOLD**, as for Stage 4.

**Why:** a matching label does not prove that Skydive hears you. **Permissions:** the chosen route only; Script Editor's for step 1.
**Start:** clean state, then the chosen route on.

1. Run the inspector with Skydive listening, then not: a listener may change what apps expose. If signatures no longer fit, return to Stage 3. Remove Script Editor's permissions.
2. Point the phrase at **Hey Sky** (for Siri, use the wording that worked). For testing, add *Show Notification* with the script's result.
3. **[YOU SPEAK]** Say "Hey Sky", then ask "What is seven plus five?" 5 times from closed, 3 with ChatGPT also quit, 2 already listening. Repeat any "Not reached" rows.
4. **[YOU SPEAK]** While Skydive listens, say "should I open Calculator today?" Does Voice Control or Siri act too?
5. **[YOU SPEAK]** With speakers on, ask Skydive to say "hey sky", then let it talk for 5 minutes.
6. **Siri route only:** Siri asks no confirmation, takes no focus (F4 or F6 would show that), stops speaking and releases the microphone before Skydive listens, and does not read the result aloud. The typed request `Hey Sky` runs the shortcut.

**Expected:** Skydive answers "twelve". A false trigger in step 5 gives S1 and changes nothing.
**Pass:** 9 of 10 answered, voice never switched off, nothing unwanted in steps 4 and 6. If Siri fails and 2A passed, retry with 2A.

## Stage 7. Stopping

**Why:** you must always be able to end listening. **Permissions:** as before. On the Siri route, a second phrase needs a second voice recording.
**Start:** Skydive listening, the chosen route on, "Stop Skydive" bound to **Stop Skydive**, with a test notification as in Stage 6.

1. **[YOU SPEAK]** "Stop Skydive": 5 times while silent, 2 while it speaks, 1 minimized, 1 closed.
2. Start listening again. Dock > right-click > Quit.
   **Then, Voice Control route only: [YOU SPEAK]** start again, tell Skydive to stop listening, and say "Stop Skydive". It must still work, 3 of 3. If not, voice can't be relied on to end a session: use the Dock.
3. Listener off, listening again, run Stop by clicking.

| Case | Expected from Stop |
|---|---|
| Open | `CLOSED: Skydive quit.` |
| Closed ("not found") | `FAILED: Skydive was not found. If it is open, quit it from the Dock. (-2700)`. Skydive does not open |
| Will not close | `FAILED: Skydive is still open and may be listening. Quit it from the Dock. (-2700)`, or `FAILED: ` + a macOS timeout message |

Failures show a notice titled **Stop Skydive failed**. The microphone indicator goes off in step 3; in step 1 the listener may keep it on, so check which app is listed.

**Pass:** Skydive closes every time and stays closed for a minute. "Not found" while it is open is a **fail**: wrong process name. The Dock must always work.

## Stage 8. Widget, on its own

**Why:** check the panel. It is a placeholder with no usage source, so this shows only that it stays up, **not live monitoring**.
**Permissions:** none; any prompt is a **fail**. **Start:** clean state.

1. From the project folder:

```bash
APP="build/Hey Sky Usage.app"
mkdir -p "$APP/Contents/MacOS"
cp widget/Info.plist "$APP/Contents/Info.plist"
swiftc -O -parse-as-library -target "$(uname -m)-apple-macos26.0" \
  widget/UsageWidget.swift -o "$APP/Contents/MacOS/UsageWidget"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
open "$APP"
```

2. Work through this table. Record the Mac's **Reduce Motion** and **Keyboard navigation** settings first, and restore them after.

| | Do this | Pass |
|---|---|---|
| W1 | Open it | It fades in, drifts down, sways and is still within about 2 seconds. Smooth, with no clipped edges |
| W2 | Look at it without pointing | A clean square. No cross, no minimize symbol |
| W3 | Point at it while another app is in front, then move away | Both symbols fade in with no background, then fade out. They don't cover the text |
| W4 | Drag it by its text and by its edge, over other windows, to each edge and to a second display | It follows the pointer and stays on top |
| W5 | Type in the throwaway document. Click the widget, drag it, minimize it, restore it, and keep typing without clicking back | Every letter reaches the document |
| W6 | Minimize. Click just outside the dot, then drag the dot, then click it | The app behind gets the outside click. The dot drags. One click restores the square, fully on screen |
| W7 | Close it with the cross | It fades out. `pgrep -x UsageWidget` still finds it, and the document gets the next letters typed |
| W8 | Close, then open again at once, five times | It always ends up showing |
| W9 | Move it, quit, open | Same place |
| W10 | On a second display: disconnect it. Repeat with the widget minimized, and with it closed | It appears fully on a remaining display. It does not return when the display is reconnected |
| W11 | Change resolution, and move the Dock to its side | Still fully visible |
| W12 | Turn on **Reduce Motion** and repeat W1, W6 and W7 | Fades only; nothing drifts, sways or grows |
| W13 | Check every desktop and a full-screen app | Shows on each |
| W14 | In another app, choose **Hide Others** | It stays |

**Keyboard and VoiceOver**

| | Do this | Pass |
|---|---|---|
| K1 | Open **Hey Sky Usage** from Spotlight | Both symbols show without pointing |
| K2 | Command-M twice, Command-Left, Command-Right | Minimizes, restores, moves to each top corner |
| K3 | Command-W, then open it from Spotlight | Closes, and the earlier app gets the keyboard back. Then it returns |
| K4 | With **Keyboard navigation** on, press Tab, then Space | Reaches each symbol and presses it |
| K5 | With VoiceOver on, repeat K1 and read the widget, then open its actions | Reads "Unavailable" for both figures. Offers Minimize and Close. Both symbols have names. The minimized dot says it is minimized and can be restored |

3. **Opening it from a shortcut.** Create **Widget Test** with *Run Shell Script*:

```bash
/usr/bin/open -g -b local.hey-sky.usage-widget || true
```

Run it while typing in the throwaway document: with the widget quit, closed, minimized and showing. **Pass:** the full square shows each time, and typing is never interrupted. If the shortcut interrupts typing by itself, note that separately.

*Open App* is not used, because it brings the widget to the front and takes the keyboard.

4. Sleep 10 minutes, then wake.
5. Leave it 24 hours, half of it closed. At the start and end, run `ps -o rss,%cpu -p "$(pgrep -x UsageWidget)"`.
6. **Closing never touches Skydive.** Only in a throwaway session you are ready to lose: with voice on, minimize, close, reopen and quit the widget. **Pass:** voice stays on each time.
7. **Proposed step for Hey Sky, not applied.** After review, add the same *Run Shell Script* as the **first** action of **Hey Sky**. `|| true` keeps a missing widget from blocking the start. Repeat D1 once and Stage 6 step 3 once.

The widget appearing would mean that **the phrase was heard, not that voice is on**.

**Expected:** no Dock icon, reading "ChatGPT/Codex shared", "Unavailable", "no live reading", "Skydive-only credits", "Unavailable".
**Pass:** everything above, without steadily climbing memory. **Any number shown is a fail.**
**Not testable without a source:** used, left and reset figures; hiding stale, future-dated or expired readings; whether readings continue while it is closed.
**Known limits:** it stops while the Mac is asleep, and after a restart or Quit until it is opened again. It has no login item.
**If W6's outside click is blocked:** the clear area around the dot is catching clicks. The window would need to shrink with the dot.
**Undo:** right-click > Quit. Delete `build/` and **Widget Test**, remove the widget step from **Hey Sky** if it was added, run `defaults delete local.hey-sky.usage-widget`.

## Stage 9. Restart, lock screen, updates, teardown

**Why:** things that break after setup. **Permissions:** as before. **Start:** everything passing, chosen route on.

1. **Restart** with a lock made by hand. Does the listener come back by itself? **[YOU SPEAK]** "Hey Sky". Expected: S1 or S2, not F2; each restart changes the lock name.
2. **Locked screen,** Skydive closed. **[YOU SPEAK]** "Hey Sky", wait 60 seconds, unlock, check for a lock. Result unknown: Start has no lock-screen check. **Fail** if Skydive is listening.
3. **After every ChatGPT update,** and any macOS update or language change, repeat 3A, 3B, 3E and the voice signatures before using the phrase. If the process was renamed, Start could minimize an open Skydive.

**Teardown**

1. Do the Abort steps.
2. Delete the Voice Control commands and vocal shortcuts. Restore Voice Control, Vocal Shortcuts and Siri as noted.
3. Delete the shortcuts: Hey Sky, Hey Sky B, Sky Trigger Test, Calculator Test, Stop Skydive, Widget Test.
4. In Privacy & Security, remove Script Editor and the recorded names from **Accessibility** and **Automation**, unless needed elsewhere.
5. Restore Allow Running Scripts, notifications and keyboard shortcuts.
6. Undo Stage 8. Remove Stop's marker file: `rm -f "$(getconf DARWIN_USER_TEMP_DIR)hey-sky.stop"`.
7. Remove Skydive's own permissions if you no longer use it.

**Pass:** "Hey Sky" does nothing, and no permission you added remains.

## Later: AirPods

Not claimed to work. Try after Stage 9 step 3, before teardown. Use Voice Control with Microphone set to AirPods; Skydive's own microphone choice is undocumented.

1. Bind the phrase to **Sky Trigger Test** and repeat M1 to M5.
2. **[YOU SPEAK]** Repeat Stage 6 step 3, then ask again quietly from several metres away to learn which microphone Skydive uses.
3. Play music before and during a session; note any loss of quality.
4. **[YOU SPEAK]** Repeat Stage 7.

**Pass:** as for the built-in microphone. **Undo:** set Microphone back to built-in.

## Results

No personal text. macOS: ____ ChatGPT/Skydive: ____ Language: ____ Process name: ____ Names in prompts: ____ Route: ____ Decision row: ____

**Before this plan** (by the reviewer, live session collapsed, dates not recorded)

| Observation | Result | What it shows |
|---|---|---|
| Earlier inspector version, Script Editor in front | **Inconclusive** | First error -1721; then, with a no-parameter handler, `No Skydive controls found.` Could not tell a missing process, missing window or unreadable controls apart; nothing about expanded states. Temporary Accessibility permission removed |
| Activity Monitor, session connected | **Name only** | A process named "Skydive" was listed. Nothing about Accessibility, controls or detecting closed. The scripts' name stays blank |
| Menu inspector, session connected and collapsed, Script Editor in front | **One matching reading** | `RESULT: OFFERS STOP`. One Skydive process, not in front, 5 windows, 7 top-level menus. "Stop Voice": `AXMenuItem`, enabled, actions AXCancel, AXPress, AXPick. 2 other items, not named. Nothing was pressed, and the temporary Accessibility permission was removed. Not recorded: whether the process ID matched Activity Monitor, or whether the menu had been opened before. **Does not show** that the menu follows the voice state, or that pressing is safe. Five windows while collapsed also means a window count cannot detect "minimized" |

**Sidebar button** (by the reviewer, live session, hover only): the tooltip said "Stop Skydive". Not clicked. Its label when Skydive is off, whether scripts can read it, and what it does are unknown.

**Trigger test set up by the reviewer** (not part of a completed stage)

| Item | State | What it shows |
|---|---|---|
| **Sky Trigger Test**, only *Show Notification*, run by hand | **Notification appeared** | The shortcut and its notification work when clicked |
| Vocal Shortcuts: phrase "Hey Sky", *Siri Request* `Run Sky Trigger Test` | **Staged, not trained** | Nothing yet. Setup is waiting for three voice samples. Apple documents the shortcut's name alone, not the "Run" wording |
| Siri finding the shortcut, opening an app, locked screen, delay, reliability | **Not tested** | |

**Voice Control, one spoken try** (by the reviewer, afterwards)

| Detail | Observed |
|---|---|
| Said | "Hey Sky", once |
| Setup | Voice Control on for the test. Microphone on Automatic, using the MacBook Pro's own |
| Result | **One success.** Voice Control displayed the phrase, and the notification-only shortcut showed "Sky trigger test received" about 2 seconds later |
| Shows | On this Mac, Voice Control can hear the phrase and run a shortcut |
| **Doesn't show** | How often it works, false triggers, the usual delay, the locked screen, AirPods, or anything about starting Skydive |
| Not recorded | Command or Dictation mode, which standard commands were on, how the time was measured, and whether Skydive was listening |
| Afterwards | Voice Control turned off, the test command and shortcut removed, and an earlier command restored |

It does not count toward M1 or M2, which need 20 tries with the setup in 2A. **Sky Trigger Test** must be created again for those.

**This plan** (note each test separately)

| Test | Result | Date, text, notes |
|---|---|---|
| 0 | Not run | |
| Race model (`model/`) | 13 of 13 passed | December 25, 2026, run once by the reviewer. Six passes confirm open dangers. Pretend Mac only: shows nothing about Skydive, macOS or the launcher |
| R1 Voice off | Not run | |
| R2 Delay | Not run | |
| R4 Cold launch | Not run | |
| R5 By hand | Not run | |
| H1 Tooltips | Not run | One earlier look, live session: "Stop Skydive" |
| H2 Probe | Not written | |
| H3 Click by hand | Not run | |
| R6 One press | Not written | |
| Menu N1–N8 (3 rounds) | Not run | |
| Menu N9, N10 | Not run | |
| Menu after opening by hand | Not run | |
| 1 Start, Stop | Not run | |
| 2A M1–M7 | Not run | One earlier success, not counted |
| 2A V1, V2 | Not run | |
| 2A V3a–V3c "Stop listening" | Not run | |
| 2A V4–V7 | Not run | |
| 2B T1–T4 | Not run | |
| 2B T5 (M1–M7) | Not run | |
| 2B T6 times (a), (b), (c) | Not run | |
| 2B T7 locked | Not run | |
| 3A, 3B | Not run | |
| 3C (4 samples) | Not run | |
| 3D (3 samples) | Not run | |
| 3E, 3F | Not run | |
| 3 Fresh open | Not run | |
| 3 Signatures (3) | Not run | |
| 4 A1–A10 | On hold | |
| 4 B1–B5 | On hold | |
| 4 C1–C8 | On hold | |
| 5 D1–D4 | On hold | |
| 6 Step 1 | On hold | |
| 6 Step 3 | On hold | |
| 6 Steps 4–6 | On hold | |
| 7 Voice | Not run | |
| 7 Dock | Not run | |
| 7 Microphone off | Not run | |
| 8 Steps 1–5 | Not run | |
| 8 Step 6 | Not run | |
| 8 Step 7 | Not run | |
| 9 Restart | Not run | |
| 9 Lock screen | Not run | |
| 9 Update | Not run | |
| 9 Teardown | Not run | |
| AirPods | Not run | |
