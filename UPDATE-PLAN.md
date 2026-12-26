# Update plan

**Nothing here has been done.** Both parts are for the owner of this Mac to run, when they choose. Each part says what was checked and what wasn't.

## A. Updating Sky on this Mac

**Now:** Sky is at `~/Applications/Sky.app`, running, and signed without a certificate ("ad hoc"). It is the same, file for file, as the copy in `build/Sky.zip`.

### Commands

```sh
cd ~/Documents/Skydive/"Hey Sky project"
sh tests/test_install.sh     # 72 checks in a temporary folder. Touches nothing real.
sh install.sh --dry-run      # Says what the update would do. Changes nothing.
sh install.sh                # The update. Double-clicking "Install Sky.command" is the same.
```

To have macOS forget Sky's permissions as part of it: `sh install.sh --reset-permissions`

The update builds whatever is in `widget/` at that moment, so run it only when that source is settled.

### What the update does, in order

1. **Checks, changing nothing:** macOS 26 or later, Apple silicon, Skydive is present, and the app named Sky in `~/Applications` is this Sky.
2. **Prints this list** before it does anything else.
3. **Builds the new Sky** from `widget/` into a temporary folder, then checks its signature and its name. It never downloads. If the build fails, it stops.
4. **Stops if the build is the one you already have.** Nothing is changed, and the permissions stay good.
5. **Backs up the Sky you have** to `~/Applications/Sky backups/Sky <date and time>`. It compares every file with the original and checks the copy's signature. If either check fails, it deletes the copy and stops. Sky is still running at this point.
6. **Stops Sky,** and only the copy in `~/Applications`. It waits up to 5 seconds for it to end. If it won't quit, the update stops and Sky is not replaced. Skydive is not touched.
7. **Only with `--reset-permissions`:** runs `tccutil reset All local.hey-sky.sky`.
8. **Replaces** `~/Applications/Sky.app` with the new build.
9. **Keeps every earlier backup** exactly as it is. Nothing in `Sky backups` is ever deleted, moved or changed by an update or a rollback. Each backup is about 1 MB; delete old ones yourself when you no longer want them.
10. **Opens Sky.** It shows its note about the phrases and asks macOS to keep it in the login items. It does not open Skydive.

Sky can't hear "Open Sky" from step 6 to step 10, a few seconds.

**Not touched:** Sky's saved settings (where the square sits, the Codex location), Skydive, ChatGPT, Codex, and every other app's permissions.

### Permission prompts to expect

macOS ties permissions to the exact build when no certificate signed it. A new build then counts as a different app. The table is for that case. With a certificate, see the option below.

| | Without the option (default) | With `--reset-permissions` |
|---|---|---|
| What is forgotten | Nothing | Everything macOS allowed for Sky and only Sky: Microphone, Accessibility and any other, such as Automation |
| Microphone | Expect macOS to ask again as Sky opens. Choose **Allow** | macOS asks as Sky opens. Choose **Allow** |
| Accessibility | The Sky switch can look on but do nothing. If Sky can't press *Continue* or *Start Voice*: System Settings > Privacy & Security > Accessibility, remove Sky with the minus button, then turn it on when Sky asks | Sky asks the first time Skydive pauses or its voice is off. Turn **Sky** on |
| Login items | macOS may show its notice again | The same |

The default column describes what was seen on this Mac after an earlier update. It was not tried again for this plan. The reset is the tidier of the two, but it is the owner's choice at the time, and the installer never does it unasked.

### Roll back

```sh
sh install.sh rollback --dry-run    # Says what it would do
sh install.sh rollback
```

It takes the newest backup, checks its signature, backs up the Sky in place with the same checks, stops Sky, puts the earlier copy back and opens it. Running it again undoes it. Expect the same prompts as for an update. It also works if `Sky.app` is gone.

### Confirm it worked

```sh
codesign --verify --strict ~/Applications/Sky.app && echo "Signature is good"
ls ~/Applications/"Sky backups"                # the copy from before
pgrep -fl "Applications/Sky.app"               # Sky is running
```

