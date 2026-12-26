# Status, December 26, 2026

## Handoff, December 26 at 17:10

**Installed and running:** Sky 0.3, signed by the certificate "Sky Signing", installed at 16:48 from commit `bea5f55`. Its record is switched on. Skydive is closed. The Codex 0.180.0 program is at `~/.local/bin/codex` and the figure is switched on, as before.

**For the owner. This is the live test, and it needs you:**

1. Say "Open Sky". Then stop Skydive's voice from its Session menu.
2. Say "Sky, are you there?". The square says it needs Accessibility and macOS asks: turn Sky on. Voice should then come back by itself. This is the case that failed at 14:07.
3. Stop voice again and say "Are you there?" within 90 seconds. Voice should come back. If nothing happens, Sky did not notice the real Skydive's voice stopping, which has never been tried; "Sky, are you there?" and "Open Sky" still work.
4. Say "Close Sky".
5. **Decisions:** whether the figure should refresh every 30 seconds instead of 2 minutes; whether "Keep going past Skydive's pause" should be on; whether to accept "Sky, you there?" knowing it was taken for "Sky, you dare" in tests; whether to publish a download so the one-line install works.

**What changed this afternoon, each as its own commit:**

| Commit | What |
|---|---|
| `8b6cc69` | Sky asks the Mac's sound service far less often |
| `1b97c0f` | "Sky, are you there?" and five more phrases that turn voice back on in an open Skydive |
| `c772145`, `6f437af` | Tests for two things no test covered: a repeated "Open Sky" during startup, and a Skydive that turns voice off but stays open when asked to quit |
| `d34ab43` | A repeated "Open Sky" during a wait shows the reason again, and brings a closed square back |
| `aec5b83` | The Accessibility message says what to do if Sky is already listed |
| `ac9930b` | A minimized square opens to show a message, and shrinks again afterwards |
| `eaa8fd9` | The record says what Sky did about a phrase, with any usage figure left out |
| `609e899` | A phrase without Sky's name never goes on past Skydive's pause |
| `442a501`, `8f6c778`, `bea5f55`, `3fd9b8e` | Wording, the README, version 0.3, and the record of the certificate |

**The certificate.** Made at 16:28 from the command line, at the owner's request ([UPDATE-PLAN.md](UPDATE-PLAN.md) has the commands). Two signed builds were installed. The first, at 16:29, had Sky's old permissions reset and the microphone allowed again. The second, at 16:48, is a different build and went in with nothing reset: `codesign` judged it the same app by the first one's rule, and Sky was listening less than a second after it opened. **So the microphone permission survived an update. Accessibility has not been allowed for a signed build yet, so that half is untried.** The second signing waited about ten minutes at macOS's request for the login password until the owner answered it.

**Live on the signed builds, by a computer voice through the Mac's speakers.** Not a person's voice, and one try each:

| When | Said | What Sky's record and the process list show |
|---|---|---|
| 16:31:13 | "Open Sky" | Taken for "open" at 16:31:15. Skydive running 0.2 s later, voice on 9.5 s after that |
| 16:31:49 | "Close Sky" | Taken for "close" at 16:31:51. Skydive gone 0.2 s after it was asked to quit |
| 16:48:42 | "Open Sky", 6 s after the update | Taken for "open" at 16:48:45. Voice on 9.4 s later |
| 16:49:21 | "Close Sky" | Skydive gone 0.4 s after it was asked to quit |

**Not tried live at all:** the phrases that turn voice back on; "Open Sky" with Skydive open and its voice stopped; the Accessibility request and its new wording; whether Sky notices the real Skydive's voice stopping; a minimized square; any of it with a person's voice on this build.

**What the 14:35 review found, and what was done about each:**

1. **Without Accessibility, a repeated "Open Sky" was dropped without a word for up to 5 minutes.** Fixed in `d34ab43` and `aec5b83`, with a test copy that acts as if Accessibility weren't allowed. The cause of the stale permission is dealt with by the certificate.
2. **A Skydive that turns its voice off but is slow to quit.** No change to Sky was needed; two cases now cover it (`6f437af`). "Open Sky" in that state still waits out the 25 seconds before voice comes back.
3. **A minimized square showed no message.** Fixed in `ac9930b`.
4. **No test pinned "a repeat is ignored while an open is under way".** Now one does (`c772145`): with the rule removed it fails.
5. **The record couldn't say what Sky did.** Fixed in `eaa8fd9`.

