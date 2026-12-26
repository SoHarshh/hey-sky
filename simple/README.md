# The simple launcher

**Status: works on one Mac.** The start script opens and starts Skydive by voice, from every starting state tried. The stop script was improved on December 25, 2026, and the new version has been tested only against a pretend app. For setup, see the main [README.md](../README.md). This page is the design and test record.

"Hey Sky" and "Stop Skydive" are each one Voice Control command, running a shortcut with **one** *Run AppleScript* action. There is no helper app and no time step. It saves two small files: when Stop was last used, and when Start last acted.

| "Hey Sky" finds | It does |
|---|---|
| Voice on | Nothing |
| Skydive open, voice off | Chooses **Start Voice** in Skydive's Session menu, once, then waits for the menu to show voice on |
| Skydive closed, **ChatGPT open** | Opens Skydive, then as above |
| Skydive closed, **ChatGPT closed** | Opens ChatGPT, waits until it is ready, opens Skydive, then as above |
| Anything unclear, late, asleep or possibly locked | Refuses and shows a notification |

"Stop Skydive" cancels a start that is still waiting, asks Skydive to quit, then watches for 5 seconds that it stays closed.

## Why it can be simpler

`candidate-2/` uses record files so that starts and stops can't overlap. This version drops them, because **Start Voice is not a toggle**: the script acts only when that exact item is on offer.

| Case | `candidate-2/` | Simple version |
|---|---|---|
| Two starts at once | The second is refused | Both may act. The second normally finds voice already on, or no Start Voice item |
| Stop during a start | Cancels it through its records | Start checks for a newer Stop before every action. If opening had already been requested, Stop quits Skydive if it appears within 5 seconds |
| After an UNKNOWN | Refuses until Stop | Can be tried again at once |
| Time since the phrase | From the shortcut's first step | From the script's start |

**This is safe only if repeating each action is harmless.** That has to be tested, not assumed. If it isn't harmless, use `candidate-2/`.

Both share these gaps: voice can change, or the Mac can sleep or lock, in the instant before the press; a lock can't be detected with certainty; and "voice on" never proves that Skydive hears you.

## Opening Skydive: the unproven step

**Opening ChatGPT doesn't open Skydive.** ChatGPT and Skydive are opened separately, and nothing is yet known to open Skydive safely. Try these in order, and stop at the first that passes:

| | Route | What we know | Status |
|---|---|---|---|
| 1 | `open -a Skydive` | **macOS knows Skydive by name.** Run once on December 25, 2026, during a live session with voice on: no error, Skydive came forward, and the Session menu still showed "Stop Voice" and "Stop Skydive". Shortcuts' *Open App* picker still offers nothing for "Skydive". **It also started a closed Skydive once, with ChatGPT open.** With ChatGPT closed it is untested | In the script, switched off |
| 2 | `open -b com.openai.sky.dive` | Only needed if route 1 fails when Skydive is closed. Skywake's source uses this identifier. Not confirmed here, and not covered by its tests | One line to change |
| 3 | The Skydive button beside the profile in ChatGPT's sidebar | OpenAI's documented way in. It needs ChatGPT's window, and during a session its label was "Stop Skydive", so a script must press only the closed-state label, which we haven't seen | Not written |
| 4 | Skydive's keyboard shortcut | Documented, and works without ChatGPT's window. OpenAI's pages disagree on whether a second press minimizes or exits | Off, by your decision |

OpenAI's guide says to press the Skydive button **and then the microphone**, so we expected opening not to start voice. **The first cold launch suggests it does:** voice was on about 90 seconds later. If repeats confirm it, opening may be all "Hey Sky" needs when Skydive is closed. How soon it starts wasn't measured.

**While voice connects, the menu still says "Start Voice"** (seen once, for up to about 7 seconds). So after opening Skydive, or if another start has just acted, the script gives voice up to 10 seconds to come on before choosing Start Voice. If someone clicks the microphone by hand and says "Hey Sky" within those seconds, the script can't tell, and could press Start Voice again. What a second press does then is unknown.

