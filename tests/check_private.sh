#!/bin/sh
# Looks for this Mac's user name, full name, computer name, home folder, email
# addresses and access keys in the files meant for sharing. Prints file names
# and line numbers only, never the text it found.
set -u
cd "$(dirname "$0")/.."
files="README.md EXTRAS.md SHORTCUTS-SETUP.md setup.sh install.sh Install*.command simple/start.applescript simple/stop.applescript widget tests"
found=0
look() {
  hits=$(grep -rnIiE "$2" $files 2>/dev/null | cut -d: -f1,2)
  if [ -n "$hits" ]; then echo "FOUND $1:"; echo "$hits"; found=1; fi
}
plain() { printf '%s' "$1" | sed 's/[][\.*^$+?(){}|/]/\\&/g'; }
look "user name" "(^|[^a-z])$(plain "$(id -un)")([^a-z]|$)"
for part in $(id -F); do [ ${#part} -gt 3 ] && look "a name" "(^|[^a-z])$(plain "$part")([^a-z]|$)"; done
look "computer name" "$(plain "$(scutil --get LocalHostName)")"
look "home folder" "/Users/[a-z]"
look "email address" "[a-z0-9._%+-]+@[a-z0-9-]+\.[a-z]{2,}"
look "access key" "(sk-[a-z0-9_-]{16,}|gh[pousr]_[a-z0-9]{20,})"
if strings - "build/Hey Sky Usage.app/Contents/MacOS/UsageWidget" 2>/dev/null | grep -q "$HOME"; then
  echo "FOUND home folder in the built widget. Don't share build/."; found=1
fi
[ $found = 0 ] && echo "Nothing found."
exit $found