Then say "Open Sky", and "Close Sky" once Skydive is listening. Skydive's listening uses the allowance, so close it straight after.

### Also changed

- `sh install.sh remove` no longer resets permissions by itself. Add `--reset-permissions`, or paste `tccutil reset All local.hey-sky.sky` later. It keeps the backups folder and says so.
- Run as a file in this folder, `install.sh` always builds here. The address with `OWNER` in it is refused, because that name could be someone else's account.
- A Sky that was built here is not replaced by a downloaded one, or the other way round, unless `--switch-source` is added.

### A certificate that stays the same

**Done on this Mac on December 26, at the owner's request.**

- **16:28:** a certificate named "Sky Signing" was made and put in the login keychain. It was made from the command line, not in Keychain Access; the commands are under step 1. It holds the name and nothing else, and runs until December 2036.
- **16:29:** `sh install.sh --reset-permissions` installed a build signed by it. `codesign -d -r-` now gives Sky's rule as its identifier and that certificate, not one build. The microphone was allowed again by hand.
- **16:48:** `sh install.sh`, with nothing reset, installed a build that differs from the one before (another code hash). `codesign` judged it the same app by the earlier rule, Sky was listening less than a second after it opened, and it heard "Open Sky" 9 seconds later. **So the microphone permission survived an update, with no prompt.**
- **Accessibility has not been allowed for the signed build yet,** so whether that permission survives an update is still untried.
- The second signing waited at macOS's request for the login password, for `codesign` to use the key, until the owner answered it.

#### Why an update loses the permissions

With each permission, macOS keeps a rule for knowing the app again. Apple calls it the designated requirement.

- **Signed ad hoc,** as Sky is now, the rule is "exactly this build". A new build never fits it.
- **Signed by a certificate,** the rule is "an app with this name, signed by this certificate". Every later build fits it.

This is what macOS holds for Sky today. It was read on 26 December and nothing was changed:

| Permission | What macOS holds | Does the Sky installed now fit? |
|---|---|---|
| Microphone | Allowed, for the build whose code hash starts `e1acfb5f`. That is today's build. Written at 13:25, just after the update | Yes. macOS asked again, and Allow wrote a new rule |
| Accessibility | Allowed, for the build whose code hash starts `5c2148aa`. That is the build before, now in `Sky backups`. Written at 07:18 | **No.** So the switch looks on and does nothing |

`codesign` agrees: tested against the Accessibility rule, the Sky installed now fails and the backup passes.

#### What the build and the installer do now

- `widget/build.sh` signs with a code-signing certificate named **Sky Signing** when your keychain has one. `SKY_IDENTITY` names another, or `-` for none. With none it signs ad hoc, exactly as before.
- `sh widget/build.sh signer` says who would sign. It builds nothing.
- A test build, the kind that hears a pretend microphone, is always ad hoc. It can never pass for the real Sky.
- If the certificate is there but can't sign, the build stops and says so. It does not drop to ad hoc, because that would lose the permissions without a word.
- `install.sh` says, before it changes anything, how the new copy is signed and whether macOS is expected to ask again. Once the copy is built it checks that against the real thing.
- Nothing makes a certificate, a keychain or a trust setting. The tests use a pretend keychain and check that.

#### Three kinds of certificate

| | Made on this Mac | Free Apple Development | Developer ID |
|---|---|---|---|
| Cost | Free | Free, with an Apple Account | 99 US dollars a year |
| Needs | Keychain Access | Xcode, signed in. Xcode is on this Mac | Apple Developer Program, in your legal name |
| Added to the keychain | One certificate and its two keys | One certificate and its key, and Apple's signing authority | The same, plus a saved sign-in for notarizing |
| Name inside every build | The one you type. Keep it "Sky Signing" | "Apple Development:" and your own name | "Developer ID Application:" and your legal name |
| Keeps permissions across builds | Expected | Yes, by Apple's account of it | Yes, by Apple's account of it |
| Lasts | As long as you set. Ask for ten years | About a year, then a new one. Not looked up | Some years. A new one keeps the same rule, which goes by the team and not the certificate |
| A download for other people | From a browser, opens only after "Open Anyway". Apple says not to ship this way | Not for sharing. Apple won't notarize it | The only one macOS opens without a warning, once notarized |
| Tried here | Yes, December 26. The microphone permission survived an update | No | No |