**Why not put *Open App: ChatGPT* first in the shortcut?** It would run every time, even with Skydive already listening, and bring ChatGPT to the front. It also can't tell the script when ChatGPT is ready. The script opens ChatGPT in the background, only when needed. The draft shortcut can stay as a note; the final one needs only *Run AppleScript*.

**If no route passes:** open Skydive by hand once after logging in, and leave it collapsed with voice off. "Hey Sky" then only chooses Start Voice. That falls short of both cases above. "Stop Skydive" would also need to choose Stop Voice instead of quitting, which isn't written.

**What that one run doesn't show:** a cold launch, what happens with voice off, how long it takes, or that repeating it is always harmless. It also shows that opening takes the front from whatever you are using. The script opens Skydive only when it finds none, so with Skydive already open it wouldn't do this.

**Seen in the process list on December 25, 2026:** with Skydive open, a separate process named `SkydiveHelper` also runs, and it **kept running after Skydive quit**. The scripts here ignore that exact name. Any other name containing "Skydive" still counts as unclear. `candidate/` and `candidate-2/` don't ignore it, so they might refuse every cold launch.

## Speed

Every wait checks 5 times a second and ends as soon as it can. With Skydive already open there is no added wait. After opening it, the script gives voice up to 10 seconds (`connectLimit`) to start by itself, and ends as soon as it does. If tests show it never starts by itself, that wait is wasted and must be shortened.

**Measured once, Skydive open, voice off:** the microphone came on 2.1 to 4.4 seconds after Start Voice was chosen, and the menu showed voice on within 7.5 seconds. The range is wide because the moment of the press is only known to within 2.3 seconds. The 4-second goal below may not be reachable: Skydive's own connecting time is part of it.

Each run reports its own steps, for example `[Seconds: first look …, ChatGPT ready …, Skydive open …, pressed …, voice on …]`. That leaves out hearing the phrase and starting the shortcut, so the time that matters is measured on video: **from the end of "Hey Sky" to voice showing as on**.

| Case | Goal, not a prediction |
|---|---|
| Skydive open, voice off | 4 seconds |
| ChatGPT open, Skydive closed | 6 seconds |
| Both closed | 12 seconds |

Report the middle and slowest times, with the number of failures beside them. If "ChatGPT ready" takes most of the time, keeping ChatGPT open avoids it.

## Tests

Each step needs your approval. Stop at the first surprise.

### Step 1. Which command opens Skydive?

**End your Skydive session first.** This opens and quits ChatGPT and Skydive, runs none of our scripts, needs no permission and changes no settings. Stay at the Mac, and film the screen with a phone. Each part can be done on its own; **1A is the next test.**

**1A. ChatGPT open, Skydive closed.** Quit Skydive from the Dock and wait 10 seconds. Check that its Dock icon no longer shows as running. Then, once:

```bash
open -a Skydive
```

Claude can run it instead, with read-only process checks around it. It refuses if Skydive is still running or ChatGPT isn't open:

```bash
(
  zmodload zsh/datetime
  apps() { ps -axww -o pid=,lstart=,comm= | awk -v n="$1" '{c = split($0, p, "/"); if (p[c] == n) print "process " $1 ", started " $5}'; }
  [ -z "$(apps Skydive)" ] || { echo "STOP: Skydive is still running. Nothing was opened."; exit 1; }
  [ -n "$(apps ChatGPT)" ] || { echo "STOP: ChatGPT isn't open. Nothing was opened."; exit 1; }
  echo "Helper before: $(apps SkydiveHelper)"
  began=$EPOCHREALTIME
  open -a Skydive
  echo "open finished with code $?"
  while [ -z "$(apps Skydive)" ] && (( EPOCHREALTIME - began < 20 )); do sleep 0.1; done
  printf 'After %.1f seconds: %s\n' $(( EPOCHREALTIME - began )) "$(apps Skydive)"
  sleep 10
  echo "10 seconds later: $(apps Skydive)"
  echo "Helper after: $(apps SkydiveHelper)"
)
```

