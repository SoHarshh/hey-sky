# Second launcher candidate: late triggers, sleep and locking

**Status: source for review. It compiles, but has never been run.** All three actions ship switched off. Test [simple/](../simple/README.md) first; this stricter version is for if that one proves unsafe. The first candidate, in `candidate/`, is unchanged.

| File | What it is |
|---|---|
| `start.applescript` | The first candidate's start, plus the checks below |
| `stop.applescript` | The first candidate's stop, made safe against sleep |
| `read-mac.applescript` | Test only. Lists what macOS reports while you lock or sleep the Mac |
| `TESTING.md` | Staged tests, with nothing run yet |

Everything not mentioned here works as described in [candidate/README.md](../candidate/README.md), including its risks. To see every change:

```bash
diff candidate/start.applescript candidate-2/start.applescript
```

```bash
diff candidate/stop.applescript candidate-2/stop.applescript
```

## What start now refuses

It checks at the beginning, before and after opening ChatGPT or Skydive, and just before pressing Start Voice. It checks sleep and locking again while waiting for voice to show as on.

| Case | How it knows | Basis |
|---|---|---|
| **Late trigger** | The shortcut's first step records the time. Start refuses if it began more than 5 seconds later, or if an action would come after 15 seconds (60 if Skydive had to be opened) | Ordinary clock |
| **No start time** | The input isn't a 10-digit time | Our own rule |
| **Sleep, or a changed clock** | Ordinary time and awake time drift more than 2 seconds apart | Apple documents awake time as [`systemUptime`](https://developer.apple.com/documentation/foundation/processinfo/systemuptime) |
| **Another user on screen, or login unfinished** | The session isn't on the console, or login isn't done | Apple's `CGSession.h`, for [`CGSessionCopyCurrentDictionary`](https://developer.apple.com/documentation/coregraphics/cgsessioncopycurrentdictionary()) |
| **Display asleep** | The main display is asleep | `CGDisplayIsAsleep`, in Apple's public headers |
| **Possibly locked** | Data protected by the lock can't be read | [`isProtectedDataAvailable`](https://developer.apple.com/documentation/appkit/nsapplication/isprotecteddataavailable) |

If macOS doesn't answer any of these, start refuses. All the time limits are guesses until measured.

**Result:** refusing before anything is sent gives FAILED. If the Mac sleeps or locks after Skydive was opened or Start Voice was pressed, the result is UNKNOWN, and the next start waits for Stop.

## Locking is not solved

**Apple provides no certain way to tell that a Mac is locked.** An Apple engineer [says](https://developer.apple.com/forums/thread/850327) the lock notifications many apps use are not supported API. The supported signal is whether protected data can be read. Apple says it isn't tied directly to the lock, and doesn't promise that it changes each time.

So "can't be read" makes start refuse, but **"can be read" never proves that the Mac is unlocked**. Apple also doesn't say whether the first reading in a short script is right.

`allowOpen` and `allowPress` must stay off unless the lock test passes on this Mac. Even then, a macOS update could change it.

## What stop does

- **It counts checks instead of watching the clock,** so sleep can't use up its time.
- **It never refuses for being late or locked.** Ending listening is the safe direction. The cost: a delayed "Stop Skydive" could end a newer session.

## The shortcut

| Step | Action |
|---|---|
| 1 | *Run Shell Script*: `/bin/date +%s` |
| 2 | *Run AppleScript*: `start.applescript`, with step 1's result as its input |

If the widget step is added later, put it between them and choose step 1's result as the script's input. "Stop Skydive" needs only its own script.

## Remaining gaps

1. **The phrase itself has no time.** A delay between speaking and the shortcut starting can't be seen. That includes a phrase held back until the Mac wakes.
2. **A locked Mac can get through** if protected data stays readable.
3. **The last instant.** The Mac can sleep, lock or change user between the final check and the press. The gap is smaller, not gone.
4. **Opening Skydive may start voice by itself.** If the Mac locks during that opening, voice could be on. Start would report UNKNOWN, not stop it.
5. **Locking later.** Once start has finished, nothing here notices a lock, and Skydive may keep listening.
6. **Sleep under 2 seconds** isn't noticed.
7. **These checks have never run inside Shortcuts.** It may not allow the Apple calls. Start would then always refuse, which is safe but useless.
8. **From the first candidate:** cold start, opening Skydive by name, an out-of-date menu, and whether Skydive hears you are all still unproven.
9. **The stand-in doesn't cover this version.** It copies the first candidate only, and gives it no start time.
