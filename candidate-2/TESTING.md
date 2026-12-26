# Testing the second candidate

**Status: only stage 0 has been done.** Each later stage needs your approval. Go in order, and stop at the first failure.

## Stage 0. Compile only

Runs nothing. Reads the three scripts and writes three temporary files.

```bash
OUT="$(mktemp -d)"; for f in start stop read-mac; do osacompile -o "$OUT/$f.scpt" "candidate-2/$f.applescript" && echo "$f compiles"; done; rm -r "$OUT"
```

The reading section must be the same in both scripts. This should print only `same`:

```bash
diff <(sed -n '/^on wallSeconds/,/^end readSession/p' candidate-2/start.applescript) <(sed -n '/^on wallSeconds/,/^end readSession/p' candidate-2/read-mac.applescript) && echo same
```

## Stage 1. What does this Mac report?

**End your Skydive session first:** locking and sleep would disturb it. This stage never looks at Skydive.

**Needs:** *Allow Running Scripts* in Shortcuts. Any other permission request is a finding; decline it and record it.

Make a shortcut named **Read Mac**: *Run AppleScript* with `read-mac.applescript`, then *Show Text*. It takes about a minute. Run it once per row.

| | During that minute | Expect |
|---|---|---|
| R1 | Nothing | Every line: 0 asleep, then yes four times |
| R2 | After 10 seconds, lock with Control-Command-Q. Move the pointer so the display stays on. Unlock after 20 seconds | **"data available" says NO while locked**, then yes |
| R3 | Lock and let the display go dark for 20 seconds | "display on" says NO |
| R4 | Apple menu > Sleep for 30 seconds, then wake it | "seconds asleep" jumps by about 30 |
| R5 | If you use more than one account, switch to it for 20 seconds | "on screen" says NO |

Do **R2 five times**, and note the current "Require password" setting without changing it.

| Result | Decision |
|---|---|
| R2 says NO every time, within 2 lines of locking | Continue |
| R2 ever stays yes while locked | **Locking can't be detected this way.** Keep `allowOpen` and `allowPress` off, and decide whether to accept that risk |
| Any "no answer" | That check doesn't work in Shortcuts. Start will always refuse. Stop here |

Also note whether a new icon appears in the Dock, or Shortcuts comes to the front.

## Stage 2. Does start refuse a bad trigger?

All switches stay off. These refuse before looking at Skydive, so they need no further permission.

Make **Start Test**: *Run Shell Script*, then *Run AppleScript* with `start.applescript`, then *Show Text*.

| | Shell script | Expect |
|---|---|---|
| T1 | `echo hello` | `FAILED: The shortcut didn't pass its start time.` |
| T2 | `echo 1700000000` | `FAILED: This request is too old.` |
| T3 | `echo 4000000000` | `FAILED: The Mac's clock changed.` |
| T4 | `/bin/date +%s; sleep 8` | `FAILED: This request is too old.` |

Each also ends with "Nothing was sent to Skydive." and shows a notification.

## Stage 3. Everything else

Follow stages 1 to 7 in [candidate/TESTING.md](../candidate/TESTING.md), using these scripts and `/bin/date +%s` as the first step. Two things differ:

- The first run that asks for a permission will probably fail as too old, because the answer takes time. Run it again.
- Before turning on `allowPress`, repeat its dry run while locked. Add *Wait* 20 seconds as the very first step, run it, lock the Mac at once, and unlock after a minute. It must say FAILED, not DRY RUN. Remove the *Wait* afterwards.

Better first: a stand-in version for this candidate, so its checks before a press can be tested without Skydive. That isn't written yet.

## Undo

Delete **Read Mac** and **Start Test**. Turn *Allow Running Scripts* back to how it was. If Stage 3 was started, use the rollback in `candidate/TESTING.md`.

## Results

| Stage | Result | Notes |
|---|---|---|
| 0 Compile | Passed | December 25, 2026. None of the three was run |
| 1 Readings | Not done | |
| 2 Bad triggers | Not done | |
| 3 The rest | Not done | |
