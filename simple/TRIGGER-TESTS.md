# Voice trigger: findings, fix and tests

**Status, December 25, 2026:** with Skydive already listening, saying "Open Sky" or "Hey Sky" works through **Voice Control** and the Mac's own microphone. "Open Sky" also worked once through AirPods. Launching a closed Skydive by voice worked once with ChatGPT open. With both closed, it worked twice.

## Current setup, December 25, 2026

| | State |
|---|---|
| Voice Control | **On**, microphone Automatic, showing AirPods. "Command mode" was recognized after switching back |
| Phrases | "Open Sky" and "Hey Sky", each running the Hey Sky shortcut directly |
| Vocal Shortcuts | Off. The retrained "Hey Sky" is still saved |
| Temporary result notification | Removed. **A successful start now shows no message;** the script still shows one when something goes wrong |
| Voice Control's recognition sound | Off, as before |

**User's report, December 25, 2026, after switching back:** "It works perfectly when I say Open Sky." Which apps were open at the start, how many times it was said, and the microphone weren't established, so this isn't counted as a launch from closed or as a success rate.

**User's report on launching from closed, December 25, 2026:** asked whether "Open Sky" opens Skydive with voice on when both apps are closed, the user replied, "Yeah, it does. I checked it." This is their own check, not an independently observed test. The number of tries, the timing and the microphone weren't given.

**No launch from closed has been independently observed since switching back.** The earlier passes used the same route, but not necessarily the same microphone.

## Where each route stops

| Route | Heard | Ran the shortcut | Script read the menu |
|---|---|---|---|
| Play in Shortcuts | n/a | Yes | Yes |
| Typed Siri | n/a | Yes | Launcher: refused once, later SUCCESS once. Sky Check: yes |
| **Voice Control, "Open Sky" and "Hey Sky"** | **Yes** | **Yes** | **Yes: voice on, first look 0.2 s** |
| Vocal Shortcuts, both phrases, before retraining | No sign | No sign | Never reached, as far as we could see |
| Vocal Shortcuts, "Hey Sky", after retraining | Yes, once | No sign | No sign |

**Known:** the same script worked as soon as the trigger changed. So the script didn't cause the silence with Vocal Shortcuts; that route stopped before any visible sign of Siri or the script.

**Not known:** whether Vocal Shortcuts missed the phrase or didn't pass it on, why typed Siri was refused once, and how often Voice Control hears either phrase. "Hey Sky" was unreliable in earlier tries, so **use "Open Sky" first** and keep "Hey Sky" as a second command.

### AirPods, voice already on

Voice Control's microphone was on Automatic, which had picked AirPods Pro.

| Said | Seen |
|---|---|
| "Show numbers", "Hide numbers" | Recognized |
| "Open Sky", once | Hint and SUCCESS |
| "Hey Sky", first two tries | Nothing |
| "Hey Sky", a later try | SUCCESS afterwards. The hint was missed while switching spaces, so which words caused it isn't certain |

This favours "Open Sky", but it's far too few tries to give a success rate.

### Dictation into another app: it happened

With Claude's message box focused, Voice Control typed a normal spoken sentence into it. It was cleared without being sent. So in the default mode, anything said near the Mac can be typed into whatever is focused, not only into Skydive.

### Command mode, through AirPods, voice already on

One try of each, with an empty Claude message box focused:

| Said | Seen |
|---|---|
| "Command mode" | Recognized |
| "purple banana" | Nothing typed |
| "Open Sky" | Hint and SUCCESS |

So once each, Command mode kept ordinary speech out and our command still worked. Other commands are still active, and weren't tested.

## The fix

**1. Trigger: use Voice Control > Run Shortcut > Hey Sky.** It leaves Siri out. Keep Vocal Shortcuts off, so one phrase can't start two routes.

**2. Use Command mode: a partial safeguard that passed one try.** Say "Command mode" to switch.