The process list shows whether and when Skydive starts. **It can't show the window, the menu, or whether voice is on.** Only someone looking at the screen can.

Note the seconds until Skydive shows, and whether the Session menu offers Start Voice or Stop Voice, at once and after 10 seconds. If Stop Voice shows, Skydive is listening and using your allowance.

Only if it reports an error or nothing appears within 20 seconds, try:

```bash
open -b com.openai.sky.dive
```

Use whichever worked from here on. If neither did, stop: routes 3 and 4 need a new decision.

**1B. Both closed.** Quit Skydive, then ChatGPT. Save anything unfinished in ChatGPT first. Wait 10 seconds, then:

```bash
open -g -a ChatGPT
```

Watch for a minute that Skydive **doesn't** open by itself. Then run the command that worked. Repeat once, running it as soon as ChatGPT's icon stops bouncing.

**1C. Repeating it.** Run the command again in each state, 3 times:

| State | Pass |
|---|---|
| Skydive open, voice off | Voice stays off and nothing closes. Coming forward is fine. Seen once already |
| Skydive open, voice on, a new session you don't mind losing | The session carries on. Seen once already |

**1D. Voice.** In the Session menu, choose Start Voice, then Stop Voice, three times. Each must do what it says.

| Record for each case | |
|---|---|
| Did Skydive open? | |
| Seconds from Return to Skydive showing | |
| Was voice on, or did it start within 10 seconds? | |

| Result | Decision |
|---|---|
| Both cases open, and repeating only brings Skydive forward | Go on to step 2 |
| Repeating changes voice, or minimizes or ends the session | `allowOpen` stays off for good |
| Case B works only after a pause | "Ready" is too early. The script needs a better sign, not a longer wait |
| Skydive always opens with voice on | The script may be unnecessary |

### Step 2. Dry run

Make **Hey Sky** and **Stop Skydive** in Shortcuts, each with one *Run AppleScript* action, unchanged. This needs *Allow Running Scripts*, plus Accessibility and Automation when macOS asks. Write down the name shown in each request.

| State | Hey Sky | Stop Skydive |
|---|---|---|
| Voice on | SUCCESS, not pressed | DRY RUN, "open" |
| Open, voice off | DRY RUN, "would press Start Voice" | DRY RUN, "open" |
| Skydive closed, ChatGPT open | DRY RUN, "would open Skydive" | DRY RUN, "not found" |
| Both closed | DRY RUN, "would open ChatGPT, then Skydive" | DRY RUN, "not found" |
| Locked: add a 20-second *Wait* first, run it, lock at once | FAILED | |

The first run may fail as too late while you answer permission requests. Run it again. **If the locked test says DRY RUN, locking isn't detected.** Decide whether to go on.

### Steps 3 to 6. One switch at a time

| Step | Switch on | Pass |
|---|---|---|
| 3 | `allowQuit` | Voice on, 5 times: SUCCESS, and the microphone indicator goes off |
| 4 | `allowPress` | Voice off, 10 times, half collapsed: SUCCESS, and **a spoken question is answered**. Two starts at once, 5 times: voice stays on. Start then Stop within 3 seconds, 5 times: Skydive stays closed |
| 5a | `allowOpen`, with `allowPress` **off** | Cases A and B, 5 times each: Skydive opens once, and the result is DRY RUN, "would press Start Voice", or SUCCESS if voice started by itself. Record the seconds |
| 5b | `allowPress` on again | Cases A and B, 10 times each: SUCCESS, and a spoken question is answered. Two starts at once, 3 times each. Stop at 1, 3, 6 and 10 seconds after starting, each case: Skydive ends closed and stays closed for a minute |
| 6 | Voice Control commands | "Hey Sky" and a question, 10 times in each case: 9 answered. Time each on video. "Stop Skydive", 5 times: all work |

