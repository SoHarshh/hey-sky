# Sky Check

**Status:** [sky-check.applescript](sky-check.applescript) has been run once in each of three ways, with the user's approval.

## Result, December 25, 2026: Siri could read the menu

With Skydive open and voice on, all three runs returned the same line, with no permission request:

| Run | Result |
|---|---|
| Shortcuts | `ShortcutsMacHelper`, `3 same: A1 B1 C1 Start[] Stop[true]` |
| Typed Siri, "Run Sky Check shortcut" | The same. Siri said "Done" |
| Shortcuts again | The same |

- **Shows:** at that moment, a script started by typed Siri read the menu exactly as one started in Shortcuts. The earlier refusal wasn't a permanent block on that route.
- **Doesn't show:** why the earlier run failed, whether it could happen again, or anything about spoken commands, voice off, or a closed Skydive. The process name matches in all three, but it may not be the app macOS checks.
- **The "old refusal" idea below is weaker** if Skydive wasn't restarted between the failure and this check. That wasn't recorded.

**Next test:** with the menu still showing Stop Voice, type "Run Hey Sky shortcut" to Siri once. Expected: "SUCCESS: Skydive's menu says voice is on. Start Voice was not pressed." If voice has turned off, it would press Start Voice, so look first.

**Question it answers:** can a script started through Siri read Skydive's Session menu as well as one started in the Shortcuts app?

**Why it's needed:** on December 25, 2026, with voice on, the Hey Sky shortcut worked when played in Shortcuts. Through the typed Siri request "Run Hey Sky shortcut" it said "FAILED: Skydive's state isn't clear. Nothing was sent to Skydive." The launcher gives that one message for every error and for several other states, so it can't say what went wrong. The result above narrows it down; the cause is still unknown.

## If the refusal comes back: restart Skydive

**Possible cause, not proven:** Skydive was already running when Siri was refused Accessibility, and may still be holding that refusal even though access has since been allowed.

**From macOS's permission log, December 25, 2026** (read only, limited to Shortcuts, Siri and System Events):

| Caller | First request | Access turned on | System Events checked again | Skydive checked again |
|---|---|---|---|---|
| Shortcuts | 15:36:33, not allowed yet | 15:36:42 | Not seen | **15:36:53** |
| `com.apple.inputmethod.ironwood` | 15:40:03, not allowed yet | 15:40:19 | 15:40:41, allowed | **Never seen** |
| `assistant_service` (Siri) | 15:42:16, not allowed yet | 15:42:30 | 15:44:02, allowed | **Never seen** |

- Shortcuts works, and it is the only one that Skydive was seen checking again.
- Shortcuts posted notifications only from 15:43:23 to 15:44:02. The "FAILED" one probably came from the Siri run at 15:44:02, *after* access was allowed. The times fit, but the log doesn't show the notification's text.
- No Automation requests appeared among these entries, so Automation is a less likely cause.
- `ironwood` is one of Apple's input methods. It may be how Voice Control runs a shortcut; that's a guess from the timing.
- Apple doesn't document these log entries. "Allowed" and "not allowed yet" are our reading of their result codes.

**Test, using the launcher already in the Hey Sky shortcut and no new code:**

1. When the current session is finished, right-click Skydive in the Dock and choose **Quit**. Stopping voice isn't enough. Wait 10 seconds.
2. Press play on **Hey Sky** in Shortcuts. Skydive should open with voice on. Wait until it's listening.
3. Type to Siri: **"Run Hey Sky shortcut"**.

| Siri's run says | Next |
|---|---|
| "SUCCESS: Skydive's menu says voice is on. Start Voice was not pressed." | The restart fixed it. Repeat step 3 twice, then test your voice trigger |
| "FAILED: Skydive's state isn't clear" | The restart wasn't enough. Run Sky Check, below |
| Anything else | Stop and copy the line exactly |

If voice has turned itself off before step 3, the launcher will choose Start Voice. That's its normal job, but it's then a different test.

If this works, it is a one-time step: after allowing a new way of starting, quit and reopen Skydive.

## What it reads

| | Read | Permission we expect it to need |
|---|---|---|
| Start of the line | The time, and the name of the process running the script | None |
| `A` | How many running apps are named exactly "Skydive". If none, `similar` counts other names containing "Skydive", except `SkydiveHelper` | Automation, for System Events |
| `B` | How many menu bars Skydive has | Accessibility too |
| `C` | How many of its menus are named "Session" | Accessibility |
| `D` | Whether "Start Voice" and "Stop Voice" exist in that menu, and whether each is enabled | Accessibility |

It looks three times, half a second apart. It reports counts, true or false, and error numbers. It never reports window text, other menu items, other apps' names, or an error's own text.

**What it doesn't do:** it has no command that presses, types, opens, quits or saves. The scripts don't share anything, so it can't start the launcher.