For the second and third, put the certificate's full name in `SKY_IDENTITY`. Developer ID also needs the hardened runtime, a time stamp and notarizing, which the build script does not do yet.

Someone who builds Sky from the source on their own Mac is not affected by your choice. Their build is ad hoc unless they make a certificate of their own.

#### Recommended: the certificate made on this Mac

It is free, needs no account, and puts no name of yours in the app. If Sky is later shared as a download, Developer ID is the one to move to. That move costs one more round of prompts.

**Do it at a time when Skydive is not in use.** The update stops Sky for a few seconds. It also takes the place of removing and adding the Accessibility entry by hand, so that need not be done first.

1. **Make the certificate.** Open Keychain Access. In the menu choose Keychain Access > Certificate Assistant > Create a Certificate.
   - Name: `Sky Signing`
   - Identity Type: Self-Signed Root
   - Certificate Type: Code Signing
   - Tick "Let me override defaults", then Continue.
   - Validity Period: `3650` days.
   - Clear the Email Address, here and under Subject Alternate Name if it is filled in. The name is all it needs.
   - Leave the rest as it is. Keep it in the login keychain. Create.

   Keychain Access marks the certificate "not trusted". Leave that. Do not set it to Always Trust.

   **Or from Terminal,** which is how it was done here. Save this as `conf`:

   ```
   [req]
   distinguished_name = dn
   x509_extensions = ext
   prompt = no
   [dn]
   CN = Sky Signing
   [ext]
   basicConstraints = critical,CA:false
   keyUsage = critical,digitalSignature
   extendedKeyUsage = critical,codeSigning
   ```

   Then, in the same folder. The second and third lines ask for a password of your choosing, which is only for the file in between:

   ```sh
   openssl req -x509 -newkey rsa:2048 -nodes -keyout key.pem -out cert.pem -days 3650 -config conf
   openssl pkcs12 -export -inkey key.pem -in cert.pem -out sky.p12 -name "Sky Signing"
   security import sky.p12 -k ~/Library/Keychains/login.keychain-db -x -T /usr/bin/codesign
   rm -P key.pem sky.p12
   ```

   `-x` keeps the key from being exported again, so there is no backup of it: if the keychain item is lost, a new certificate means one more round of prompts.

2. **Check it, changing nothing.**

   From the project folder:

   ```sh
   sh widget/build.sh signer        # expect: Sky Signing
   security find-certificate -c "Sky Signing" -p | openssl x509 -noout -subject -enddate
   sh install.sh --dry-run          # expect: This copy is signed by the certificate "Sky Signing".
   ```

   The second line should show the name and nothing of yours, and a date ten years on. If the first line prints nothing, stop. Nothing has been changed.

3. **Install, and have macOS forget the old entries.**

   ```sh
   sh install.sh --reset-permissions
   ```

   This is the one round of prompts:
   - **The key.** macOS asks for your login password so that `codesign` may use the certificate's key. "Allow" is for this once. "Always Allow" stops it asking at each update, and lets any use of `codesign` on this Mac sign as Sky.
   - **Microphone,** as Sky opens. Choose Allow.
   - **Accessibility,** the first time Sky needs it. Turn Sky on.

4. **Confirm the rule changed.**

   ```sh
   codesign -d -r- ~/Applications/Sky.app
   ```

   It should name `local.hey-sky.sky` and a certificate. It should not say `cdhash`.