| | Command mode |
|---|---|
| Ordinary speech typed into the focused app | Stopped, once. Apple says [words that aren't commands are ignored](https://support.apple.com/guide/mac-help/use-voice-control-commands-mh40719/mac) |
| Built-in commands said in conversation, such as opening an app or pressing a key | **Not stopped** |
| Ordinary words misheard as a command | **Not stopped** |
| "Open Sky" said in conversation | **Not stopped.** Harmless if Skydive is already listening |
| Our own "Open Sky" command | Worked, once |
| Staying on after Voice Control or the Mac restarts | Apple's page doesn't say. Check for its icon each time |

To reduce what's left, turn off [built-in commands you don't use](https://support.apple.com/guide/mac-help/customize-voice-control-mchl9899c8a5/mac), starting with any that press keys, click or open apps. That's a settings change for the user to decide. Until all this is tested, don't leave Voice Control on with an unsent message focused.

**3. Script: [start-next.applescript](start-next.applescript), for review.** Compiles, never run, switched off. The current script treats some brief unclear readings as final. During a launch, that could report a problem while voice is coming on. It hasn't been seen in 6 launches by hand, so this is prevention, not the proven cause of anything. The new version keeps looking within its time limits, says which step failed, and still acts only on a clear ON or OFF.

**Don't swap it in yet.** The shortcut's current script passed launches by hand. Changing the script and the trigger together would hide which one caused a problem.

## Handoff: launching from closed

**C1 passed once, December 25, 2026, 16:03.** The user reported that it launched. A read-only check 20 seconds later agreed:

- Skydive started at 16:03:08, the same second the launcher saved its start time. The launcher saves that just before opening Skydive, so this was a true closed start.
- ChatGPT had been open since 15:31, so **this was C1, not C2**.
- The Session menu offered "Stop Voice", so voice was on.
- Not recorded: the notification's words, the hint, the seconds from the phrase, whether Skydive answered, and which microphone was used.

**C2 passed once, December 25, 2026, 16:07.** The user reported that it launched, and that they switched voice off themselves afterwards. A read-only check 30 seconds later found:

- ChatGPT started at 16:07:10 and Skydive at 16:07:11, the same second as the launcher's saved start time. Both were closed, and the launcher opened them.
- **Voice was off by then:** the menu offered "Start Voice" and the window showed its idle box.
- The launcher didn't choose Start Voice, or its saved time would be later. Voice came on by itself, as in every launch by hand.
- Not recorded: the notification's words, the seconds from the phrase, and whether Skydive answered a question.

**C2 passed again, 16:15, with timings.** The notification said SUCCESS, "ChatGPT ready 1.3" and "Skydive open 4.1" seconds. Both apps started at 16:15:49, the same second as the launcher's saved start time. The user had been asked to say "Hey Sky", but nobody recorded which phrase started it.

**"Hey Sky" repeats, Skydive already listening:** 2 of 3 worked, with the hint and SUCCESS. The other was misheard: Voice Control suggested "Open FaceTime" and "Click FaceTime", and nothing ran as far as could be seen. The microphone wasn't recorded.

**"Hey Sky" works if the last pop-up has gone first.** Reported by the user after more repeats; no count was given. So some earlier misses may have come from repeating it too soon. That's likely, not proven. **The phrase isn't settled yet.**

**Partial batch, voice already on, microphone not confirmed.** Earlier pop-ups had cleared before each "Hey Sky" try.

| Try | Said | Seen | Counts as |
|---|---|---|---|
| 1 | "Hey Sky" | Hint after about 4 s, then SUCCESS | Heard |
| 2 | "Hey Sky" | Nothing for about 9.6 s, then the next try began | Inconclusive |
| 3 | "Hey Sky" | "Open FaceTime" and "Click FaceTime" after about 6 s | Missed |
| 4 | "Hey Sky" | "Try: Open Sky" after about 2 s, then the user said "Open Sky" | Inconclusive |
| A | "Open Sky" | A SUCCESS notification, not certainly from this | Inconclusive |
| B | "Open Sky" | Hint after about 1 s and a new SUCCESS, with the last notification still showing | Heard |

- **"Hey Sky":** 1 heard and 1 missed here. With the earlier 3 repeats, 3 heard and 2 missed. Both misses suggested FaceTime.
- **A leftover pop-up doesn't explain try 3,** because it had cleared. So the pop-up tip above isn't the whole story.
- **"Open Sky" looks better and faster,** from very few tries.

**Can "Hey Sky" be retrained?** Only in Vocal Shortcuts, where [you repeat the phrase aloud](https://support.apple.com/guide/mac-help/use-vocal-shortcuts-mchlf4548bb6/mac). That's a separate feature and isn't the route being used. A Voice Control command's phrase is [typed](https://support.apple.com/guide/mac-help/customize-voice-control-mchl9899c8a5/mac); Apple's pages describe no way to train it. Voice Control's [Vocabulary](https://support.apple.com/guide/mac-help/use-a-custom-vocabulary-mchl3eb7b79a/mac) can record how a word is said, but Apple describes it for entering words correctly and doesn't say whether it affects commands.

**To repeat either test:** needs the user present, **ends the live Skydive session**, and uses the allowance until Skydive is quit. Keep the setup that just passed: the same AirPods, Command mode and the shortcut's current script. Only the closed state should be new.

**Before**

- [ ] The session is finished, and nothing is running or half-typed in ChatGPT
- [ ] The Command mode icon is showing, and the result notification is still in the shortcut
- [ ] A phone is ready to film the screen

**C1. ChatGPT open, Skydive closed**

1. Right-click Skydive in the Dock and choose **Quit**. Wait 10 seconds.
2. Click an empty part of the desktop and start filming.
3. Say **"Open Sky" once**. Wait 30 seconds without repeating it.
4. Fill in the table.

**C2. Both closed.** Only if C1 passed.

5. Quit Skydive, then ChatGPT. Wait 10 seconds.
6. Do steps 2 to 4 again.

| Write down | C1 | C2 |
|---|---|---|
| Hint shown? | | |
| Seconds from the end of "Open Sky" to "Talk or type" or "Listening" | | |
| The notification, word for word | | |
| Anything else typed or opened? | | |

**Pass:** Skydive is listening within 30 seconds, the notification starts with SUCCESS, and its timings include `Skydive open`, plus `ChatGPT ready` for C2. Without those timings, it wasn't a closed start.

**If it fails, stop and note which:**

| Seen | Meaning |
|---|---|
| No hint, nothing opens | Probably not heard. Say it once more, and note that you did |
| Hint, but no notification in 30 seconds | Heard, but the shortcut didn't run or finish |
| FAILED or UNKNOWN | It ran. The exact line decides whether the new script is needed |
| SUCCESS, but Skydive isn't listening | The menu and the real state disagree |
| A permission request | Write down the app's name, and don't click yet |

One pass each shows it can work, not that it's reliable.

## Retrained Vocal Shortcut: isolated test

**Status, December 25, 2026:** at the user's request, the Vocal Shortcut "Hey Sky" was deleted and recreated with the Siri request "Run Hey Sky shortcut". macOS accepted three spoken samples and showed Action Is Ready. **That shows it was saved, not that it works.** It hasn't been tested since. Vocal Shortcuts is off for now, Voice Control is on, and Improve Assistive Voice Features is off. This doesn't change the Voice Control command.

**Result, one try, Skydive already listening:**

- V1: typed Siri gave SUCCESS.
- V2: with Voice Control off, "Hey Sky" showed a "Hey Sky" pop-up after about 1.5 seconds. No Siri and no result notification followed within 15 seconds.
- **So the phrase was heard, but there was no sign that the shortcut ran.** The likely break is between Vocal Shortcuts and Siri. Why is unknown, and one try can't show whether it always happens.
- The user prefers the Voice Control route, so testing stopped here. V3 wasn't done.

**The steps, if it's ever tried again.** With the user's approval to switch the two features, and Skydive still listening:

**V1. Check the Siri step without voice.** Type "Run Hey Sky shortcut" to Siri once. The launcher was refused once this way and hasn't been retried since.

- SUCCESS: go to V2.
- Anything else: stop and copy it. Voice can't work through Siri until this does.

**V2. Voice, with only Vocal Shortcuts on.**

1. Turn Voice Control **off**, then Vocal Shortcuts **on**.
2. Click an empty part of the desktop. Leave the result notification in the shortcut.
3. Say "Hey Sky" 5 times. Wait 15 seconds after each, and for the last notification to go.

| Seen | Meaning |
|---|---|
| Siri appears, then SUCCESS | The whole route works |
| Siri appears, then FAILED or nothing | Heard and passed on; the problem comes later |
| SUCCESS without Siri appearing | It works. Siri may just not show itself |
| Nothing, all 5 times | Not heard, or not passed on. Do V3 |

**V3. Only if V2 is silent.** Skydive may be competing for the microphone. When the session is finished anyway, quit Skydive, check for the orange dot, and say "Hey Sky" 3 times. This would be a real launch. If it's still silent, stop using Vocal Shortcuts.

**Choosing:** use Vocal Shortcuts only if it matches Voice Control in a 10-try count, including launches from closed. Its advantage would be that it doesn't type or obey other commands while you talk to Skydive.

**After the test:** turn Vocal Shortcuts off, then Voice Control back on, and say "Command mode" again. Never leave both on: one "Hey Sky" could start the shortcut twice. Delete the route you don't keep.

## Cleanup

**Straight after the test**

1. Quit Skydive. This stops the microphone and the usage.
2. Reopen ChatGPT if you want it.
3. Say **"Dictation mode"** if you want Voice Control's normal mode back. Then turn Voice Control off, as it was before these tests.
4. Delete the video once the times are written down.

**Once the results are settled**

5. Remove the temporary *Show Notification* step. The script still shows its own message when something goes wrong.
6. Delete the *Sky Check* shortcut.
7. Keep one route: leave Vocal Shortcuts off, and delete its two phrases and the disabled Voice Control command.
8. Review Accessibility. Shortcuts was needed to run it by hand. `assistant_service` was for the Siri route, so it can be turned off if that route is dropped. Leave Dictation on for now: Voice Control's runs appear to use it, though that's inferred from timing. Test "Open Sky" again after any change.

**To undo everything:** also delete the "Open Sky" and "Hey Sky" voice commands and the Hey Sky shortcut, turn off the Accessibility entries added for this, and remove the two saved times as shown under Undo in [README.md](README.md).

## After that

| | Test | Pass |
|---|---|---|
| C3 | In Command mode, ask Skydive aloud "What's two plus two?" | It answers. Nothing is typed, and no other command runs |
| C4 | From both closed, "Open Sky" 10 times | At least 9. Note every miss |
| C5 | An hour of normal use without the phrase | Skydive never opens by itself; note every other command that runs |
| C6 | C1, C2 and C4 again with the Mac's microphone | The same |
| C7 | "Hey Sky" 10 times, if still wanted | At least 9. Otherwise keep only "Open Sky" |

## Later

- **AirPods.** Voice Control has a [microphone choice](https://support.apple.com/guide/mac-help/change-voice-control-settings-spc002/mac), Automatic or one device. "Open Sky" worked once through them; launching from closed and reliability are untested.
- **Asleep or locked.** Untested. The script refuses if it thinks the Mac is locked.
- **Another supported route:** say "Siri", then the shortcut's name ([Apple](https://support.apple.com/guide/shortcuts-mac/run-shortcuts-with-siri-apd07c25bb38/mac)). Apple also documents [Siri with AirPods on a Mac](https://support.apple.com/guide/airpods/use-siri-devc2c0f438a/web). It would avoid Voice Control listening during conversations, but adds a word, and the launcher's one typed Siri run was refused.
- **Voice Control's cost:** standard Dictation isn't available while it's on.
