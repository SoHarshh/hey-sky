# Candidate tests and rollback

**Status: only stage 0 has been done.** Each later stage needs your approval. Go in order, and stop at the first failure.

## Rules

- Stage 0 is the only stage allowed during a live session.
- Never edit the files in `candidate/`. Change switches only in the copies inside Shortcuts.
- Use a throwaway Skydive session with nothing personal in it. Listening counts against your usage even in silence.
- Judge voice from Skydive's own controls and the microphone indicator, not from the script.
- Write down every result: SUCCESS, FAILED, UNKNOWN or DRY RUN, and what Skydive really did.

**Fails any stage:** voice turned off by a start, a session ended by a start, two actions from one start, voice starting after a stop, or SUCCESS when voice is off.

**Abort:** right-click Skydive in the Dock and choose Quit. Stop the shortcut in Shortcuts. Turn off Voice Control. Watch for a minute that Skydive stays closed.

## Stage 0. Review and compile

After you have read both scripts. This changes nothing outside a temporary folder and runs neither script.

```bash
cd "/path/to/Hey Sky project"
```

```bash
osacompile -o "$TMPDIR/hey-sky-start.scpt" candidate/start.applescript
```

```bash
osacompile -o "$TMPDIR/hey-sky-stop.scpt" candidate/stop.applescript
```

```bash
diff <(sed -n '/^on recordTools/,/^end recordTools/p' candidate/start.applescript) <(sed -n '/^on recordTools/,/^end recordTools/p' candidate/stop.applescript)
```

**Pass:** no output from any of them.
**Undo:**

```bash
rm "$TMPDIR/hey-sky-start.scpt" "$TMPDIR/hey-sky-stop.scpt"
```

## GATE: end your own Skydive session first

## Stage 1. By hand: how Skydive opens and stops

No scripts or permissions, except the command in 1d. Do each three times.

| # | Do | Record |
|---|---|---|
| 1a | Quit Skydive from the Dock | Does its process leave Activity Monitor? Does its Dock icon stay? |
| 1b | If the icon stays, click it once | Does Skydive open? Is voice on? Does voice start by itself within 30 seconds? |
| 1c | Session menu: choose Start Voice, then Stop Voice | Does each do what it says? Do both names appear at once, or does one item change? |
| 1d | With Skydive closed, run the command below | Does it open? Is voice on? |
| 1e | With Skydive open, **voice off**, run it again | Does anything change? |
| 1f | With Skydive open, **voice on**, run it again | **Does the session continue untouched?** |
| 1g | Quit ChatGPT and Skydive, then run it | Does Skydive open on its own? |

```bash
open -a Skydive
```

**Pass for pressing:** 1c works every time.
**Pass for opening:** 1d works, and 1e and 1f change nothing, every time. If 1f ever changes voice or the session, **leave `allowOpen` off for good**.
If 1g works only with ChatGPT open, that is fine: the script opens ChatGPT first.
**If 1a leaves the process running,** Stop can never report SUCCESS. Stop here for a redesign.

## Stage 2. Is the menu right?

Do R1, R2 and the state table in [../TESTING.md](../TESTING.md) with `src/inspect-menu.applescript`. It only reads. Script Editor needs temporary Accessibility and Automation access; remove both afterwards.

**Pass:** the menu matches the real voice state every time, including when collapsed.

## Stage 3. Dry run

1. Note your current Shortcuts, Accessibility and Automation settings.
2. In Shortcuts, create **Hey Sky** and **Stop Skydive**, each with one *Run AppleScript* action holding the matching script, unchanged.
3. Allow Running Scripts, and approve the prompts. Write down the name each prompt shows.
4. Click Run in each state:

| State | Hey Sky says | Stop Skydive says |
|---|---|---|
| Voice on | SUCCESS, not pressed | DRY RUN, "open" |
| Open, voice off | DRY RUN, "would press Start Voice" | DRY RUN, "open" |
| Skydive closed, ChatGPT open | DRY RUN, "would open Skydive" | DRY RUN, "not found" |
| Both closed | DRY RUN, "would open ChatGPT, then Skydive" | DRY RUN, "not found" |

