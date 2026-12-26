#!/bin/sh
# Hey Sky setup helper. Run from this folder:
#
#   sh setup.sh check         looks only; changes nothing
#   sh setup.sh copy start    copies a script, ready to paste into Shortcuts
#   sh setup.sh copy stop
#   sh setup.sh widget        builds the usage widget into build/
#
# It never opens or quits ChatGPT or Skydive, turns on a setting, or grants a
# permission. macOS keeps those steps for you; README.md lists them.
set -eu
cd "$(dirname "$0")"

say() { printf '%-9s %s\n' "$1" "$2"; }

installed() { # Asks macOS where an app is, without opening it.
  osascript -l JavaScript -e "ObjC.import('AppKit');
    \$.NSWorkspace.sharedWorkspace.URLForApplicationWithBundleIdentifier('$1').isNil() ? 'no' : 'yes'"
}

check() {
  version=$(sw_vers -productVersion)
  if [ "${version%%.*}" -ge 26 ]; then say OK "macOS $version"; else say MISSING "macOS 26 or later (this is $version)"; fi
  for app in "ChatGPT com.openai.codex" "Skydive com.openai.sky.dive"; do
    if [ "$(installed "${app#* }")" = yes ]; then say OK "${app%% *}"
    else say MISSING "${app%% *}: install ChatGPT for Mac and set up Skydive in it first"; fi
  done
  names=$(shortcuts list)
  for name in "Hey Sky" "Stop Skydive"; do
    if printf '%s\n' "$names" | grep -Fxq "$name"; then say OK "Shortcut named $name"
    else say MISSING "Shortcut named $name"; fi
  done
  for name in start stop; do
    if osacompile -o "$(mktemp -d)/x.scpt" "simple/$name.applescript"; then say OK "simple/$name.applescript compiles"
    else say BROKEN "simple/$name.applescript"; fi
  done
  if xcrun --find swiftc >/dev/null 2>&1; then say OK "Developer tools, for the optional widget"
  else say OPTIONAL "Developer tools are missing. Only the widget needs them"; fi
  if [ -d "build/Hey Sky Usage.app" ]; then say OK "Widget is built"; else say OPTIONAL "Widget isn't built"; fi
  say "BY HAND" "Voice Control, its commands and permissions can't be checked from here"
}

case "${1:-}" in
  check) check ;;
  copy)
    case "${2:-}" in start|stop) ;; *) echo "Say: sh setup.sh copy start   or: copy stop" >&2; exit 2 ;; esac
    pbcopy < "simple/$2.applescript"
    echo "Copied simple/$2.applescript. Paste it over everything in the Run AppleScript action." ;;
  widget) sh widget/build.sh ;;
  *) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
