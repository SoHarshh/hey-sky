# Hey Sky candidate: Mac, built-in microphone

**Status: source for review. It compiles, but has never been run.** All three actions ship switched off. The older scripts in `src/` are unchanged and should not be used with these.

| File | Purpose |
|---|---|
| `start.applescript` | Behind the "Hey Sky" shortcut |
| `stop.applescript` | Behind the "Stop Skydive" shortcut |
| [TESTING.md](TESTING.md) | Staged tests, exact commands, rollback |

## How it works

You say "Hey Sky". Voice Control hears it and runs a shortcut, which runs the start script.

| The script finds | It does |
|---|---|
| Menu offers Stop Voice | Nothing. Voice already looks on |
| Menu offers Start Voice | Checks again a second later, then presses it once |
| No Skydive | Opens ChatGPT if needed, watches 3 seconds for Skydive, asks macOS to open it once, then continues as above |
| Anything else | Nothing |

It never sends keys, never presses Stop Voice, and never repeats an action. "Stop Skydive" cancels a waiting start, then asks Skydive to quit, which also ends any task it is doing.

## Results

| Start says | Meaning | Try again? |
|---|---|---|
| **SUCCESS** | The menu says voice is on. **Not proof that Skydive hears you** | |
| **FAILED** | Nothing was sent to Skydive. ChatGPT may have been opened | Yes |
| **UNKNOWN** | Something was sent and the result isn't clear | Look at Skydive, then say "Stop Skydive" first |
| **DRY RUN** | Stopped just before an action that is switched off | |

| Stop says | Meaning |
|---|---|
| **SUCCESS** | Skydive was found and its process is gone |
| **FAILED** | Skydive may still be open. Quit it from the Dock |
| **UNKNOWN** | No Skydive was found, or an earlier start might still act |

Everything except SUCCESS shows a notification.

## Switches

| Setting | Allows | Turn on after |
|---|---|---|
| `allowQuit` in Stop | Asking Skydive to quit | Stage 3 |
| `allowPress` in Start | Pressing Start Voice | Stage 4 |
| `allowOpen` in Start | Opening ChatGPT and Skydive | Stage 5 |

## The cold start is a proposal, not a solution

OpenAI publishes no action, link or command that is described as only opening Skydive.

| Route | Evidence | Here |
|---|---|---|
| Skydive's shortcut | OpenAI's pages disagree on pressing it again: one says it [stops and exits](https://openai.com/index/meet-skydive/) Skydive, the other that it [minimizes](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows) it | **Not included** |
| Dock icon | OpenAI says a session can be [started from the Dock](https://openai.com/index/meet-skydive/) after first use | Not used directly |
| macOS opening Skydive as an app | Suggested by the Dock icon. **Nobody documents it.** A Spotlight look showed no Skydive app, which proves nothing either way | Included, switched off |
| Sidebar button | Its tooltip said "Stop Skydive" during a live session | Not included |

Unknown until tested: whether macOS can find an app named "Skydive", whether it works with ChatGPT closed, whether it starts a session or only opens a panel, and **what it does if Skydive is already open**. If that last one ends or changes a session, this route must stay off.

## Remaining risks

None of these is fixed by the script. The [race model](../model/README.md) doesn't cover opening Skydive and proves nothing about this code.

| Risk | What could happen | What limits it |
|---|---|---|
| Skydive opens just after the check found none | The open request reaches a live session, with unknown effect | A 3-second watch first. The gap stays |
| Voice changes just before the press | Voice is turned **off** | Two readings and a press by name. The gap stays |
| The menu is out of date | The same, or "Hey Sky" does nothing | Nothing yet. Tested in stage 2 |
| A new Skydive starts voice by itself, late | The press could turn it off | A 3-second wait, which may be too short |
| Skydive restarts between the check and the press | The press might reach the new one | Process ID and start time are compared. The gap stays |
| The Mac sleeps partway | Voice could start on waking | No action is claimed more than 60 seconds after the script starts. A sleep in the last gap isn't caught |
| Commands arrive out of order | Voice starts after you said stop | None. Unlike the model, this version **can** reopen Skydive |
| The screen is locked | Voice could start unseen | None. Don't use it with the screen locked |
| Shortcuts is force-quit mid-action | "Hey Sky" and Stop can't tell if it's over | Both refuse or say UNKNOWN. See Recovery in TESTING.md |
| Skydive is renamed or translated | Nothing is found | Start stops. **Stop could miss it: use the Dock** |

## Permissions

| Who | Permission | Why |
|---|---|---|
| Voice Control | Turned on | Hears the phrase |
| Shortcuts | Allow Running Scripts | Runs the script |
| Shortcuts | Accessibility | Reads Skydive's menu, presses Start Voice |
| Shortcuts | Automation: System Events, Skydive | The same, and quitting |

**These cover every script Shortcuts runs,** not only these two. macOS may name a helper process instead of Shortcuts.

It reads only process names, IDs and start times, and Skydive's Session menu. It uses no network, passwords or account data. It writes small marker files with no personal content to `~/Library/Application Support/Hey Sky/`, even in a dry run.

## Not covered

AirPods, spoken answers, the usage widget, phones, and starting with the screen locked. None of these has been tested.

## Sources

OpenAI, read December 25, 2026: [Meet Skydive](https://openai.com/index/meet-skydive/) ("How Skydive works"), [Using Skydive on Mac and Windows](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows), [Skydive guide](https://learn.chatgpt.com/docs/features/skydive.md), [app commands and links](https://learn.chatgpt.com/docs/reference/commands.md), [app-server](https://learn.chatgpt.com/docs/app-server.md), [command-line options](https://learn.chatgpt.com/docs/developer-commands.md?surface=cli), [ChatGPT Voice](https://learn.chatgpt.com/docs/features/voice.md).
