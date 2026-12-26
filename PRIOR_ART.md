# Prior art: Skywake and Skyvoice

Read on December 25, 2026, as text only. Nothing was installed or run. One small part of Skywake was copied; [PROVENANCE.md](PROVENANCE.md) lists exactly what. "Evidence" below means published results or behavior visible in their source.

- [Skywake](https://github.com/wjayesh/skywake) (commit `7c73c63`): a menu bar app that listens for "Hey Sky" and starts Skydive voice. Based on [Hey Skydive](https://github.com/casperamy/hey-skydive).
- [Skyvoice](https://github.com/wjayesh/skyvoice) (commit `fa1b189`): a separate, experimental app that reads Skydive's on-screen replies aloud.

> **Out of date.** This was written before our launcher had ever run. The current comparison is in [STATUS.md](STATUS.md).

## Verdict

**Skywake is ahead of us today.** It has a complete design, a full implementation and repeatable offline tests. Ours has never opened Skydive. Neither project has published evidence of a real person saying "Hey Sky" and Skydive starting.

Its best idea fixes our weakest point, and we should adopt the idea in our own code: **use Skydive's Session menu instead of toggle keys** (below).

## Comparison

| | Skywake: claim | Skywake: evidence | Ours |
|---|---|---|---|
| Hearing "Hey Sky" | Local wake word | Synthetic voices only: 16 of 24 on separate voices, 23 of 24 on the voices used for tuning | macOS Voice Control; one try, one success |
| False triggers | Fewer than its base project | 4 of 96 and 17 of 240 synthetic clips. No per-hour figure; it says so itself | Not tested |
| Starting voice | Requests it once, then confirms | Source does this. Tests cover the decision logic, not Skydive itself | Toggle keys with state checks; never run |
| ChatGPT quit | Must be running | Source refuses otherwise | Unresolved: opening it relies on a toggle. The proposed design refuses by default |
| Skydive closed, ChatGPT open | Opens it | Source opens it by app identifier. Its tests don't cover this | Opens it by name, switched off; never run |
| Collapsed Skydive | Handled | Source reads the Session menu, said to work without a window. Listed as still needing a live check | Refuses unless a label is found |
| Stopping | You tell Skydive to stop listening; it can't end a session | Matches the source | "Stop Skydive" by voice; never run |
| While Skydive listens | Releases the microphone, then resumes | Source does this; resuming tested offline | Voice Control keeps listening |
| Lock, sleep, unplugged microphone | Pauses | Source handles each; live check still needed | Not handled; only planned as tests |
| Permissions | Microphone and Accessibility, for one app | Matches the source | Accessibility, Automation and scripts, for all of Shortcuts |
| Setup | One build command, then two approvals | Needs Apple's developer tools; no ready-made download | Many manual steps |
| Usage display | None | None | Placeholder |
| Limits | Apple silicon, English | Matches the source | Any Mac with macOS 26; labels per language |

The accuracy figures were recounted from its raw results and match. Don't set our results beside them directly: theirs are computer voices, and ours will be one real person in one room.

## What to learn from Skywake

**1. Use the Session menu instead of toggle keys.** Its source looks in Skydive's own menu bar for a "Session" menu holding a start or stop voice command, and presses only the one that says start. If true, this would:

- show the state directly: "start" on offer means voice is off, "stop" means on
- work while Skydive is collapsed, with no window to read
- avoid both toggles, so nothing can be minimized or muted by mistake
- not depend on which app is in front

Apple documents clicking menu items this way from AppleScript, so our launcher can do it. Our read-only inspector has since found the menu once, offering "Stop Voice" while Skydive was connected and collapsed. That supports the claim but doesn't show that the menu follows the voice state.

**2. Don't treat "not running" as "not in use".** It notes that Skydive's process stays alive between sessions. Our launcher uses a missing process to mean closed. Test stage 3E checks this.

**3. Check microphone use as a second signal.** It asks macOS whether Skydive's process is using the microphone. It also found that macOS can credit that use to a different process, so silence is not proof. This needs a compiled helper; AppleScript can't do it.

**4. Pause on lock and sleep**, and give up on old triggers. It ignores a wake more than 1.5 seconds old.

**5. Stop listening between requests.** Background listening counts against included usage even in silence, so stopping between requests uses less.

## Gaps

Rechecked on December 25, 2026, from their public pages. All three projects have **no issues or pull requests**, so nobody has publicly reported a failure or a success. They are ten days old, so that says little. X couldn't be read without an account, so nothing here comes from X. Neither Skywake nor Skyvoice has a commit newer than the ones named above.

### Published: stated or measured by the authors

| Area | Gap | Where |
|---|---|---|
| Reliability | On computer voices not used for tuning, "Hey Sky" was heard 16 of 24 times | [Measurements](https://github.com/wjayesh/skywake/blob/main/docs/measurements.md) |
| Reliability | No live results. The authors list live checks still to do, including lock, sleep, an unplugged microphone and misses per phrase | Same |
| Responsiveness | Only recognition was timed, on computer voices: typically 339 ms, 668 ms at the slow end. Time until voice is on is listed as still to measure | Same |
| Cold start | ChatGPT must already be open | [README](https://github.com/wjayesh/skywake) |
| False wakes | 4 of 96 and 17 of 240 clips. The authors say this can't give a rate per hour | Measurements |
| False wakes | Anyone nearby, or a recording, can trigger it. A session has no time limit | README |
| Failed start | It tries once, waits up to 4 seconds, then reports doubt in its menu | [Design](https://github.com/wjayesh/skywake/blob/main/docs/design.md) |
| Setup | Must be built from source, for Apple silicon and English only. Rebuilding can require new approvals | README |
| Ending a session | It has no stop of its own; you tell Skydive | README |
| Skyvoice | Can skip, cut short or misread replies. Speakers can feed back into the microphone | [Skyvoice README](https://github.com/wjayesh/skyvoice) |

### Guesses: to test, not to claim

- Real voices, accents and distance may lower detection further, or raise it.
- A menu-only failure notice may go unseen by someone hands-free.
- 13 accepted "start" labels, some very general, might press the wrong item after an update.
- Skydive's own spoken replies might wake it.
- AirPods and several displays aren't mentioned in the pages read. They may work fine.

### Ours shares many of these

Our candidate has never started Skydive. Cold start is unproven, anyone nearby can trigger Voice Control, it relies on English menu names, and setup takes more steps than Skywake's.

## Skyvoice

Not needed for this goal, and not reusable. It needs Screen Recording, reads replies by recognizing text in the picture, and describes its own results as experimental. It confirmed one fixed test sentence and one live "Reply 1". Its notes also describe searching Skydive's program file and private database, which is outside our rules.

One lesson applies: replies spoken through the Mac's speakers can set off the wake phrase.

## Licenses

| Project | License | If we reuse code |
|---|---|---|
| Skywake, Hey Skydive | MIT, copyright casperamy | Include that copyright and the full license text |
| Skyvoice | None found | Don't copy; no permission is given |
| sherpa-onnx (Skywake's speech engine) | Apache 2.0 | Include the license and any notices, and mark changed files |
| Its speech model | Apache 2.0, according to Skywake | Confirm at the source first |
| ONNX Runtime | MIT, plus third-party notices | Include both |

One part of Skywake is copied, with its notice beside it. [PROVENANCE.md](PROVENANCE.md) records it, and must be updated in the same change as any further copying.

## Trust

- All three projects appeared on December 15, 2026, with a handful of commits and stars. There is no track record or outside review.
- Skywake checks its downloads against fixed fingerprints, and its source shows no network use or saved audio after the build. That was read, not observed.
- Its app is signed only on the Mac that builds it, not by an identified developer.
- An app with Accessibility and the microphone can control the Mac and hear the room. Any such helper, including ours, deserves a full review first.

## Proposed next version

1. **Confirm the menu** with `src/inspect-menu.applescript`. One reading so far; the tests in `TESTING.md` continue. It looks only for a Session menu with items named exactly "Start Voice" or "Stop Voice", reports whether each is enabled, and counts everything else without naming it.
2. **If confirmed, rewrite the launcher** as proposed in `DESIGN.md`: press the exact start item once, then check the menu. Only a spoken answer proves that Skydive hears you.
3. **If not confirmed**, review whether the current window-based design can work at all.
4. **Keep Voice Control for the first version**, since it needs no speech code. If it misses the phrase or misfires too often, put wake-word detection in the widget's helper: one small background program, with Microphone and Accessibility for itself instead of for all of Shortcuts. That is also the most realistic route to near one-click setup.

## Where ours aims to be better

These are design differences read from both sources. **None is a measured advantage.**

| Area | Skywake's design | Ours | Test that would show it |
|---|---|---|---|
| Failed start | Shown in its menu | Notification saying whether anything was sent | Failed starts noticed without looking |
| Wrong press | 13 accepted labels | One exact name, in one menu | Wrong actions |
| False success | One reading of "on" is enough | Two in a row, from the same process | Question answered, after each success |
| Stopping | None of its own | "Stop Skydive" also cancels a waiting start | Stop during a start |
| ChatGPT quit | Refuses | Tries to open both | Cold start |
| Setup | Builds a speech engine | Uses the Mac's own Voice Control, but has more steps today | Setup |

Skywake is ahead on lock and sleep handling, ignoring late triggers, and freeing the microphone while Skydive listens. `candidate-2/` has a first, unrun attempt at the first two. It can't tell when the phrase was spoken, and its lock check uses a supported but weaker signal.

## Matched test plan

**Not started.** It needs our candidate to pass its own tests first, and Skywake installed, which needs a separate review and your approval.

### Keeping it fair

- Same Mac, macOS and ChatGPT version, room, speaker, built-in microphone and input level. Note each version.
- Only one tool on at a time. Turn Voice Control off for Skywake, and quit Skywake for ours.
- Default settings for both, and the same phrase, "Hey Sky".
- Alternate in blocks of ten, so tiredness or noise affects both.
- Choose the number of tries first. Count every try, including failures.
- Film the screen with a phone, so timing needs no extra permission.

### What to measure

| Measure | Method, for each tool | Record |
|---|---|---|
| Reliability | 50 tries with Skydive open and voice off: half quiet, half with a TV on, from 1 and 3 meters. Ask a short question each time | Heard; voice on; **question answered** |
| Wrong actions | The same tries, plus 10 with voice already on | Voice turned off, Skydive minimized, or a second press. Any one is a failure |
| Responsiveness | From the video: end of the phrase to voice showing as on | Middle and slowest-tenth times, successes only, beside the success count |
| Cold start | 10 tries each: ChatGPT open with no Skydive, ChatGPT quit, and just after a restart | Started, clearly refused, or failed silently. Skywake documents needing ChatGPT open, so a clear refusal there is its design, not a fault |
| False wakes | The same 30-minute talk recording, 20 near-misses such as "hey Skype", then 8 hours of normal use | Count, and hours |
| Recovery | 5 tries each after sleep, locking and a microphone change | Works again without help? |
| Setup | From a fresh macOS user account to the first success | Minutes, steps, approvals, and approvals again after an update |

### Reading the results

- "Better" applies to **one measure at a time**, never overall from a single win.
- 50 successes in 50 tries still allows a true failure rate near 6%. No result shows 100%.
- Small gaps mean little: 18 of 20 against 12 of 20 is still borderline.
- No false wakes in 8 hours still allows about one every 3 hours.
- One speaker in one room says nothing about other people.

### Our own goals, all with a real voice

| Measure | Goal |
|---|---|
| "Hey Sky" heard, built-in microphone | At least 18 of 20 |
| False triggers in ordinary speech | None in 10 minutes, then measured over a full day |
| Skydive answers a spoken question, already open | 18 of 20, with voice on within 4 seconds |
| Same, with ChatGPT quit | Only once a safe way to open Skydive is proven |
| Voice turned off or Skydive minimized by mistake | Never |
| "Stop Skydive" ends listening | 10 of 10 |

Meeting these shows that ours works. Only the matched tests can show that it is better.
