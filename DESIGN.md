# Proposed design: start voice from the Session menu

**Status: proposal for review. Nothing here is implemented.** It would replace the window labels and both toggle keys in `start.applescript`, and only if the tests in [TESTING.md](TESTING.md) pass.

**Two problems are unresolved:** opening Skydive when it is closed, and races around the press that starts voice. **Until the second is settled, no real press may be written.** The steps below describe a press only so its risks can be reviewed. The race cases are modelled, with a pretend Mac, in [model/](model/README.md).

**Update:** source for a Mac candidate now exists in [candidate/](candidate/README.md), at the reviewer's request. It compiles but has never been run, and its actions ship switched off. It simplifies the records described below. Where the two differ, the candidate's own documents apply.

## What we know

| | Evidence |
|---|---|
| Skydive has a Session menu with an item named exactly "Stop Voice" | One reading |
| It can be read while Skydive is collapsed and not in front | One reading |
| It was enabled and offered `AXPress` | One reading. Nothing was pressed |
| It changes to "Start Voice" when voice is off, promptly | **Not seen** |
| Pressing "Start Voice" starts voice, collapsed or not | **Not tried** |
| ChatGPT's sidebar has a Skydive button | OpenAI documents it as another way to open Skydive |
| That button's tooltip says "Stop Skydive" during a live session | One look, by hovering. Not clicked |
| That button's label when Skydive is off, and what a press does then | **Not seen** |

A menu that always said "Stop Voice" would have given the same reading. No "Start Voice" item was listed beside it, so it may be **one item that changes its name**. That matters under Races.

## States

These describe the menu, not the microphone. Read from the one process named Skydive.

| State | Requires |
|---|---|
| MENU OFF | One Session menu, one enabled "Start Voice", no "Stop Voice" |
| MENU ON | One Session menu, one enabled "Stop Voice", no "Start Voice" |
| NOT FOUND | No process named Skydive. **Not proof that Skydive is closed or will stay closed** |
| UNKNOWN | Everything else: both, neither, disabled, duplicates, no menu, several processes, an error or a timeout |

Names must match exactly, so a new version or language gives UNKNOWN.

**MENU ON doesn't show that Skydive hears you.** The launcher may report only "Skydive's menu says voice is on". Only a spoken question with a correct answer proves hearing.

## Start

1. Create this run's record (see Ownership). If that fails, press nothing.
2. If a Stop is unfinished, end the run.
3. Read the state.
   - **MENU ON:** press nothing and end the run.
   - **UNKNOWN:** press nothing, show a notice and end the run.
   - **NOT FOUND:** see Cold launch. By default, show a notice and end the run.
   - **MENU OFF:** read again after half a second. It must match, in the same process (see Process identity), within 10 seconds of the run starting.
4. Claim the run's single decision as "press", with that process's identity. If Stop already claimed it, press nothing and end the run.
5. *Not approved:* check the identity and name again, then press "Start Voice" once. **The check and the press are separate, so anything can change between them.**
6. If the menu then reads MENU ON twice within 10 seconds, end the run. Otherwise show a notice and leave the run open, which blocks further starts until a Stop. **Never press twice.**

It never sends Command-D or presses "Stop Voice".

## Cold launch: unresolved

Control-Space opens Skydive or minimizes it. No absence check makes that safe: another launch, a restart or a click can come between the check and the key, and repeating the check only shortens the gap.

**Default: never send it.** If Skydive isn't found, the launcher sends nothing and shows "Skydive isn't open. Open it, then say Hey Sky." This gives up starting from a closed ChatGPT, one of the original goals, until one of these is proven:

| Option | Needs | Status |
|---|---|---|
| **A. Skydive appears by itself** once ChatGPT is open. Opening an open app is harmless, so no toggle is involved | Test R4 | Not tested |
| **B. A documented action that only opens Skydive**, such as a Shortcuts action | OpenAI to publish one | None found in the documentation read so far |
| **C. The sidebar button** | Tests H1 to H3 | One tooltip seen |
| **D. Control-Space, with proof that losing the race is harmless** | See below, plus separate approval | Not proposed |