**Pass:** exactly this, and nothing in Skydive or ChatGPT changes. A FAILED while a permission is missing is expected; approve it and repeat.

## Stage 4. Stop

Set `allowQuit` to true. Click Run.

| State | Needed |
|---|---|
| Voice on, 5 times | SUCCESS, Skydive gone, microphone released |
| Voice off, collapsed, 3 times | SUCCESS, Skydive gone |
| Closed | UNKNOWN, "No Skydive was found", and it stays closed |

**Pass:** all. Stop must work before Start is allowed to do anything.

## Stage 5. Start voice, Skydive already open

Set `allowPress` to true. Leave `allowOpen` off.

| State | Needed |
|---|---|
| Voice off, 10 times, half of them collapsed | SUCCESS, and **[YOU SPEAK]** "What is seven plus five?" is answered |
| Voice on, 5 times | SUCCESS, not pressed, voice stays on |
| Muted, or a task running | Record the result. Voice is never turned off |
| Two starts within 2 seconds | One acts. The other says FAILED, or finds voice already on |
| Start, then Stop within 3 seconds, 5 times | Skydive ends closed and stays closed for a minute |

## Stage 6. Cold start

Only if stage 1 passed for opening. Set `allowOpen` to true.

| State | Needed |
|---|---|
| ChatGPT open, Skydive closed, 10 times | SUCCESS, and a spoken question answered. Record the time |
| Both closed, 5 times | The same |
| Open Skydive yourself 1, 2 and 3 seconds after starting | Your session is never ended and voice is never turned off |
| Start, then Stop at 2, 5, 10 and 15 seconds | Skydive ends closed and stays closed for a minute |
| Put the Mac to sleep a few seconds after starting | Record it. **Voice starting on waking is a fail** |

These tries can find problems. They can't prove the gaps are closed: 15 clean runs still allow a true failure rate near 18%.

## Stage 7. By voice

1. Do stage 2A in [../TESTING.md](../TESTING.md) with a harmless notification shortcut, including the "Stop listening" tests.
2. Point "Hey Sky" and "Stop Skydive" at the real shortcuts.
3. **[YOU SPEAK]** "Hey Sky", then a question: 5 times from open, 5 from closed. "Stop Skydive": 5 times.
4. **[YOU SPEAK]** "Hey Sky" once with the screen locked. **Voice starting is a fail** for daily use.

**Pass:** 9 of 10 questions answered, every stop works, and nothing on the fail list happens.

## Recovery

If "Hey Sky" keeps refusing:

1. Quit Skydive from the Dock, then run **Stop Skydive** once. It should say UNKNOWN, "No Skydive was found", and clear the way.
2. If it says an earlier start may still act, make sure no shortcut is running, then restart the Mac. A restart begins with a fresh set of records.

## Rollback

1. Abort, as above.
2. Delete the voice commands. Restore Voice Control's commands, microphone and mode, then its on or off setting.
3. Delete the **Hey Sky** and **Stop Skydive** shortcuts.
4. Remove only the Accessibility and Automation entries you added, using the names you wrote down. Restore Allow Running Scripts.
5. With no shortcut running, look at the marker files, then remove them:

```bash
ls -R "$HOME/Library/Application Support/Hey Sky"
```

```bash
rm -r "$HOME/Library/Application Support/Hey Sky"
```

**Rolled back when:** saying "Hey Sky" does nothing, and Skydive opens and stops by hand as before.

## Results

| Stage | Result | Notes |
|---|---|---|
| 0 Compile | Passed | December 25, 2026. The first try failed: `records` is a reserved word, so that handler was renamed `recordTools`. Neither script was run |
| 1 By hand | Not done | |
| 2 Menu | Not done | One earlier reading only: "Stop Voice" while connected |
| 3 Dry run | Not done | |
| 4 Stop | Not done | |
| 5 Start voice | Not done | |
| 6 Cold start | Not done | |
| 7 By voice | Not done | One earlier success with a notification only |
| Rollback | Not done | |
