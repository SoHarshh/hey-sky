# Sky

Say **"Open Sky"** to your Mac, and OpenAI's Skydive opens and listens. Say **"Close Sky"**, and it's gone. No keys, no clicks.

An unofficial personal project, not made by OpenAI or Apple. What has and hasn't been tested is in [STATUS.md](STATUS.md).

## Install

Paste this in Terminal, then choose **Allow** when Sky asks for the microphone:

```bash
curl -fsSL https://raw.githubusercontent.com/SoHarshh/hey-sky/main/install.sh | sh
```

That's all. **No Voice Control, shortcuts, API key, account or developer tools.** You need a Mac with Apple silicon, macOS 26 or later, and ChatGPT with Skydive already set up.

*There is no release yet, so that line doesn't work. Download or clone this repository and double-click `Install Sky.command` instead. It builds Sky on your Mac and needs Apple's free developer tools.*

## Use it

| Say | What happens |
|---|---|
| **"Open Sky"**, or "Hey Sky" | Opens Skydive with voice on, and ChatGPT first if needed. If it's already listening, nothing changes |
| **"Close Sky"** | Quits Skydive, which stops listening, usage and any task it's doing |
| **"Sky, are you there?"**, or "Sky, are you still there?" | If Skydive is open and its voice has stopped, turns voice back on. It opens nothing and closes nothing, and does nothing if voice is already on |
| "Are you there?", "Are you still there?", "Is someone there?", "Is anyone there?" | The same, but only in the 90 seconds after Sky saw Skydive's voice stop. At any other time Sky ignores them |

**Say the phrase by itself, with a short pause before and after.** Sky ignores the words inside a longer sentence, on purpose. **It can't hear a phrase said while someone else, or Skydive, is talking without a break:** wait for a pause. "Open Sky" is heard more reliably than "Hey Sky". How often it gets each phrase right has only been measured with computer voices in sound files, not with people in a room; the figures and their limits are in [STATUS.md](STATUS.md).

**The square shows that Sky heard you:** "Opening Skydive…", "Turning voice on…" or "Closing Skydive…". If it shows nothing, say the phrase again. **If Sky is waiting for you,** at Skydive's pause or for Accessibility, saying "Open Sky" again starts nothing new and shows the reason again.

You can also open Sky like any app, from Spotlight for example. That opens Skydive too.

## The square

A small square comes in at the top right when Skydive opens, and leaves when it quits.

- Drag it anywhere. Point at it to show minimize and close. **Closing it never stops Skydive.**
- If something needs your attention, the square says so. It comes back for that if you closed it, and opens for as long as the message lasts if you minimized it.
- Right-click it for "Close Skydive" and "Quit". **Quit stops Sky listening for you.** Open Sky again to bring it back.
- With Reduce Motion on, it only fades.

### The figure in the square

**It says "Unavailable" until you switch it on.** It never estimates, and never shows a figure more than 5 minutes old.

It can show the **7-day limit that your own Codex reports for your ChatGPT account**: used, left and reset time. Right-click the square. The menu names the Codex program it found and who signed it. Choose **Show Codex 7-day limit** to allow that program. Nothing is run or read before that.

- **It needs OpenAI's Codex command-line tool, working and signed in by you.** Sky asks it with the `account/rateLimits/read` request of its [app-server](https://learn.chatgpt.com/docs/app-server), and only while the square is showing. Sky never sees your sign-in and saves no figures.
- **Sky runs only the program you allowed.** It must be signed with an Apple Developer ID and notarized, which macOS checks without running it, and Sky checks it again before every run. If it has changed, as after every Codex update, the square says "Codex changed" until you allow it again from the menu. Sky doesn't know which signer is OpenAI's: read the name the menu shows. A Codex installed with npm starts through a script, so it can't be checked and shows "Codex isn't verified". **This check has not yet been seen to accept a real Codex.**
- **Whether this is the allowance Skydive draws on isn't established.** OpenAI [says](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows) Skydive shares included usage with ChatGPT and Codex on Pro and Business Premium. It doesn't say that this figure is that allowance. Compare it with ChatGPT > Settings > Usage before you rely on it.
- **With no figure, the small line says why,** such as "No Codex found", "Codex isn't verified", "Codex changed", "Codex won't start" or "Codex isn't signed in". Point at the square to read what to do.
- OpenAI says that request may change without notice. If it does, the square goes back to "Unavailable".

## Privacy

**Sky listens all the time while it's running,** so macOS shows its microphone dot.

- Sound is handled on your Mac by Apple's speech recognizer. [Apple says](https://developer.apple.com/documentation/speech/asking-permission-to-use-speech-recognition) it doesn't send that audio to its servers.
- Only short stretches of sound between pauses are recognized, up to 2.2 seconds. Longer talk is dropped.
- Nothing you say is saved, logged or sent. Sky saves only where you put the square and the choices you make in its menu.
- It needs Apple's English speech model. If macOS lists it as installed, Sky asks for nothing. If not, Sky asks macOS to get it from Apple the first time, and says so in the square. Sky downloads nothing else.
- To find out why a phrase was missed, or what Sky did about one, you can turn on a record with `defaults write local.hey-sky.sky diagnose -bool true`. It is off otherwise. It adds a line to `~/Library/Logs/Sky.log` for each sound Sky tried (the time, its length and loudness, whether it was a phrase and whether it was passed on) and for each thing Sky then did or showed, with any usage figure left out. Never the sound or any words that were heard.
- It uses the Mac's own microphone, so your headphones keep their sound quality.

