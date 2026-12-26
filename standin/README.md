# Stand-in test for the candidate scripts

**Status: source for review. No test has been run.** The first version was built once, on December 25, 2026. It had the name problem described below, so don't run it. The current source has never been built, and its `run` refuses that older build.

It runs copies of the candidate scripts against **Tandem Test**, a pretend app with a Session menu. Real Skydive, ChatGPT and your microphone are not involved.

| File | What it is |
|---|---|
| `TandemTest.swift` | The pretend app |
| `Info.plist` | Its base name, "Tandem Test", and identifier, `local.scripttest.tandem`. Each build adds a random ending to both |
| `run_tests.py` | Makes the copies, builds the app, runs the cases, cleans up |

## How it stays separate

| Concern | What it does |
|---|---|
| Real Skydive | The copies look only for the pretend app's name. `run` also refuses to start while a program named Skydive is running |
| Other apps | See "Acting on the wrong app" below |
| The candidate | Only read. Its checksum is saved with the results. `run` refuses if the candidate, this folder's source or the built files have changed since the build |
| Real records | The copies write to `standin/build/records`, not `~/Library/Application Support/Hey Sky` |
| Network, microphone | None used in the source. This rests on reading the code; macOS isn't told to block them |
| Staying behind | No schedule, login item or saved settings. The pretend app quits by itself after 3 minutes |
| Stopping programs | It force-quits only programs inside `standin/build`, matched by full path, and scripts it started itself |

The copies differ from the candidate in the app names, records folder, notification titles, action switches and the path checks below. The build stops unless each of those lines is found exactly once, and saves every difference in `standin/build/copies.diff`.

**One step is skipped:** opening ChatGPT. The copies look for Finder instead, which is always running and is only looked for.

## Acting on the wrong app

**The risk in the first version was real but unlikely.** Its copies found, opened, pressed and quit an app by the plain name "Tandem Test". Another app with that name, or an old copy of this one, could have been opened or asked to quit. A press was less likely, since it also needs a Session menu with one Start Voice item. Skydive was not at risk, because its name differs.

| Safeguard | If it doesn't hold |
|---|---|
| Each build gets a random name and identifier, such as "Tandem Test 3f9a1c2b7d4e" | |
| Before every case, no other program may have that name, and the source and build must be unchanged | The whole run stops |
| Opening uses the app's exact path, not its name | macOS reports an error; nothing opens |
| Just before a press, the process must be running from that exact path | No press |
| Quitting uses the exact path, and only if that program is running | No quit |

**What it costs:** the candidate opens and quits Skydive *by name*, so this no longer tests that step. Only a supervised test with Skydive can.

**What remains:** a tiny gap between each check and the action. With a random name, another app would have to take the same process ID within it.

## Plan

Do these from the project folder, one at a time, each after your approval.

### 1. Build

Safe for a live session as far as I can tell: it compiles files and opens nothing. It replaces the older build. Needs Apple's developer tools, which are already on this Mac.

```bash
python3 -B standin/run_tests.py build
```

Then read `standin/build/copies.diff`.

### 2. End your own Skydive session

The tests bring Tandem Test to the front, and Skydive could see or react to that.

### 3. Run

macOS will ask to let **Terminal**, or whichever app runs the command, use Accessibility and control System Events and Tandem Test. The first run may fail while you approve these; run it again. **These permissions cover everything that app runs,** so remove them afterwards.

```bash
python3 -B standin/run_tests.py run --session-ended
```

Expect a small window, notifications titled "TEST", and roughly ten minutes. That time is an estimate. It stops at the first failure. Some notifications mention Skydive, because the candidate's wording is kept.

### 4. Read the results

`standin/build/results.txt` has one line per case. `standin/build/kept` has each case's log and records.

### 5. Clean up

```bash
python3 -B standin/run_tests.py clean
```

Then remove the Accessibility and Automation entries you approved in System Settings. Each new build has a new name, so macOS may ask again and leave more than one entry. macOS may remember the name "Tandem Test" for a while after the app is deleted.

## Cases

| Must pass | Checks |
|---|---|
| Dry runs, 2 cases | Nothing is pressed or opened |
| Stop, 3 cases | Quits the app, doesn't open a closed one, and says FAILED if the app refuses |
| Start with the app open, 4 cases | One press when voice is off, none when it is on or unclear, and one press from two starts at once |
| Cold start, 4 cases | One launch and one press, a slow menu, voice already on, and the app opened by someone else first |
| Stop during a cold start | Six moments between 0.5 and 10 seconds. The app must end closed |
| Recovery, 2 cases | After a press with no effect, and after a start is killed partway |

| Known gap | What it shows |
|---|---|
| Voice changes just before the press | The press turns voice **off**. The script says UNKNOWN |
| The menu is out of date | The same |

Known gaps are reported as **GAP**, never as a pass.

## What this can prove

- The real script text runs, and reads and presses a menu in another app.
- The records allow only one start and survive the crashes tested, on a real disk.
- SUCCESS, FAILED, UNKNOWN and DRY RUN match what really happened to the pretend app.
- The two gaps have the effect we expect when they happen.

## What it can't prove

- **Anything about Skydive:** its menu names, whether its menu is up to date, what a press does, whether it opens or quits by name, what opening it again does, or whether quitting ends its process.
- **Opening again during a live session.** The pretend app only logs that. The real answer needs a throwaway Skydive session.
- That every timing is safe. It tries a few moments, not all of them.
- That Shortcuts behaves the same. These run from Terminal, with different permissions.
- Hearing "Hey Sky", Skydive hearing you, sleep, a locked screen, AirPods or commands out of order.
- Opening ChatGPT.

The pretend app and the scripts share an author, so both could contain the same wrong assumption about Skydive.