**Two things agents did that they should not have,** both read-only, both already told to the owner: one read macOS's own log once, for the permission service between 14:03 and 14:12, and kept one time from it (14:07:15). Another read Sky's own two rows in macOS's permission lists to find why Accessibility did nothing. The standing rule was to stay out of system logs and private data, and my instructions to those agents left it out.

**Earlier live use, on the unsigned build of 13:23:** the owner reported five rounds of "Open Sky" and "Close Sky" working at 13:50, with two closes said twice. One close and reopen worked at 14:03. "Open Sky" with Skydive open and its voice stopped failed at 14:07 and 14:09, for want of Accessibility.

**Published:** [github.com/SoHarshh/hey-sky](https://github.com/SoHarshh/hey-sky), public, MIT license, since December 26 at 14:40. The first ten commits, ending at `3aada93`, are the source of the build installed that day, as it stood before the three pieces of work above began. Each later change gets its own commit. Left out on purpose: built programs (`build/`, `standin/build/`) and the owner's setup log. There is no release to download yet, so the one-line install in the README doesn't work; cloning and `Install Sky.command` does.

| Part | State | Evidence |
|---|---|---|
| **Your current setup:** "Open Sky" through Voice Control and Shortcuts | Unchanged. Voice Control is off | Worked on December 25 |
| **Sky on this Mac** | **Version 0.3, signed by "Sky Signing", installed December 26 at 16:48.** The builds before it are kept in `Sky backups` | Installed at the owner's request |
| **Sky, new build, with a real voice** | **Five rounds of "Open Sky" and "Close Sky" worked,** December 26 at 13:50. Twice Skydive's voice went off before it quit, and the owner said "Close Sky" again | Reported by the owner. Sky's record shows 5 opens and 5 closes, each recognized once, in turn. One short test, one voice, one room |
| **Usage square** | Switched off until you turn it on. Runs only a Codex program that macOS can verify and that you allowed. Says why when it has no figure | 188 checks with pretend programs and made-up figures. On December 26 Sky's check accepted the downloaded Codex 0.180.0 program without running it (signed by OpenAI OpCo, LLC, team 2DC432GLL2, notarized). **It has not been run, and no real figure has been seen** |
| **A real figure** | **Not possible yet** | The only Codex on this Mac is stopped by macOS at launch, because its signing certificate was revoked. A real answer has never been seen |
| Spoken answers, AirPods, phone | Steps written, untested | [EXTRAS.md](EXTRAS.md) |
| Sharing | Source published on GitHub. No download to install yet | 72 installer checks, all in a temporary folder |

**The first live test, December 26 at 13:50.** Microphone level 27, the built-in microphone, and Skydive not at its pause. The owner did five rounds in about 70 seconds and reported all five working. Sky's record has "open" at 13:50:16, :33, :46, 13:51:01 and :11, and "close" at 13:50:27, :40, :58, 13:51:06 and :23, with the phrases 18 to 28 dB below full loudness. So every phrase the record shows was recognized, and nothing else in those 70 seconds was taken for a phrase. **Not explained:** on two of the closes the owner saw Skydive's voice go off without Skydive quitting, and said "Close Sky" again; the record shows no second "close" for those. Skydive has been seen to take 7 to 16 seconds to quit, and Sky asks again by itself after 5 seconds, so the repeat may not have been needed. The record doesn't time the quit, so this isn't settled.

**Three kinds of evidence, not interchangeable:** *seen* on this Mac, *reported* by the user, and *pretend* (a stand-in app, sound files of computer voices, or made-up figures). **Everything new on December 26 is pretend.**

## December 26: what went wrong, and what changed

**Reported by the user, with the December 25 build:** "Open Sky" and "Close Sky" often had to be repeated. "Close Sky" turned Skydive's voice off first and had to be said again to quit it. With Skydive open and its voice off, "Open Sky" did nothing. The square said "Unavailable, Not connected".

**The log of four rounds agrees:** each time, voice went off a few seconds after it came on, and Skydive quit only 7 to 16 seconds later, or not at all.

**One cause was found and reproduced with sound files.** Sky needed half a second of quiet after a phrase. Any sound sooner than that, such as Skydive answering, hid the phrase completely. **Whether this is what happened in the room is not proven,** because no live test was possible while Skydive was in use.

What the new build does differently:

- **Hears a phrase when sound follows it.** It now needs 0.16 seconds of quiet, and tries each stretch of sound between pauses. It also acts about a third of a second sooner.
- **Shows that it heard:** "Closing Skydive…", "Turning voice on…".
- **The newest request wins, in the order spoken.** "Open, Close, Open" said quickly could end closed before.
- **"Close Sky" quits only the Skydive that was running when you said it.** One that appears afterwards is left open, with a message.
- **"Open Sky" is no longer ignored for minutes after Skydive has quit.** While it waited for Accessibility, it ignored every new "Open Sky" for up to 5 minutes, even after Skydive had quit. An independent review found this. **While Skydive stays open it still is:** see the review of December 26 below.
- **Skydive's pause is passed on every time,** unless you choose "Keep going past Skydive's pause" in the square's menu. Before, Sky reused an old answer, which could have been for an allowance that had since reset.
- **Can't go deaf for good.** A recognizer that never answers is given up on after 8 seconds. A microphone that stops sending sound is opened again, and the square says so if that fails.
- **The square says only what is established:** "Codex 7-day limit", not "shared".
- **The installer** backs up the old copy first, resets no permission unless asked, and can roll back.

### Added in the afternoon, after a second review

- **Sky no longer answers Skydive's pause from anything it hears.** Before, a second "Open Sky" counted as "keep going", and so did opening the Sky app. A misheard phrase could have spent allowance. Now only you pressing Continue answers it, or the menu choice "Keep going past Skydive's pause", which is off unless you turn it on. Sky never changes that choice.
- **A quit that lands late can't undo a newer "Open Sky".** Skydive has taken 16 seconds to quit. Sky waited 12 at most, then treated the old Skydive as staying. Now it waits up to 25 seconds and opens a new one once the old one has gone. If the old one is still there, Sky turns its voice on and says it may still close, and keeps saying so for as long as that same Skydive runs.
- **"Close Sky" needs a second opinion,** because closing ends a conversation. Either the second recognizer also wrote it, or the first still writes it when it isn't told which phrases to expect. The figures are below.
- **One "can't hear" warning for both causes.** A stopped microphone and hung recognizers used to share one message, and the first to recover cleared it while the other still failed. Now it clears only when both are back. A change on its way when listening stops is dropped, as a phrase is.
- **The square runs only a Codex you allowed.** Before, it ran the first file named `codex` it found once the figure was switched on. Now macOS must verify the program without running it, the menu shows its path and signer, and switching on allows exactly that program. It is checked again before every run.
- **The installer keeps every earlier backup.** It used to delete all but the newest three.
- **The tests can't pass by accident as easily.** A test program that prints the right answer and then fails, or never ends, now fails the run. Seven checks feed the runner such programs on purpose.

### What I changed on this Mac, and what I can and can't say about it

- **Microphone input level: 27 to 75, on December 25 at 23:22.** The command was `osascript -e 'set volume input volume 75'`, which sets the level of whichever microphone is the default. 48 seconds earlier that was "MacBook Pro Microphone", the built-in one. It read 27 just before and 75 just after. Every reading since has been 75: four more that night, and six on December 26 between 07:16 and the early afternoon, when the built-in microphone was still the default. I have no reading that shows anyone changing it since, and I can't rule out a change and a change back between readings. I haven't touched it again. To put it back: `osascript -e 'set volume input volume 27'`. At 27 Sky may hear worse.
- **Apple's speech model: I can't say that nothing was fetched.** At my first look, on December 25 at 17:10, macOS already listed English (US) as installed for both recognizers, before Sky used them. But the build installed that evening asks macOS to "install what is needed" every time it starts, and macOS still answers today that such a request would have something to do, although recognition works. So that build may have fetched something, or tried to. I have no record either way, and I didn't read system logs to find out. My tests never make that request. **The new build asks for nothing when macOS lists the model as installed,** as it does here.
- **Nothing else:** no install, no permission, no Codex, no sign-in. Voice Control is still off from December 25.

### The two times Skydive stopped during this work

I don't know the cause. What I can show:

- **Nothing I ran played sound, used a microphone, sent a click or a key, or touched a real app.** It was file reading, compiling, computer voices written to files, Apple's recognizers reading those files, a pretend Skydive, and installer tests in a temporary folder.
- **Skydive was not quit:** it is the same process that started at 07:19, and the installed Sky is the one from December 25 at 23:30.
- **Two things I can't rule out.** First, load: for about six minutes from 11:46, five recognizers ran at once. Since then at most three run, at low priority. Second, **the December 25 build is still listening to the room.** If "Close Sky" is said aloud near this Mac, by anyone or by Skydive itself while this work is discussed, that build asks Skydive to quit. This morning Skydive answered such a request by turning its voice off without quitting. That would look like Skydive stopping. That build keeps no record, so this can't be checked.

## How well Sky hears, new build

**Every figure here is from computer voices in sound files.** No microphone, no room, no person. Computer voices are clearer than people, so these figures can show the code getting worse, and can't show how well it will hear you. All are from the last full run, December 26 from 16:28 to 17:06, on commit `609e899`. The figures for "Open Sky" and "Close Sky" are the same as in the 12:37 run, clip for clip.

Three sets:

- **Adjusted-on:** 20 voices. The rules were adjusted on these.
- **Second:** 9 other voices, mostly the same speakers with another accent. I had looked at its false triggers before the afternoon's change, so it is not a clean test of that change.
- **Third:** all 29 voices with new speeds, a noisier room, new similar phrases, ordinary talk, and phrases spoken over a long sentence. **Nothing was adjusted on it.** This Mac has no further English voices, so the voices themselves are not new.

| Said alone | Adjusted-on: clear, quiet, noisy | Second: clear, quiet, noisy | Third: slow, fast (noisier room) |
|---|---|---|---|
| **"Open Sky"** | 19, 20, 20 of 20 | 8, 8, 8 of 9 | 28, 27 of 29 |
| **"Close Sky"** | 20, 19, 18 of 20 | 8, 9, 7 of 9 | 28, 23 of 29 |
| "Hey Sky" | 18, 19, 12 of 20 | 7, 6, 2 of 9 | 24, 18 of 29 |

"Hey Sky" in a noisy room was 13 of 20 at 12:37. The one clip that changed gave the same answer 15 times out of 15 with the old code and with the new, so this is one run differing from another, not the code.

| With other sound, 8 voices of each of the first two sets | Before, "Open" and "Close" | Now, "Open Sky" | Now, "Close Sky" |
|---|---|---|---|
| Someone speaks 0.2 s after it | 0 of 8, both sets | 8 of 8, 7 of 8 | 8 of 8, 8 of 8 |
| Someone speaks 0.35 s after it | 0 of 8, both sets | 8 of 8, 7 of 8 | 8 of 8, 8 of 8 |
| Someone speaks 0.6 s after it | 7 or 8 of 8 | 8 of 8, 7 of 8 | 8 of 8, 8 of 8 |
| 0.3 s after other talk | 7 or 8 of 8 | 8 of 8, 7 of 8 | 8 of 8, 7 of 8 |
| After "okay" | not measured | 8 of 8, 6 of 8 | 8 of 8, 8 of 8 |
| Said twice | 7 or 8 of 8 | 8 of 8, 7 of 8 | 8 of 8, 8 of 8 |
| **Spoken over a short sentence with a pause in it** | 0 to 2 of 8 | **0 of 8, 0 of 8** | 5 of 8, 1 of 8 |

"Before" is the December 25 way of cutting sound, run on the same clips.

**Spoken over a long sentence, third set: 0 of 126.** That is 21 voices, both phrases, with the phrase 4, 9 and 14 dB louder than the other talker. Loudness made no difference, because the cause is not the recognizer: Sky only tries stretches of up to 2.2 seconds between pauses, and a long sentence has none. **Sky can't hear a phrase said while someone, or Skydive, talks without a break.**

**False triggers, when no phrase was said:**

| | Adjusted-on | Second | Third |
|---|---|---|---|
| Similar phrases said alone, 80 each | 2: "Open Skype", "Hope and sky" | 2: "Close the sky", "Close by" | 8: "Open skies" 4 times, "Open skylight", "Close ties", "Gross guy" twice |
| Talk with pauses, 80 each | 2: "please, open Skype" | 2: "please, open Skype" | 0 |
| Ordinary short remarks, 250 | | | 0 |
| Ordinary sentences, 60 | | | 0 |
| Ordinary talk of about 25 seconds, 24 | | | 0 |

So in these tests the false triggers came from near-phrases said by themselves, and none from 414 clips of ordinary talk. A person's ordinary talk may behave differently. **A false "Close Sky" quits Skydive, and a false "Open Sky" opens it and starts using allowance.** Anyone nearby, a recording, or Skydive's own voice can also trigger Sky. There is no check of who is speaking.

### The phrases that turn voice back on

Added in the afternoon. **The rule was written down and frozen at 14:36, before any result on the second or third set was looked at,** and nothing was loosened afterwards. Both recognizers must write the phrase word for word. Three forms failed the frozen criteria and were removed: "Sky, you there?" (taken for it: "Sky, you dare", twice), "Are you there, Sky?" and "You there?" (both heard in under half the clips). "Hello?" was left out earlier, on the adjusted-on set: it fired on ordinary greetings.

| Said alone | Adjusted-on: clear, quiet, noisy, of 20 | Second: clear, quiet, noisy, of 9 | Third: slow, fast, of 29 |
|---|---|---|---|
| **"Sky, are you there?"** | 17, 16, 13 | 7, 7, 4 | 27, 22 |
| "Sky, are you still there?" | 15, 14, 13 | 5, 7, 6 | 23, 13 |
| "Are you there?" | 17, 19, 17 | 5, 8, 6 | 26, 25 |
| "Are you still there?" | 17, 18, 16 | 4, 6, 4 | 25, 17 |
| "Is someone there?" | 17, 16, 11 | 7, 5, 1 | 24, 16 |
| "Is anyone there?" | 16, 19, 18 | 5, 7, 6 | 24, 23 |

- **These are heard less often than "Open Sky",** which also turns voice back on.
- **When the name was missed, the phrase was often still heard as the one without it:** 13 more clips for "Sky, are you there?" and 12 more for "Sky, are you still there?" across the three sets. Those count only in the 90 seconds after voice stops.
- **"Is someone there?" is unreliable on the second set:** 13 of 27 in this run, 12 in the run before it, 16 in the run the rule was scored on. The criterion was at least half.
- **With other sound, 8 voices:** "Sky, are you there?" was heard 8 of 8 on the adjusted-on voices and 6 or 7 of 8 on the second set when someone speaks soon after it, after "okay", and said twice. Straight after other talk it was 3 and 4 of 8 with the name, because the comma is a pause and the name falls before it. Spoken over someone: 0 of 8.

**False triggers of these phrases, when none was said:**

| | Adjusted-on | Second | Third |
|---|---|---|---|
| Taken for the phrase with Sky's name | 0 | 0 | 0 |
| Sentences close to "are you there", said alone, 96 each, taken for the phrase without the name | 6: "Guys, are you there" 4 times, "Skyler, are you there" twice | 0 | 3: "Skype, are you there" twice, "Scott, are you there" |
| The same after a pause in talk, 60, 50 and 50 | 5: "I looked at the sky / are you there" | 0 | 0 |
| Every other clip with no phrase in it | 0 | 0 | 0 |

So nothing was taken for "Sky, are you there?", and the phrase without the name fired only on clips that have "are you there" in them after a pause. That is why it counts only for 90 seconds after voice stops, and never as an answer to Skydive's pause.

**Not tested:** any of this with a person, a microphone or the real Skydive. Whether Sky notices the real Skydive's voice stopping, which opens the 90 seconds, has never been tried.

### The afternoon's change to "Close Sky", and what it cost

**The choice.** The first recognizer is told which phrases to expect, and that is how "close guy" became "close sky". So a close now needs a second opinion: the second recognizer wrote it too, or the first still writes it when asked again without being told.

**How it was chosen.** I recorded what both recognizers wrote for every clip, wrote the candidate rules from the adjusted-on set alone, and fixed in writing what would count as passing, before opening the third set's results.

| Counted on recorded text | "Close Sky" heard, said alone | False "Close Sky" |
|---|---|---|
| Adjusted-on, before and after | 105 and 105 of 108 | 1 and 0 of 160 |
| Second, before and after | 72 and 72 of 75 | 3 and 2 of 160 |
| **Third, before and after** | **52 and 51 of 58** | **7 and 3 of 494** |

- **The price:** one "Close Sky" in 58 missed on the third set, and one more of 8 missed when spoken over someone. It also takes about a tenth of a second longer to act on a close.
- **One correction to my own method.** The first version of the rule passed the third set, but cost 5 of 75 on the second set, all for one voice. I widened it once, using only that second-set loss. So the third set's row is a second use of that set, not a first look.
- **A second idea failed and was dropped:** accepting "Open Sky" spoken over other talk. It scored 8 of 8 on the adjusted-on set, and on the third set 0 of 63 with one new false trigger.
- **Run to run, a clip or two changes.** The recognizers don't always write the same text for the same sound. The same clips gave 8 false triggers in one run and 9 in another.

**Speed and cost, measured:** recognizing one phrase takes about 0.1 seconds once the model is loaded. So Sky starts acting about 0.3 seconds after the phrase ends, where it was about 0.6. The installed build has used 2 minutes 53 seconds of processor time in 8 hours 50 minutes, about half a percent of one core, and 33 MB of memory. The new build tries more stretches of sound while people are talking, so it will use more then. **That isn't measured.**

**With a pretend Skydive, by spoken sound files, the new build passes 30 cases:** 12 of opening and closing, 8 of Skydive's pause, and 10 of requests that overtake each other. Three of the 10 depend on timing rather than on a fixed order of events. Two of them are the late quit: one that lands after 16 seconds, and one after 120. With the old 12-second wait put back, the first of these fails: Skydive ends up closed after "Open Sky".

**The listener passes 10 more** with pretend recognizers, and for the last two a pretend microphone and clock: stopping wins over a phrase that hasn't acted yet, two phrases act in the order heard, a recognizer that hangs is given up on, a microphone that stops is opened again, and the warning stays until both causes are gone. Four deliberate faults put into a copy of the code each made the last test fail. **These show the order of events in the code. They don't show the real microphone, the real timer, or the real recognizers hanging.**

**The record of the last full run** is in [history/checks-2026-12-26-afternoon.txt](history/checks-2026-12-26-afternoon.txt): 13 commands, each with its own exit status, all 0.

**An independent review of the new code** in the morning found no fault in the listening code and 8 in the opening and closing code. Seven are fixed, the last of them in the afternoon: opening the Sky app no longer counts as "keep going" at Skydive's pause. One is left: whether a locked screen is detected has never been tested. A second review in the afternoon, by reading the source, raised the points listed above.

**With the user's own voice, December 25 build, first day:** 10 rounds of "Open Sky" and "Close Sky", reported by the user. All worked; in round 8 both phrases had to be said twice. A log shows 8 rounds; the difference isn't explained. **On December 26 the same build did much worse,** as described above.

## Skydive's pause, found and handled on December 25

**In those rounds Skydive opened, but its voice didn't stay on.** It paused each time, with the percentage of the weekly limit that was left and a Continue button.

- [OpenAI's help page](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows) says it asks once per allowance, at 50%. **Here it asked again every time it was reopened,** including after Continue was pressed. ChatGPT's Skydive settings page has no switch for it. The Usage & billing page wasn't seen.
- **What the December 25 build does:** it asks once, then presses Continue itself until it believes the allowance has reset: more left than last time, or 7 days.
- **What the new build does:** it asks every time, because a percentage can't show that the allowance is the same one. "Keep going past Skydive's pause" in the square's menu turns the question off. It reads the pause again just before pressing, and with 0% left, or words it doesn't know, it never presses.
- **Real Skydive, test copy, phrases from sound files, 1 run:** asked the first time, voice came on after the second "Open Sky". After closing and reopening, voice came on by itself about 3.5 seconds after the phrase. Pretend Skydive: 7 cases pass. With the installed Sky, voice came on by itself in 3 to 4 seconds, twice, once by the user's voice.
- The exact words for the 5-hour pause haven't been seen. If they differ from the weekly ones, Sky leaves the answer to the person.

**A second fault, also fixed:** Sky looked for Skydive in macOS's list of programs using the microphone. With voice on, macOS lists its own recording service, `replayd`, instead. So Sky always thought voice was off after 12 seconds and would have asked for Accessibility without need. It now counts that service, and voice must stay on for 2.5 seconds, because Skydive shows it as on for a moment before pausing.

**A fault the tests found, now fixed:** the square sometimes came back right after being closed. For an instant macOS can leave a running app out of its list, and Sky believed it. It failed about half the time before the fix and 0 of 10 times after.

## What changed in the stop script

| Before (`simple/stop-first.applescript`) | Now (`simple/stop.applescript`) |
|---|---|
| Watched for 5 seconds, and could quit a Skydive you had just reopened | Leaves a newer "Open Sky" alone. With that check removed, the test fails, so it does catch this |
| Said UNKNOWN when Skydive wasn't open | Says NOTHING |
| Asked up to 6 times | Asks at most 3 times, 5 seconds apart, never by force |
| Quit command, which can need its own permission | Apple's normal way to quit an app first, which showed no request in tests. The quit command is the backup |

**A fault the tests found, now fixed:** twice, with several tests running at once, the pretend app never received the quit request, and the script didn't send it again. Now it does. It hasn't recurred since.

**The Stop Skydive shortcut on this Mac most likely still holds the earlier version**. It matters only if you go back to Shortcuts for stopping.

## A rare fault in the launcher, not fixed in your copy

In one of these tests, Start stopped with "Skydive's state isn't clear". Later runs that recorded errors showed the likely reason: the macOS service that reads menus was too busy to answer within 5 seconds (error -1712). This might also explain the one failure through Siri, but that isn't proven.

**It's harmless:** nothing is pressed, and you say "Open Sky" again. It never happened in your voice launches. `simple/start-next.applescript` looks again instead of giving up. It passed the same 16 cases, except that under the same heavy load the service once stalled for over 10 seconds and it gave up too. Use it only if you see that message, and only after a supervised test with Skydive.

## Next, in this order

**Steps 1 and 2 were done on December 26; the handoff at the top has what is left.** Kept as the record of what was planned.

1. **Install the new build:** [UPDATE-PLAN.md](UPDATE-PLAN.md), part A. Do it when Skydive isn't in use: `sh install.sh --dry-run` first, which changes nothing, then `sh install.sh`. macOS asks for the microphone again, and Accessibility has to be given again.
2. **Test with a real voice, about 5 minutes,** with the record of what Sky heard turned on (see Privacy in the [README](README.md)). Say "Open Sky"; once Skydive is listening, say "Close Sky" once and wait 5 seconds. Five rounds. The record then shows, for each try, whether Sky caught a sound and whether it took it for a phrase.
3. **Decide whether "Keep going past Skydive's pause" should be on.** With it off, you press Continue in Skydive each time it pauses. With it on, Sky presses it, also after a misheard "Open Sky".
4. **Update Codex,** part B of the plan. An npm install alone no longer gives a figure: Sky has to be pointed at the program inside the package, which must pass macOS's check, and you allow it from the square's menu. Then compare the figure with ChatGPT > Settings > Usage.

**To go back:** `sh install.sh rollback` puts the December 25 build back. `sh install.sh remove` removes Sky; then turn Voice Control back on.

## Compared with Skywake

[Skywake](https://github.com/wjayesh/skywake) is the closest project. Its column comes from its README and source, read on December 25, 2026, not from running it.

| | Skywake | Sky |
|---|---|---|
| **Install** | Download the source, build it with developer tools, switch it on, approve two permissions | **One line, one Allow,** and a second Allow once Skydive pauses. Not published yet |
| **Opens with ChatGPT closed** | No, ChatGPT must be running | **Yes.** Seen |
| **Ends the session** | No, you tell Skydive | **Yes** |
| **Shows usage** | No | Built. Off until switched on, and no real figure has been seen |
| **Permissions** | Microphone and Accessibility | **Microphone**; Accessibility once Skydive pauses or its voice is off |
| Extra software inside | A speech engine and model | None, it uses Apple's |
| Its own hearing test, computer voices | On voices it wasn't adjusted on: 29 of 48 heard, 4 false in 96. It says live checks remain | Tables above. Different clips and phrases, so **the numbers can't be compared.** Neither has live results |
| While Skydive listens | Stops looking for its phrase | Keeps listening, so it can hear "Close Sky". Unproven with a real voice |
| A phrase said during other talk | It looks for its phrase in sound as it arrives, so it can in principle. Not measured here | **No.** Talk that goes on for more than 2.2 seconds without a pause is never tried: 0 of 126 in the test |
| Who can trigger it | Anyone nearby, or a recording | The same |
| Locked Mac | Pauses | Keeps listening but won't open Skydive. Untested |
| Spoken answers | **A separate app**, which reads the screen | The Mac's own reader, untested |

**On paper it's simpler and does more. It isn't proven better until the test above passes,** and then on a second Mac.

## Known limits

- **Not tested at all for the new build:** a real voice, a real microphone, and the real Skydive.
- **Not tested, old or new:** the Accessibility request; the login item; Skydive asking a question when it quits; a locked or sleeping Mac; a second Mac; two displays; Reduce Motion; starting at login; other sounds playing for hours; the wording of the 5-hour pause.
- **Tested only with a pretend microphone and a pretend clock:** opening the microphone again when it stops sending sound. The real microphone, and the timer that looks every 10 seconds, are not.
- **Written but with no test:** not listening again after a device change during sleep; the switches in the square's menu being clicked.
- **A phrase said while someone else, or Skydive, is talking without a break is not heard.** Sky recognizes only stretches of up to 2.2 seconds between pauses. Hearing through continuous talk would need a different way of listening.
- **A phrase coming from a speaker counts like a spoken one.** If Skydive, a video or a call says "Close Sky" by itself, Sky acts.
- **The check on Codex may be too strict.** It asks macOS whether the program is notarized. Whether macOS can answer yes for a bare command-line program is not known here. If it can't, the figure stays off: it fails closed.
- **After "Close Sky", a Skydive that doesn't quit makes every later "Open Sky" end with "may still close",** for as long as that Skydive runs. That is deliberate. This morning the real Skydive sometimes did not quit.
- **`tests/test_widget_live.py` wasn't run again** after the square changed.
- Without Accessibility, Sky judges voice by whether macOS's recording service is using a microphone. That was seen on with voice on and off with voice off, but not yet through Sky itself without Accessibility. Another app recording the screen with sound would look the same.
- What Skydive says or plays through speakers could contain a phrase.
- Sky never takes the keyboard, so the square's keyboard commands work only in the plain widget. VoiceOver can still reach it.
- **Before publishing:** put the real GitHub name in place of OWNER in `install.sh` and `README.md`, attach `build/Sky.zip` to a release, and leave out the record files the README lists.

## Running the tests

None of these uses the real Skydive. The first three need Accessibility for the app that runs them. Most take a minute or two; the `order`, `resume` and `again` sets take about five, and the three hearing sets five to eight.

```bash
python3 -B tests/test_stop.py
```

```bash
sh widget/build.sh && python3 -B tests/test_widget_live.py
```

```bash
python3 -B tests/test_sky_live.py
```

```bash
python3 -B tests/test_sky_live.py pause
```

```bash
python3 -B tests/test_sky_live.py order
```

```bash
python3 -B tests/test_sky_live.py resume
```

```bash
python3 -B tests/test_sky_live.py again
```

```bash
python3 -B tests/test_ear.py
```

```bash
python3 -B tests/test_ear.py fresh
```

```bash
python3 -B tests/test_ear.py third
```

```bash
sh tests/test_install.sh
```

```bash
sh tests/test_widget.sh
```

