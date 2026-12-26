#!/bin/sh
# Installs, updates, rolls back and removes Sky in a temporary folder, never the
# real one. Because SKY_FOLDER is set, the installer only writes in SKY_LOG what
# it would ask of macOS, so Sky isn't opened and no permission or setting is
# touched. The "download" is a local file. Nothing is written in the project.
#     sh tests/test_install.sh
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
standin=''
trap '[ -z "$standin" ] || kill -9 "$standin" 2>/dev/null; rm -rf "$work"' EXIT
export SKY_FOLDER="$work/My Apps" SKY_DOWNLOAD="file://$work/Sky.zip" SKY_LOG="$work/log"
app="$SKY_FOLDER/Sky.app" backups="$SKY_FOLDER/Sky backups" out="$work/out"
passed=0 failed=0 status=0
check() { # check "what should be true" 'a test of it'
  if eval "$2"; then passed=$((passed + 1)); echo "PASS  $1"; else failed=$((failed + 1)); echo "FAIL  $1"; fi
}

# A second guard. If the installer ever reached for the real commands, these
# would catch it instead. curl is let through for local files only.
mkdir "$work/bin"
for tool in tccutil open defaults; do
  printf '#!/bin/sh\necho "%s $*" >>"%s"\n' "$tool" "$work/reached" >"$work/bin/$tool"