**What can still happen:**
- macOS may ask for permission. **Don't click yet:** write down the exact app name and what it asks for. The launcher needs the same access, but granting it is a separate decision.
- macOS may start System Events, its own background helper, if it isn't running.
- Opening Siri could itself change what Skydive is doing. Run the Shortcuts half again afterwards to catch that.
- It normally takes a few seconds. If macOS doesn't answer, each request stops waiting after 5 seconds.

## What each result means

A normal line, with voice on, looks like this. The process name will differ:

```
3:45:10 PM ProcessName | 3 same: A1 B1 C1 Start[] Stop[true]
```

`3 same` means that all three looks matched. Otherwise all three are shown, separated by `|`.

| Result | What it shows | What the launcher would do |
|---|---|---|
| `A1 B1 C1 Start[] Stop[true]` | It can read the menu; voice is on | Nothing: already on |
| `A1 B1 C1 Start[true] Stop[]` | It can read the menu; voice is off, or still connecting | **Start voice** |
| `Start[]` and `Stop[]` both empty, both filled, or `false` | It can read the menu, but not a state the launcher accepts | Refuse, "isn't clear" |
| `A1 B1 C0`, or `C2` and up | It can read the menu bar, but not exactly one Session menu | Refuse, "isn't clear" |
| `A1 B0 C error …` | It sees Skydive but no menu bar | Refuse, "isn't clear" |
| `A1 B error …`, `A1 B1 C error …`, `… D error …` | It sees Skydive, but reading its menus failed at that step. Missing Accessibility is one possible cause | Refuse, "isn't clear" |
| `A error …` | It couldn't ask System Events for the list of apps. Missing Automation is one possible cause | Refuse, "isn't clear" |
| `A0 similar0` | It sees no Skydive. If Skydive is open, this is a surprise worth stopping for | **Try to open Skydive** |
| `A0 similar1` and up | It sees only a similar name | Refuse, "isn't clear" |
| `A2` and up | More than one Skydive | Refuse, "isn't clear" |
| The looks differ | The menu was changing, or access comes and goes | Depends on the moment |
| No notification | The script or notification didn't run. This says nothing about the menu | Unknown |

**Error numbers are clues, not proof:**

| Number | Meaning | Source |
|---|---|---|
| -1743 | Not allowed to send Apple events, which is the Automation permission | Apple's developer forums |
| -25211 | Not allowed Accessibility access | Commonly reported; not checked against an Apple page |
| -1719 | Invalid index: the item isn't there. Also reported when Accessibility is missing | [Apple's error list](https://developer.apple.com/library/archive/documentation/AppleScript/Conceptual/AppleScriptLangGuide/reference/ASLR_error_codes.html) for the first meaning only |
| -1728 | The item doesn't exist | Same list |
| -1712 | No answer in time | Same list |

The process name is where the script ran. It may not be the app that macOS checks for permission.

## Preparing Sky Check

1. Make a **new** shortcut named **Sky Check**. Leave Hey Sky alone.
2. Add *Run AppleScript* and replace its contents with the whole of `sky-check.applescript`.
3. Add *Show Notification*, showing the AppleScript Result.
4. Don't connect it to a voice command, and don't press play until the user is back.

## Comparing Shortcuts with typed Siri

Skydive must be open with voice on, and not in the middle of a task. This uses the user's allowance while it listens. Do all three runs within about a minute, and don't touch Skydive between them.

| Run | How | Copy the line exactly |
|---|---|---|
| 1 | Press play in Shortcuts | |
| 2 | Type to Siri: "Run Sky Check shortcut" | |
| 3 | Press play in Shortcuts again | |

If a line is cut off, open Notification Center and expand it. Also note any permission request, and ignore Siri's "That's done": it doesn't show that the check worked.

| Runs 1 and 3 | Run 2, Siri | Conclusion |
|---|---|---|
| Voice on | An error, the same in all three looks | The launch route matters. The letter shows where it stopped |
| Voice on | Voice on | Siri can read the menu. The earlier failure was probably timing, or comes and goes |
| Voice on | No error, but a different state | Siri may have changed Skydive for a moment, or sees it differently |
| 1 voice on, 3 not | Anything | Skydive changed during the test. Start again |
| An error | An error | Not specific to Siri |

**Repeat the set 3 times before deciding.** One set can't rule out chance.

## After the result

- **Change nothing on the first result.** If the letter and number point to one permission, decide about that one alone, for the app macOS names.
- **The Automation list isn't a test.** On December 25 it showed no Shortcuts or `assistant_service` entry, yet the shortcut had worked in Shortcuts. A missing entry doesn't prove refusal.
- **Don't use Siri to start Hey Sky with Skydive closed** until this is settled. It could open ChatGPT, wait 20 seconds and give up.
- **Missed "Hey Sky" phrases are a separate question.** This tests what happens after Siri gets the request, not whether the phrase was heard.
- **Vocal Shortcuts can't skip Siri here.** Its action picker on this Mac offers Siri Request and Accessibility actions, but no *Run Shortcut*. Voice Control does offer *Run Shortcut*; if it is used instead, run Sky Check that way too, because it may use another process.

To remove it, delete the Sky Check shortcut. It saves no files.