### Before step 6: the existing voice command

Seen in System Settings on December 25, 2026. Nothing was changed.

| Setting | Found | Needed for step 6 |
|---|---|---|
| Voice Control | Off | On, only once steps 1 to 5 pass |
| Microphone | Automatic (MacBook Pro Microphone) | The built-in microphone, chosen by name, so it can't switch |
| "Hey Sky" command | Active, and set to **press a keyboard shortcut** | *Run Shortcut*, with the tested **Hey Sky** shortcut. The menu offers *Run Shortcut* |

**Don't turn on Voice Control while the old command is active.** Saying "Hey Sky" would press those keys instead of running this launcher. Which keys wasn't recorded. If they are Skydive's own shortcut, they could minimize or end a session.

In this order, each with approval: write down the old keys, change the command to *Run Shortcut*, check it, choose the microphone, then turn on Voice Control. Test the phrase first with a shortcut that only shows a notification.

### Undo

Put the "Hey Sky" command back as it was, or delete it if you no longer want it. Delete the "Stop Skydive" command and both shortcuts. Remove the Accessibility and Automation entries you added, and put *Allow Running Scripts* and Voice Control back as they were. These two files are the only things saved; look at the folder, then remove it:

```bash
ls "$HOME/Library/Application Support/Hey Sky"
```

```bash
rm "$HOME/Library/Application Support/Hey Sky/last-stop" "$HOME/Library/Application Support/Hey Sky/last-start"
```

## Results