**C, the sidebar button.** "Stop Skydive" suggests that it changes with state, so it could end a session as easily as open one. Its advantage over Control-Space is a label that can be read first and required by name. It is usable only if the off label is distinct, always correct, and readable without reading anything else in ChatGPT, where chat titles sit nearby. It would still have the press race described below. Otherwise it is rejected.

**D, adequate evidence.** The question is not whether Skydive was absent, but what happens when that is wrong. By hand, it would have to be shown that:

- minimizing Skydive never changes voice, and the menu stays correct while it is minimized
- Control-Space at any moment during a launch only opens it, minimizes it or does nothing
- the key never reaches another app or switches the input source

About 60 tries with no failure would still allow a true failure rate near 5%. Twenty would allow about 14%. The accepted rate is your decision.

**Workaround today:** open Skydive once by hand after login and leave it collapsed with voice off. Whether that uses any allowance must be checked first.

## Ownership, cancelling and recovery

The current scripts use one lock folder and one shared stop file. Those can be cleared by the wrong run, and a Stop can fall between a check and a key. This replaces both.

**One rule: a record is created once, never changed and never deleted.** Each is written in full under a private name, then given its real name with a hard link. macOS documents that as atomic, and it fails if the name exists, so exactly one creator wins. If creating a record fails for any reason, the run doesn't own it.

Records live in a private folder named for the current startup, under `~/Library/Application Support/Hey Sky/`. The temporary folder is unsuitable because macOS may clean it. A restart begins a new folder, and no run survives a restart.

| Record | Created by | Meaning |
|---|---|---|
| `run-N` | Start | Owns turn N. Allowed only if turn N−1 has ended |
| `decision-N` | Start **or** Stop, whichever is first | "press" with a process identity, or "cancel" |
| `ended-N` | Start, or a Stop that has recovered it | Turn N is over |
| `stop-M` | Stop | No Start may act |
| `stopped-M` | That Stop, or a later successful one | Stop M is finished |

**Why one side always wins.** Start creates `run-N`, then looks for a Stop. Stop creates `stop-M`, then looks for a run. At least one sees the other. If both reach the decision, only one can create it:

- **Stop wins:** the press can never happen, even if that Start was frozen and wakes much later.
- **Start wins:** a press may be on its way. Stop must quit Skydive and see that process gone. **That doesn't make a late press harmless:** if Skydive is reopened, the press might land in the new process.

**Stop**

1. Create `stop-M`, then try to claim "cancel" for any open turn.
2. Ask Skydive to quit, **even if step 1 failed**.
3. Confirm that no process named Skydive remains, nor the process recorded in any "press" decision.
4. Only then, end the open turn and mark finished this Stop and any earlier ones it saw in step 1.
5. If anything in steps 1 to 4 fails, say so, point to the Dock, and leave the records open.

**Recovery**

| Left behind by | Effect | Recovery |
|---|---|---|
| Start that crashed before its decision | "Hey Sky" refuses | Say "Stop Skydive" |
| Start that pressed but wasn't confirmed | "Hey Sky" refuses | Same; Skydive must be seen to quit |
| Stop that crashed or failed | "Hey Sky" refuses | Quit Skydive from the Dock, then say "Stop Skydive" again |
| Records that can't be written | "Hey Sky" refuses. Stop still tries to quit Skydive | Fix the folder, or restart |

Nothing expires by age, because a slow or sleeping run can't be told from a dead one. A Start never recovers another Start.

If Skydive's process stays alive after quitting (test N10), step 3 can never succeed. This Stop would then need a redesign.

## Process identity

**A process ID is not a durable identity.** macOS can give an old one to a new process. Apple's `NSRunningApplication` documentation says not to compare processes by it, and to use `isEqual` instead.