## Good to know

- **Skydive's listening uses your allowance, even in silence.** Say "Close Sky" when you're done. Sky's own listening uses none.
- **After half your weekly or 5-hour allowance, Skydive pauses and asks whether to go on.** Sky tells you what's left and leaves the answer to you: press Continue in Skydive. Saying "Open Sky" again doesn't answer it, because a misheard phrase must not be able to spend your allowance. **To have Sky press Continue for you every time, right-click the square and choose "Keep going past Skydive's pause".** That is off unless you turn it on, and with it on, anything Sky takes for "Open Sky" or "Sky, are you there?" goes past the pause. The phrases without Sky's name never do. With nothing left, Sky never answers either way, because going on could spend credits.
- **"Close Sky" quits the Skydive that is running when you say it.** If Skydive appears just afterwards, for example because you said "Open Sky" a moment before, Sky leaves it open and says so: it can't know whether you or it started that one. Say "Close Sky" again.
- **Skydive can take a while to quit.** If you say "Open Sky" meanwhile, Sky waits up to 25 seconds for it to go and then opens it afresh. If it still hasn't gone, Sky turns its voice on and says that it may still close, because it can't know whether that quit will still happen.
- **That needs one more Allow, under Accessibility.** Sky asks for it the first time Skydive pauses or its voice is off, so it can press *Continue* or *Start Voice*. If the list already shows Sky switched on and nothing happens, remove Sky from it with the minus button and say "Open Sky" again.
- **"Sky, are you there?" is for a Skydive that has gone quiet.** "Open Sky" does the same and is heard more often. Say it after a short silence: straight after other talk the name can be cut off, and then it counts only as "Are you there?". If Skydive is closed, the square says so. "Hey Sky, are you there?" works as "Hey Sky".
- **In those 90 seconds anyone's "Are you there?" turns voice back on,** and so does a recording's, also after you stopped voice yourself. Say "Close Sky" if you want it off. Whether Sky notices the real Skydive's voice stopping hasn't been tried yet; if it doesn't, these phrases do nothing.
- "Sky, you there?", "You there?" and "Hello?" are not phrases. In the tests they were too close to ordinary talk, or heard too rarely.
- Sky starts when you log in. You can turn that off in System Settings > General > Login Items.
- **Updating:** install it again the same way. The installer first says what it will do, and keeps a checked copy of the Sky you had; `sh install.sh rollback` puts it back. It never deletes earlier copies: they stay in `Sky backups` until you delete them.
- **Unless you sign it with a certificate of your own, macOS treats each update as a new app.** It asks for the microphone again, and the Accessibility switch looks on but does nothing until Sky is removed from that list and added again. A certificate named "Sky Signing" in your keychain avoids this from then on; [UPDATE-PLAN.md](UPDATE-PLAN.md) says how. Tried once, on one Mac: the microphone permission survived an update. Accessibility has not been tried.
- Phrases are in English. Loud music or talk nearby can hide them. **Similar words said by themselves can set it off,** such as "open skies" or "gross guy" in the tests, and so can the phrases themselves coming from a speaker, including Skydive reading them aloud.

## Remove it

```bash
curl -fsSL https://raw.githubusercontent.com/SoHarshh/hey-sky/main/install.sh | sh -s remove
```

From this folder: `sh install.sh remove`. Add `--dry-run` to any installer command to read what it would do.

## Files

| | |
|---|---|
| `install.sh`, `Install Sky.command` | Install, update, roll back and remove Sky |
| [UPDATE-PLAN.md](UPDATE-PLAN.md) | Exactly what an update of Sky, and of Codex, does on this Mac |
| `widget/` | Sky itself: `Listener.swift` hears the phrases, `Launcher.swift` opens and quits Skydive, the rest is the square |
| `tests/` | Tests that use pretend apps, never the real Skydive |
| [STATUS.md](STATUS.md) | What's proven, what isn't, and the next tests |
| [EXTRAS.md](EXTRAS.md) | AirPods, spoken answers, phone, and sharing this |
| [SHORTCUTS-SETUP.md](SHORTCUTS-SETUP.md), `setup.sh`, `simple/start.applescript`, `simple/stop.applescript` | The first version, with Voice Control and Shortcuts |
| [PROVENANCE.md](PROVENANCE.md) | What came from other projects |

Everything else is the record of how this was built, and isn't needed: the other files in `simple/`, `history/`, `src/`, `candidate/`, `candidate-2/`, `standin/`, `model/`, `signals/`, `DESIGN.md`, `TRIGGERS.md`, `TESTING.md` and `PRIOR_ART.md`.

## License

[MIT](LICENSE). `signals/` holds a few lines from Skywake under its own MIT notice; see [PROVENANCE.md](PROVENANCE.md).