| Step | Result |
|---|---|
| Compile | Passed December 25, 2026 |
| Reopening with voice on | Once, December 25, 2026: no error, Skydive came forward, "Stop Voice" still offered |
| 1A, first try | December 25, 2026, 15:11: **stopped by its own check; nothing was opened.** The session was reported ended, but the same Skydive process from 13:02 was still running, with its helper. How the session was ended wasn't recorded, so this doesn't yet show that ending a session leaves Skydive running |
| 1A, second try | December 25, 2026, 15:11, ChatGPT open, after Quit from the Dock: **a new Skydive process started within about 0.1 seconds** and was still running 10 seconds later. No error |
| 1A, screen check | Same process, about 90 seconds after opening: Skydive on screen, labelled "Listening". Session menu: "Stop Skydive and Hide Composer", "Stop Voice", "Stop Skydive". **So voice was on.** Our test chose nothing in Skydive, but whether anyone else did, and when voice came on, wasn't recorded |
| Voice off, Skydive open | Seen December 25, 2026, 15:14. Session menu: "Hide Composer", "Start Voice", "Stop Skydive". Voice had gone off by itself or by someone's click in the minute before; our test's Stop Voice found nothing to press, so **Stop Voice is still untested** |
| Reopening with voice off | Once, 15:14:16: no error, same process. **Voice stayed off**, checked at once and about 19 seconds later. The cursor moved into Skydive's text box. So opening is not enough here; Start Voice is needed |
| Start Voice from the menu, Skydive open | Once, 15:15: "Starting voice…", then "Talk or type" with a stop button, and the menu offered "Stop Voice". Timing under Speed. Chosen by Claude's screen control, **not by this script**. The user then spoke to it and it answered "I hear you" |
| Which process used the microphone | macOS listed `replayd`, its own recording service, not Skydive. It began as Skydive connected, so it is probably on Skydive's behalf. If so, `signals/`, which looks for Skydive's own process, would wrongly say the microphone is idle |
| Quitting from the Dock | Once: the Skydive process ended. The helper stayed |
| **Launcher runs** | December 25, 2026, 15:18 to 15:23, from the command line, not from a shortcut or by voice. The user allowed these tests |
| First run | FAILED safely: its clock couldn't be read inside AppleScript's `round`. Fixed |
| Second run | FAILED safely: AppleScript can't read `CGSessionCopyCurrentDictionary`, so the account check always refused. Replaced with the owner of `/dev/console`. `candidate-2/` still has this fault |
| Voice already on | SUCCESS, nothing pressed. 4 runs, first look 0.3 to 0.4 s |
| Skydive open, voice off | SUCCESS twice: menu showed voice on after 2.4 and 1.9 s. In the first, the window still said "Starting voice…" just after that, and was ready a few seconds later |
| **ChatGPT open, Skydive closed** | SUCCESS in all 3 launches: 5.1, 8.2 and 5.9 s until the menu showed. Voice was already on by then each time, so Start Voice was never needed |
| Two starts at once, plus a third, Skydive closed | One Skydive, all three SUCCESS |
| Two starts at once, plus a third, voice off | One pressed; one refused with "Another start is under way"; the third saw voice on |
| Stop 2 s into a launch | Skydive closed and stayed closed for 5 s; the start gave up with "Stop was requested" |
| Stop | SUCCESS every time (5), about 6 s including the 5 s watch |
| Stop Voice from the menu | Once, chosen by screen control: voice went off, Skydive stayed open |
| Voice turning off by itself | Seen twice: once within a minute of "Listening", once after a task ended. Nobody is known to have stopped it, but that wasn't confirmed. If so, "Hey Sky" is needed again each time |
| 1B, **both closed** | December 25, 2026, 15:30. SUCCESS in all 3 launches: 6.9, 3.1 and 3.1 s until Skydive's menu showed, voice already on, Start Voice not needed. The first had connected fully by about 2 s later. The microphone came into use each time. ChatGPT counted as ready after 0.6 to 0.9 s, and that was not too early for Skydive |
| Stop 0.5 s into that launch, before Skydive was opened | The start gave up. Skydive was never opened and stayed closed. Stop itself says UNKNOWN, "No Skydive was found", because it had nothing to quit |
| Switches | Turned on after these passed. Fewer runs than the plan's 5 to 10 each |
| From the Shortcuts app, voice on | December 25, 2026, once, run by the user or their reviewer: SUCCESS, nothing pressed |
| By typed Siri request, voice on | First FAILED, "Skydive's state isn't clear", nothing sent, cause unknown. Later SUCCESS |
| Sky Check, voice on | Once each from Shortcuts, typed Siri, and Shortcuts again: identical, menu readable every time. See [SKY-CHECK.md](SKY-CHECK.md) |
| By Vocal Shortcuts | Several "Hey Sky" tries, no sign of a run. Its picker has no *Run Shortcut*, only Siri Request and Accessibility actions. Findings and next tests: [TRIGGER-TESTS.md](TRIGGER-TESTS.md) |
| By Voice Control | **"Open Sky" and "Hey Sky" both ran the shortcut**, with voice already on: SUCCESS, nothing pressed, first look 0.2 s. Mac microphone. Through AirPods: "Open Sky" 1 of 1, "Hey Sky" unreliable. In its default mode it also typed ordinary speech into another app. In Command mode, one ordinary phrase wasn't typed and "Open Sky" still worked. **Launching a closed Skydive by voice, ChatGPT open: worked once**, voice on. **Both closed: worked twice**, 4.1 s until Skydive was open in the one timed. "Hey Sky" repeats: 2 of 3 |
| `start-next.applescript` | Tested against a pretend app only (see [STATUS.md](../STATUS.md)); never run with Skydive; switched off. Names the step and error when unclear, looks again within its limits, and checks it can read menus before opening anything |
| New `stop.applescript`, pretend app | December 25, 2026: all 16 cases passed, including stops at 8 moments of a launch and a new start during the watch. With real Skydive, only a dry run: it found it and quit nothing. Details: [STATUS.md](../STATUS.md) |
| Asleep, locked, more than 10 runs each | Not done |