5. **At the next update, confirm the permissions stayed.** `sh install.sh --dry-run` should say macOS "should keep its permissions and not ask again". After the update Sky opens with no microphone prompt, and this prints "Same app":

   ```sh
   old=$(ls -d ~/Applications/"Sky backups"/Sky\ 2* | tail -1)
   rule=$(codesign -d -r- "$old" 2>/dev/null | sed 's/^designated => //')
   codesign --verify -R="$rule" ~/Applications/Sky.app && echo "Same app"
   ```

   The real proof is that "Open Sky" still starts the voice with no prompt. That is a live test, for an agreed time.

**What happens to today's permissions.** Neither fits a build signed by the certificate. With `--reset-permissions` both are forgotten and asked for once, and the new entries hold the certificate's rule. Without it, macOS asks for the microphone again by itself, but the Accessibility entry stays stale until Sky is taken off the list with the minus button.

**Rolling back** to a copy from before the certificate makes macOS ask again, and so does coming forward after that.

**To undo it.** Delete the certificate named Sky Signing and its two keys in Keychain Access. The next build is ad hoc again and macOS asks again. To skip the certificate once: `SKY_IDENTITY=- sh install.sh`.

**What it risks.**

- Anything that can use the key can sign a program that macOS takes for Sky, with Sky's microphone and Accessibility. The key stays in your login keychain. "Allow" rather than "Always Allow" keeps a prompt in the way.
- If the certificate runs out, is deleted or is made again, the rule changes and macOS asks once more. A copy of the keychain item is the only backup.
- Whatever you type into the certificate goes into every build. Keep it to the name.

#### Not verified

- **The steps in Keychain Access.** They are Apple's, written from its guide and not followed here: the certificate was made from Terminal. The panes may be named a little differently on macOS 26.
- **That macOS 26 keeps the Accessibility permission for a certificate made on the Mac.** The microphone permission was seen to survive one update on December 26. Accessibility had not been allowed for a signed build by then. Apple's own account covers certificates it issues; other projects rely on this for Accessibility. If macOS still asks, use the free Apple Development certificate instead.
- **The other two kinds of certificate.** Neither was tried.
- **Whether signing still works once the certificate has run out.** If not, the build stops and says so.
- **Whether `tccutil reset` clears the Accessibility entry** without a password. If Sky is still on that list afterwards, remove it with the minus button.
- **Whether macOS shows its login items notice again** when the signature changes.
- With a certificate each signing carries its time, so building the same source twice is expected to give two different files. The installer would then replace Sky and add a backup, where an ad hoc build is left alone. Not tried.

