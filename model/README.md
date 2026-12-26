# Race model

**Status: test-only. Run once, on December 25, 2026: 13 of 13 passed.** Six of those passes confirm dangers that are still open. It checks the start and stop rules in [DESIGN.md](../DESIGN.md) against a pretend Mac. It is separate from the launcher, and contains nothing that could press, open or read anything real.

| File | What it is |
|---|---|
| `fake_mac.py` | The pretend Mac: Skydive, its menu, and the records |
| `machine.py` | Start and Stop, one small step at a time |
| `explore.py` | Tries every order of steps and outside events |
| `test_races.py` | The race cases |

It uses only Python's standard library, and imports nothing that reaches files, the network or other apps.

## Result

The reviewer read the four source files, then ran the command below once on December 25, 2026. All 13 tests passed in 0.071 seconds.

| Group | Passed | Meaning |
|---|---|---|
| Holds | 5 of 5 | No order of steps broke these rules in the model |
| Recovery | 2 of 2 | One more Stop cleared up after a crash at any step, provided Skydive really quits |
| Known gaps | 6 of 6 | **Six dangers confirmed as still open** |

The same author wrote the model and its expected results, so a wrong assumption could be in both. Only status comments have changed in the source files since the run.

## What the tests claim

| Group | A pass means |
|---|---|
| **Holds** | No order of steps broke the rule, within the model |
| **Recovery** | One more "Stop Skydive" clears up after a crash at any step |
| **Known gaps** | **The danger is still there.** It never means safe |

The known gaps:

| Case | What goes wrong | What would prevent it |
|---|---|---|
| Voice changes just before the press | Voice is turned off | Checking and pressing in one step, or an item that can only start voice |
| The menu is out of date | Voice is turned off | Only an item that can only start voice |
| Skydive is replaced just before the press, with a new or reused process ID | The press lands in the wrong process | Checking and pressing in one step, using the full identity |
| The Mac sleeps just before the press | Voice starts on waking | Checking and pressing in one step |
| "Stop" was spoken last but ran first, and Skydive was reopened | Voice starts after you asked it to stop | Nothing in the model |

macOS documents no way to check and press in one step. The model includes one only to show what the gap costs.

## What it assumes

Where Apple or OpenAI documents nothing, it takes the worse case: a press may land in any Skydive running when it arrives, and "Start Voice" may switch voice off if voice is already on.

## What it can't show

- How Skydive, its menu or macOS really behaves
- That the records work on a real disk, or that a real script follows these steps
- Real timing. It knows only the order of steps, not how likely each order is
- Opening Skydive, which has no step here because it is unresolved
- Sound, hearing or speech
- More than three commands at once, or an outside event that happens twice

## Running it

From the project folder. It should need no permission; if macOS asks for one, stop.

```bash
python3 -B -m unittest discover -s model -v
```
