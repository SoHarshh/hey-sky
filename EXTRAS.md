# Extras

What Apple and OpenAI document, checked on December 25, 2026. **Nothing on this page has been tested here** unless it says so.

## Stopping with AirPods

**A long press can't run a shortcut directly.** On a Mac, Apple lists only [Siri](https://support.apple.com/guide/airpods/use-siri-devc2c0f438a/web) and [listening modes](https://support.apple.com/guide/airpods/use-controls-and-gestures-with-your-airpods-devb2c431317/web) for it.

**The closest supported way:** set press-and-hold to Siri, hold, and say **"Stop Skydive"**, the exact name of the shortcut in [SHORTCUTS-SETUP.md](SHORTCUTS-SETUP.md). Apple documents [running a shortcut by name with Siri](https://support.apple.com/guide/shortcuts-mac/run-shortcuts-with-siri-apd07c25bb38/mac), but not this combination. It replaces the noise-control press on that side. **With Sky, just say "Close Sky"**; no press is needed.

Apple's mute gesture reaches an app through its [call-muting interface](https://developer.apple.com/documentation/avfaudio/avaudioapplication/setinputmutestatechangehandler(_:)). It's meant for the app in the call, so it isn't a safe stop button for Skydive.

## Hearing an answer aloud

OpenAI documents Skydive's replies as on-screen text. No spoken-reply setting was found. The Mac can read text aloud only when you ask, with no account or API:

1. Turn on System Settings > Accessibility > **Read & Speak > Speak selection**. The key is [Option-Esc](https://support.apple.com/guide/mac-help/mh27448/26/mac/26); pressing it again stops.
2. With Voice Control on, under its Commands, add **"Read that aloud"**, with *Press Keyboard Shortcut*: Option-Esc.
3. Select the answer, then say "Read that aloud". Say it again to stop.

With nothing selected, Apple says it reads the text available in the window.

**Test first:** can text in Skydive's answer be selected? If not, this works only for text in other apps.
**Use headphones.** Through speakers, Skydive, Sky and Voice Control would hear the reading as if you were talking.

There's no script for this, because the Mac already does it.

## Phone

**Skydive isn't available on phones.** OpenAI lists only [Mac and Windows](https://learn.chatgpt.com/docs/features/skydive). No documented way to start or talk to Skydive on a Mac from a phone was found. A paired phone can [steer Codex chats on a Mac](https://learn.chatgpt.com/docs/remote-connections), which is a different feature.

**The nearest hands-free thing on an iPhone is ChatGPT Voice, which can't control your Mac:**

1. In ChatGPT's settings, turn on [Start with Voice](https://help.openai.com/en/articles/20001274-chatgpt-voice). Voice then starts when the app opens to a new or empty chat.
2. In Shortcuts, make **Open Sky** with *Open App: ChatGPT*.
3. In Settings > Accessibility > [Vocal Shortcuts](https://support.apple.com/guide/iphone/use-vocal-shortcuts-iph7f242ea2c/ios), add the phrase "Open Sky" for that shortcut.

Each half is documented, but not the two together. Expect to unlock the phone.

Starting the Mac's Skydive from a phone over a remote login is possible in theory. It isn't recommended: it opens the Mac to other devices and leaves Skydive listening in an empty room.

## Sharing this with others

**Sky is the version to share:** one pasted line installs it, with nothing to build.

- **Why a line and not a download button?** macOS blocks apps downloaded with a browser unless the maker pays for [Apple's developer program](https://developer.apple.com/programs/), and people would have to unblock it in System Settings. With that certificate, a normal download would work too.
- **Why must people choose Allow?** Only the person at the Mac can allow the microphone. No installer may do it.

For the first version, with Shortcuts:

| Part | Easiest form | Catch |
|---|---|---|
| Shortcuts | An iCloud link, or [an exported file for "Anyone"](https://support.apple.com/guide/shortcuts-mac/share-shortcuts-apdf01f8c054/mac) | Apple gets a copy to check. **Don't choose "People Who Know Me": it puts your contact details in the file** |
| Phrases | [Export from Voice Control](https://support.apple.com/guide/mac-help/mchl9899c8a5/26/mac/26) | Exports all your custom commands. The shortcuts aren't included |
| Permissions, Voice Control, Command mode | By hand | Can't be automated |

**Before any release**, which needs your decision: choose a license, test on a second Mac, and leave out the history files listed in the README and `Setup log.txt`. They describe one person's Mac and tests. Put the real GitHub name in place of OWNER. Then run:

```bash
sh tests/check_private.sh
```