| Way to identify a process | Limit |
|---|---|
| Process ID alone, all that the current scripts could use | Can be reused. It could also leave Stop waiting for an unrelated app |
| Process ID, start time and program path | Better for the records. The `ps` command shows start times only to the second |
| `NSRunningApplication` compared with `isEqual` | Apple's recommended comparison. Needs a compiled helper, and can't be saved in a record |

Any of these only improves a **check**. None is tied to the press:

- Apple documents no way to check and press as one step.
- Accessibility access to an app is created from its process ID alone. Apple doesn't say whether a reference can reach a new process after the old one exits, so **we assume that it might**.
- A press that reports an error may still have worked; Apple says so for `kAXErrorCannotComplete`. So an error is "not confirmed", never "not pressed", and is never retried.

## Sleep

A run should compare two macOS clocks, one that counts sleep and one that doesn't, and give up if the Mac has slept. That covers every step except the last gap, between the check and the press.

## Commands arriving out of order

Shortcuts isn't known to tell a script when you spoke. Two cases:

- **You say "Stop Skydive" last, but "Hey Sky" runs last.** Refusing to cold-launch helps: Stop has quit Skydive, so Start finds nothing. If Skydive is reopened in between, voice could start after you asked it to stop.
- **You say "Hey Sky" last, but "Stop Skydive" runs last.** Your new session ends. Annoying, but it fails quiet.

A possible aid is refusing starts for a short time after each Stop. It covers only delays shorter than that time, so it narrows the gap without closing it.

## Races and other risks

| Risk | Handling | Status |
|---|---|---|
| Two "Hey Sky" triggers at once | Only one can own the turn | Closed on paper; untested |
| Stop before the press is claimed | Stop owns the decision | Closed on paper; untested |
| Stop after the press is claimed | Skydive quits | **Unresolved.** Voice may come on briefly, and a late press might land in a reopened Skydive |
| Skydive is replaced between the check and the press | Identity checked just before | **Unresolved.** No check is tied to the press |
| "Hey Sky", then "Stop Skydive", but Shortcuts runs them in reverse | Refusing to cold-launch helps | **Unresolved** if Skydive is reopened in between |
| Voice changes between the last reading and the press | Pressed by name | **Unresolved.** If it is one item that changes its name, the press could land just after the change and turn voice off |
| Menu says "Start Voice" while voice is on | Two readings, which catch only a brief delay | **Unresolved** until R2 and R3 |
| Mac sleeps between the last check and the press | Clocks catch earlier sleep only | **Unresolved.** Voice could start on waking |
| Phrase heard on a locked screen | None | **Unresolved** |
| Menu says "Stop Voice" but voice is off | Nothing is pressed | Safe, but "Hey Sky" does nothing |
| Menu is right but Skydive can't hear | Not claimed as success | Only a spoken answer proves it |
| Skydive is renamed by an update | NOT FOUND, so nothing is pressed. **Stop could also miss it** | Recalibrate after every update; the Dock always works |
| Skydive asks whether to keep spending allowance | Expected UNKNOWN, or nothing pressed | Must be seen in a test. Start must never answer |

The record rules control only our own scripts. Nothing here can lock out you, ChatGPT or Skydive itself.

A second signal could help: macOS can report whether a process is using the microphone. That needs a compiled helper, and Skywake found the use is sometimes credited to another process. It could block a press, never justify one.

## Before any code changes

1. R1 to R4 pass. They only read.
2. R5, choosing Start Voice by hand, does what its name says.
3. The race model has been reviewed, run and found to match this design. *So far: reviewed and run on December 25, 2026, 13 of 13 passed, with six dangers confirmed as open. Agreement with this design is still to be confirmed.* It can show a flaw in the rules; it can't show how Skydive or macOS behaves.
4. You decide whether the remaining press races are acceptable. **If not, the launcher must not press at all.**
5. This design is approved, with changes from those results. Cold launch stays off unless its own option is approved.
6. The new code is reviewed before its first single press, R6.

If R1 or R2 fails, this design is dropped. The current launcher is not a safe fallback: it sends Control-Space when it finds no process, and its window labels may not exist, since a reading while collapsed found no usable controls.
