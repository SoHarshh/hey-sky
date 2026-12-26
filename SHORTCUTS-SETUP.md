# Setup with Shortcuts, instead of Sky

The first way this worked, and **the only one proven with a real voice so far**. It takes more steps than [Sky](README.md) and gives Shortcuts wider permissions. Use one or the other: with both, two things answer "Open Sky".

See what's missing:

```bash
sh setup.sh check
```

**1. Make two shortcuts.** In Shortcuts, click **+**, add **Run AppleScript**, and paste a script over everything in the box. Name the shortcut exactly as shown.

For **Hey Sky**:

```bash
sh setup.sh copy start
```

For **Stop Skydive**:

```bash
sh setup.sh copy stop
```

If Shortcuts refuses to run scripts, turn on Shortcuts > Settings > Advanced > **Allow Running Scripts**.

**2. Click Run once on each.** macOS asks to let Shortcuts use Accessibility and control System Events. Only you can allow these, and they apply to every script Shortcuts runs.

**3. Add the phrases.** In System Settings > Accessibility > Voice Control, turn it on. Under **Commands**, click **+** for each:

| When I say | Run Shortcut |
|---|---|
| Open Sky | Hey Sky |
| Close Sky | Stop Skydive |

**4. Say "Command mode".** Otherwise Voice Control types what you say into whatever is selected.

macOS may ask once more, for *Dictation*, the first time a phrase runs a script.

## Remove it

Delete the two voice commands and shortcuts, turn off the Accessibility entries you added, then:

```bash
rm -r "$HOME/Library/Application Support/Hey Sky"
```