done
printf '#!/bin/sh\necho "$*" >>"%s"\ncase "$*" in *http*) exit 22 ;; esac\nexec /usr/bin/curl "$@"\n' "$work/curl" >"$work/bin/curl"
chmod +x "$work"/bin/*
PATH="$work/bin:$PATH"

run() { status=0; sh -s -- "$@" <install.sh >"$out" 2>&1 || status=$?; } # As the published line runs it.
offer() { cp "$work/$1.zip" "$work/Sky.zip"; }                            # Which build the "download" gives.
is() { diff -r "$1" "$work/$2/Sky.app" >/dev/null 2>&1; }                 # Every file alike.
signed() { codesign --verify --strict "$1" 2>/dev/null; }
newest() { for copy in "$backups"/Sky\ 2*; do last=$copy; done; echo "$last"; }
count() { ls "$backups" 2>/dev/null | wc -l | tr -d ' '; }
logged() { cat "$SKY_LOG" 2>/dev/null | grep -c -- "$1" || true; }
fresh() { rm -rf "$SKY_FOLDER"; : >"$SKY_LOG"; : >"$work/curl"; }
state() { # Every file, its date and its contents, and what was asked of macOS.
  find "$SKY_FOLDER" -exec ls -ldT {} + 2>/dev/null || true
  find "$SKY_FOLDER" -type f -exec cksum {} + 2>/dev/null || true
  cat "$SKY_LOG"
}

# Build 1 is the real Sky. 2 and 3 are the same with one more file, to tell
# updates apart. "damaged" and "other" are downloads that must be refused.
sh widget/build.sh sky "$work/1/Sky.app" >/dev/null
for build in 2 3 damaged other; do
  ditto "$work/1/Sky.app" "$work/$build/Sky.app"
  mkdir "$work/$build/Sky.app/Contents/Resources"
  echo "$build" >"$work/$build/Sky.app/Contents/Resources/build"
  [ $build != other ] || plutil -replace CFBundleIdentifier -string local.other "$work/other/Sky.app/Contents/Info.plist"
  codesign --force --sign - "$work/$build/Sky.app" 2>/dev/null
done
echo more >>"$work/damaged/Sky.app/Contents/MacOS/Sky"
for build in 1 2 3 damaged other; do ditto -c -k --keepParent "$work/$build/Sky.app" "$work/$build.zip"; done
fresh

echo "First install"
unset SKY_DOWNLOAD; run; export SKY_DOWNLOAD="file://$work/Sky.zip"
check "the address with a placeholder in it is never fetched" '[ $status != 0 ] && grep -q "published" "$out" && [ ! -e "$app" ] && [ ! -s "$work/curl" ]'
offer 1; run
check "one line installs it" '[ $status = 0 ] && signed "$app" && is "$app" 1'
check "a first install makes no backup, and asks macOS only to open Sky" '[ ! -e "$backups" ] && [ "$(cat "$SKY_LOG")" = "open $app --args --installed" ]'
check "macOS won't block it as a browser download" '! xattr -r "$app" | grep -q quarantine'
check "no personal data in the app" '! grep -rlaE "$(id -un)|/Users/" "$app"'

echo "Update"
offer 2; before=$(state); run --dry-run
check "a dry run says what an update would do" 'grep -q "Updating Sky" "$out" && grep -q "$backups/Sky " "$out" && grep -q "No permission is reset" "$out" && grep -q "Nothing was changed" "$out"'
check "a dry run changes nothing" '[ $status = 0 ] && [ "$before" = "$(state)" ]'
: >"$SKY_LOG"; run
check "an update says what it will do before it starts" 'head -1 "$out" | grep -q "Updating Sky" && grep -q "Copy the Sky you have now to \"$(newest)\"" "$out"'
check "an update replaces Sky" '[ $status = 0 ] && signed "$app" && is "$app" 2'
check "the backup is the old copy, byte for byte, and still signed" '[ "$(count)" = 1 ] && is "$(newest)" 1 && signed "$(newest)"'
check "an update resets no permission unless asked" '[ "$(logged tccutil)" = 0 ] && [ "$(cat "$SKY_LOG")" = "open $app --args --installed" ]'
before=$(state); run
check "the same build again is left alone" '[ $status = 0 ] && grep -q "already have" "$out" && [ "$before" = "$(state)" ]'
offer 3; : >"$SKY_LOG"; run --reset-permissions
check "--reset-permissions says what macOS will forget" 'grep -q "forget every permission it holds for Sky (local.hey-sky.sky)" "$out"'
check "it resets only Sky, once, after the backup and before opening" 'is "$app" 3 && is "$(newest)" 2 && [ "$(cat "$SKY_LOG")" = "tccutil reset All local.hey-sky.sky
open $app --args --installed" ]'

echo "Rollback"
before=$(state); run rollback plan
check "a rollback dry run changes nothing" '[ $status = 0 ] && grep -q "Putting back" "$out" && [ "$before" = "$(state)" ]'
: >"$SKY_LOG"; run rollback
check "rollback puts the last copy back, byte for byte" '[ $status = 0 ] && signed "$app" && is "$app" 2'
check "rollback first backs up the copy it replaces" '[ "$(count)" = 3 ] && is "$(newest)" 3 && signed "$(newest)"'
check "rollback resets no permission unless asked" '[ "$(cat "$SKY_LOG")" = "open $app --args --installed" ]'
run rollback
check "rollback again undoes it" '[ $status = 0 ] && is "$app" 3'
check "every earlier backup is still there" '[ "$(count)" = 4 ] && is "$(ls -d "$backups"/* | head -1)" 1 && is "$(newest)" 2'

echo "Earlier backups"
# Whatever is in the backups folder before an update or a rollback is the
# owner's to delete. Neither may change, move or remove any of it.
echo "mine" >"$backups/a note of my own"
ls "$backups" >"$work/names"
earlier() { # Every file, date and checksum of what was there before.
  while IFS= read -r name; do
    find "$backups/$name" -exec ls -ldT {} + 2>&1
    find "$backups/$name" -type f -exec cksum {} + 2>&1
  done <"$work/names"
}
kept=$(earlier); held=$(count)
check "there are 4 earlier backups and a file of the owner's to watch" '[ "$held" = 5 ] && [ "$(echo "$kept" | wc -l)" -gt 40 ]'
offer 1; run
check "an update adds one backup and leaves every earlier one exactly as it was" '[ $status = 0 ] && is "$app" 1 && [ "$(count)" = $((held + 1)) ] && [ "$kept" = "$(earlier)" ]'
check "an update says that earlier backups are kept" 'grep -q "Earlier backups are kept" "$out" && ! grep -qi "newest 3" "$out"'
run rollback
check "a rollback adds one backup and leaves every earlier one exactly as it was" '[ $status = 0 ] && is "$app" 3 && [ "$(count)" = $((held + 2)) ] && [ "$kept" = "$(earlier)" ]'
rm "$backups/a note of my own"

echo "What is refused"
before=$(state)
SKY_DOWNLOAD="file://$work/nothing"; run; SKY_DOWNLOAD="file://$work/Sky.zip"
check "a failed download leaves everything as it was" '[ $status != 0 ] && [ "$before" = "$(state)" ]'
offer damaged; run
check "a damaged download is refused" '[ $status != 0 ] && grep -q "one piece" "$out" && [ "$before" = "$(state)" ]'
offer other; run
check "a download that isn't Sky is refused" '[ $status != 0 ] && grep -q "isn.t Sky" "$out" && [ "$before" = "$(state)" ]'
run --everything
check "a word it doesn't know is refused" '[ $status != 0 ] && [ "$before" = "$(state)" ]'
good=$(newest); ditto "$good" "$work/good"; echo more >>"$good/Contents/MacOS/Sky"; before=$(state)
run rollback
check "a damaged backup is never put back" '[ $status != 0 ] && grep -q "damaged" "$out" && [ "$before" = "$(state)" ]'
rm -rf "$good"; ditto "$work/good" "$good"

echo "Where Sky comes from"
# A pretend project. Its build step hands over a ready copy, to save compiling.
mkdir -p "$work/project/widget" "$work/empty"
printf '#!/bin/sh\nditto "%s" "$2"\n' "$work/1/Sky.app" >"$work/project/widget/build.sh"
: >"$work/curl"; before=$(state)
export SKY_SOURCE="$work/project"; run
check "a downloaded Sky isn't replaced by a local build unasked" '[ $status != 0 ] && grep -q "switch-source" "$out" && [ "$before" = "$(state)" ]'
run --switch-source
check "with --switch-source it is" '[ $status = 0 ] && is "$app" 1 && [ "$(xattr -p hey-sky.source "$app")" = "built here" ]'
before=$(state); SKY_SOURCE="$work/empty"; run
check "a local build that fails is refused" '[ $status != 0 ] && grep -q "built" "$out" && [ "$before" = "$(state)" ]'
check "a local build never downloads, even when it fails" '[ ! -s "$work/curl" ]'
unset SKY_SOURCE; offer 2; run
check "a locally built Sky isn't replaced by a download unasked" '[ $status != 0 ] && grep -q "switch-source" "$out" && [ "$before" = "$(state)" ]'
sh install.sh --dry-run >"$out" 2>&1 || true
check "run as a file in the project, it builds and doesn't download" 'grep -q "Nothing is downloaded" "$out" && [ ! -s "$work/curl" ] && [ "$before" = "$(state)" ]'

echo "A running copy"
# A stand-in for Sky that only sleeps, so the real Sky is never started.
mkdir -p "$work/standin/Sky.app/Contents/MacOS"
printf '#include <signal.h>\n#include <unistd.h>\nint main(int n, char **a) { if (n > 1) signal(SIGTERM, SIG_IGN); sleep(120); return 0; }\n' >"$work/standin.c"
cc -o "$work/standin/Sky.app/Contents/MacOS/Sky" "$work/standin.c"
printf '<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>local.hey-sky.sky</string><key>CFBundleExecutable</key><string>Sky</string></dict></plist>' >"$work/standin/Sky.app/Contents/Info.plist"
codesign --force --sign - "$work/standin/Sky.app" 2>/dev/null
xattr -w hey-sky.source downloaded "$work/standin/Sky.app"
start() { # Runs the stand-in from where Sky lives, and nothing else from there.
  fresh; ditto "$work/standin/Sky.app" "$app"
  cmp -s "$app/Contents/MacOS/Sky" "$work/standin/Sky.app/Contents/MacOS/Sky" || exit 1
  ("$app/Contents/MacOS/Sky" "$@" & echo $! >"$work/pid") # Apart, so the shell doesn't report its end.
  standin=$(cat "$work/pid")
  sleep 1
}
start; offer 1; check "the stand-in is running" 'kill -0 "$standin"'; run
check "an update stops the running copy, then opens the new one" '[ $status = 0 ] && ! kill -0 "$standin" 2>/dev/null && grep -q "Stop Sky" "$out" && is "$app" 1 && [ "$(logged open)" = 1 ]'
check "the copy that was running is backed up" 'is "$(newest)" standin'
start stubborn; run
check "a copy that won't quit isn't replaced or opened over" '[ $status != 0 ] && grep -q "still running" "$out" && is "$app" standin && kill -0 "$standin" && [ "$(logged open)" = 0 ]'
kill -9 "$standin"; standin=''

echo "Remove"
fresh; offer 1; run; offer 2; run; : >"$SKY_LOG"
before=$(state); run remove --dry-run
check "a remove dry run changes nothing" '[ $status = 0 ] && [ "$before" = "$(state)" ]'
run remove
check "removes it" '[ $status = 0 ] && [ ! -e "$app" ]'
check "remove clears the login item and settings, and keeps permissions and backups" '[ "$(cat "$SKY_LOG")" = "$app/Contents/MacOS/Sky --forget
defaults delete local.hey-sky.sky" ] && is "$(newest)" 1 && grep -q "tccutil reset All local.hey-sky.sky" "$out"'
run rollback
check "rollback works after Sky is gone" '[ $status = 0 ] && signed "$app" && is "$app" 1'
: >"$SKY_LOG"; run remove --reset-permissions
check "remove --reset-permissions has macOS forget Sky" '[ ! -e "$app" ] && [ "$(logged "tccutil reset All local.hey-sky.sky")" = 1 ]'
run remove
check "remove says so when Sky isn't there" '[ $status != 0 ] && grep -q "isn.t installed" "$out"'

echo "The file to double-click"
fresh; status=0; "./Install Sky.command" >"$out" 2>&1 || status=$?
check "double-click builds and installs it, with no download" '[ $status = 0 ] && signed "$app" && [ "$(xattr -p hey-sky.source "$app")" = "built here" ] && [ ! -s "$work/curl" ] && [ "$(cat "$SKY_LOG")" = "open $app --args --installed" ]'

echo "Left alone"
fresh; mkdir -p "$app/Contents"; echo keep >"$app/keep"; before=$(state)
run; one=$status; run remove; two=$status; run rollback
check "another app named Sky is left alone" '[ $one != 0 ] && [ $two != 0 ] && [ $status != 0 ] && [ "$before" = "$(state)" ]'
fresh; offer 1; size=$(wc -c <install.sh)
for cut in 1500 6000 $(seq $((size - 15)) $((size - 2))); do head -c "$cut" install.sh | sh >/dev/null 2>&1 || true; done
check "an installer cut short does nothing" '[ ! -e "$SKY_FOLDER" ] && [ ! -s "$SKY_LOG" ]'
check "the real tccutil, open and defaults were never reached" '[ ! -e "$work/reached" ]'

echo "$passed passed, $failed failed"
[ "$failed" = 0 ]