Sources: Apple, [TN3127: Inside Code Signing: Requirements](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements); Apple, [Code Signing Guide, "Obtaining a Signing Identity"](https://developer.apple.com/library/archive/documentation/Security/Conceptual/CodeSigningGuide/Procedures/Procedures.html); Apple, [Create self-signed certificates in Keychain Access](https://support.apple.com/guide/keychain-access/create-self-signed-certificates-kyca8916/mac); Apple, [Notarizing macOS software before distribution](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).

### Not verified

- No install, update, rollback or remove was run on the real `~/Applications`. Not even a dry run.
- The real `tccutil`, `open`, `defaults` and login item steps. The tests only record that the installer would call them, and in what order.
- Stopping the real Sky. The tests stop a stand-in program at Sky's path in a temporary folder.
- What macOS asks after an update or a rollback. The table above comes from earlier notes, not from a new test.

## B. Updating Codex for the usage square

**Now:** the only `codex` on this Mac is the npm package `@openai/codex` 0.49.0, in `~/.nvm/versions/node/v22.19.0/lib/node_modules/@openai/codex` (252 MB). `~/.nvm/versions/node/v22.19.0/bin/codex` is a link to its `bin/codex.js`. macOS kills it at launch: `spctl` reports `CSSMERR_TP_CERT_REVOKED` for both its Apple silicon and Intel programs. `codesign --verify` still calls them "valid on disk", so that check alone does not show the fault.

### Changed on 26 December: npm alone no longer gives the square a figure

Sky now runs only a program that macOS can check without running it (signed with an Apple Developer ID, notarized, not revoked) and that you then allow from the square's menu. What an npm install puts on this Mac is a chain, and Sky can check only its last link:

| Link | What it is | Can Sky check it? |
|---|---|---|
| `~/.nvm/versions/node/v22.19.0/bin/codex` | A link to the next file | It is followed |
| `…/lib/node_modules/@openai/codex/bin/codex.js` | A script, 3 files in the main package | **No.** A script has no signature of its own |
| `~/.nvm/versions/node/v22.19.0/bin/node` | The Node that runs the script. Not OpenAI's | Not checked, and not run by Sky |
| The Codex program inside the part for this Mac (43 files) | The program that does the work. Where it sits in 0.180.0 is unknown until it is downloaded | **Yes, if** it is signed with a Developer ID and notarized. Unknown until downloaded |
| That program's own helpers, such as `rg` | Started by Codex when it needs them | Not checked by Sky. In 0.49.0 `rg` is unsigned |

So after the install below, the square says "Codex isn't verified" until you point Sky at the program itself, and it works only if that program passes. The steps are under "After that". **Sky never runs a program whose certificate is revoked,** such as the 0.49.0 on this Mac, and nothing here goes around that.

OpenAI's instructions also offer Codex through Homebrew and as a file on its GitHub releases page. Those were not looked up for this plan. A single signed program from there would be simpler to check than the npm chain.

### The version to install: 0.180.0

Read from the npm registry with `npm view`. Nothing was downloaded.

| | Main package | The part for this Mac |
|---|---|---|
| Version | `0.180.0`, the one tagged `latest` | `0.180.0-darwin-arm64` |
| Published | 23 Dec 2026 | 23 Dec 2026 |
| File | `https://registry.npmjs.org/@openai/codex/-/codex-0.180.0.tgz` | `https://registry.npmjs.org/@openai/codex/-/codex-0.180.0-darwin-arm64.tgz` |
| Size unpacked | 13,706 bytes, 3 files | 388,522,030 bytes (about 389 MB), 43 files |
| Integrity | `sha512-zzTQhaseqFwVMeOSQmZEsNfdB/WfNwntpu2AQ9LBpolgdCPJswsdPSbjqT4e4jzrUjM/bcNyCtzoVEfk3UUNXA==` | `sha512-19IG8fNGmwNPqdkP9EusfDJKCP1iexr+WqpgUMSBD5fSstK25p4G+g4w43G1Mlu286PI+nFEDWyA1bjVSTxAJA==` |
| Install scripts | None | None |
| Needs | Node 16 or later. This Node is 22.19.0 | macOS, Apple silicon |
| Other packages | None required. Six optional ones, one per kind of computer. npm installs only the one that fits | None |

- **Publisher:** GitHub Actions (`npm-oidc-no-reply@github.com`), which is how a project publishes from its own GitHub repository. The package names `github.com/openai/codex` as that repository. The registry lists a signature and a provenance record for both files. Their contents were not checked.
- **Maintainers:** 18 accounts, among them `openai-publisher`.
- **Download size** is not in the registry data. Only the unpacked size is.

### Commands

```sh
NODE="$HOME/.nvm/versions/node/v22.19.0"
PKG="$NODE/lib/node_modules/@openai/codex"
KEEP="$HOME/codex-0.49.0-backup"

# 1. Back up the old package and check the copy.
[ ! -e "$KEEP" ] && ditto "$PKG" "$KEEP" && diff -r "$PKG" "$KEEP" && echo "Backup matches"

# 2. Optional. See what npm would do. Changes nothing.
PATH="$NODE/bin:$PATH" "$NODE/bin/npm" install --global --prefix "$NODE" --ignore-scripts --dry-run @openai/codex@0.180.0

# 3. Install exactly 0.180.0, into this Node only.
PATH="$NODE/bin:$PATH" "$NODE/bin/npm" install --global --prefix "$NODE" --ignore-scripts @openai/codex@0.180.0
```

Why it is written this way:

- **`@0.180.0`** pins the version, so a newer one can't arrive instead.
- **`"$NODE/bin/npm"`, `PATH=` and `--prefix`** make it this Node's own npm, run by this Node, writing into this Node. No other Node is touched.
- **`--ignore-scripts`** is a guard. The registry lists no scripts, so nothing from the package should run during the install either way.

### What it touches

- **Replaced:** the folder `$PKG` and the link `$NODE/bin/codex`.
- **Written:** npm's own cache and logs in `~/.npm`. The new package is about 389 MB unpacked, where the old one is 252 MB. The backup takes another 252 MB until it is deleted.
- **Not touched:** Node, npm, the other global packages, Sky, Skydive, ChatGPT.
- **The Codex settings and sign-in folder is not needed** by the install. With no install scripts, nothing from the package runs while npm installs it.

**That folder was not opened or read for this plan.** So these are unverified: whether a sign-in is there, whether it is still good, and whether the new Codex reads the old settings as they are or changes them the first time it runs. The first run is `codex --version` below.

### Checks afterwards

```sh
PATH="$NODE/bin:$PATH" "$NODE/bin/npm" ls --global --prefix "$NODE" --depth=0   # expect @openai/codex@0.180.0

find "$PKG" -type f -perm -u+x | while IFS= read -r f; do
  file -b "$f" | grep -q Mach-O || continue
  echo "== $f"
  codesign --verify --strict --verbose=2 "$f"
  spctl -a -vv -t install "$f"
done

PATH="$NODE/bin:$PATH" "$NODE/bin/codex" --version
```

- **For the `codex` program,** `spctl` should say `accepted`, not `CSSMERR_TP_CERT_REVOKED`. This is the check that matters.
- **`codex --version`** should print a version. Today it is killed.
- **The `rg` helper** shows `rejected` or "not signed" today as well. That is a different matter from the revoked certificate.

The loop was run on the 0.49.0 package and shows today's fault. Where 0.180.0 keeps its programs, and how they are signed, can't be known without downloading it.

### Roll back

```sh
PATH="$NODE/bin:$PATH" "$NODE/bin/npm" uninstall --global --prefix "$NODE" @openai/codex
ditto "$KEEP" "$PKG" && diff -r "$KEEP" "$PKG" && echo "The old package is back"
ln -s ../lib/node_modules/@openai/codex/bin/codex.js "$NODE/bin/codex"
```

This returns to today's state exactly, which is a Codex that macOS won't run. Once the new one works, delete the backup: `rm -rf "$KEEP"`.

### After that

- **Sign-in is the owner's to do.** If Codex says it is signed out, run `codex login` yourself. It is not done for you.
- **Point Sky at the program, not the script.** The loop under "Checks afterwards" prints each program in the package with what macOS says of it. Take the path of the one named `codex` that `spctl` accepts, and read who signed it:

```sh
codesign -dv --verbose=2 "<that path>" 2>&1 | grep -E "Authority|TeamIdentifier"
defaults write local.hey-sky.sky codexCommand -string "<that path>"
```

- **Then allow it.** Right-click the square. The menu names that file and its signer. If the signer is the one you just read, and you take it to be OpenAI's, choose "Show Codex 7-day limit". That allows exactly that program. If the menu says "This Codex isn't a signed, notarized program", Sky won't run it: stop there.
- **Whether that program answers when started directly,** without the script that normally starts it, is untested.
- **Every later Codex update needs this again:** the path may move, and the square says "Codex changed" until you allow the new one.
- **To undo Sky's part:** `defaults delete local.hey-sky.sky codexCommand` and `defaults delete local.hey-sky.sky codexAllowed`. The square goes back to "Unavailable".
- **The square shows nothing until it is switched on.** If there is still no figure after that, its small line says why.
- **Sky asks `codex app-server` for its limits.** Whether 0.180.0 answers in the form Sky expects is untested.
- **None of this shows what the 7-day figure means.** Whether it is the allowance Skydive draws on is still unproven.

OpenAI's Codex quickstart lists `npm install -g @openai/codex` as a way to install and update. None of the commands in part B was run, apart from `npm view`, `npm ls`, `npm config get prefix`, and the signature checks on the old package.
