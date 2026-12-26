#!/bin/sh
# Installs Sky, updates it, puts the last copy back, or removes it.
#
# In the project folder, double-click "Install Sky.command", or in Terminal:
#
#     sh install.sh               install, or update
#     sh install.sh rollback      put back the copy from before the last change
#     sh install.sh remove
#
# That builds Sky from the source in the folder. It never downloads.
#
# Without the project, once Sky is published, this line downloads the built app:
#
#     curl -fsSL https://raw.githubusercontent.com/OWNER/hey-sky/main/install.sh | sh
#
# Other words go after "sh -s --", as in: | sh -s -- remove
#
# Add --dry-run to read what would happen. It changes nothing.
#
# A first install is one step. It puts Sky in your own Applications folder and
# opens it. It needs no password, unless a certificate of yours signs it: then
# macOS may ask for your login password to use its key. macOS then asks whether
# Sky may use the microphone. Sky also adds itself to your login items, so it is ready after a
# restart.
#
# An update says what it will do, then copies the Sky you have to "Sky backups"
# beside it and checks that copy before it replaces anything. Rollback puts the
# newest backup back.
#
# macOS knows Sky again by the certificate that signed it. Built here with a
# certificate named "Sky Signing" in your keychain, Sky keeps its permissions
# from one update to the next. With no certificate Sky is signed ad hoc, and
# macOS ties its permissions to the exact build, so an update loses them. macOS
# asks for the microphone again. The Accessibility switch can look on but do
# nothing, until Sky is taken off that list and added again. Each run says which
# of the two to expect. No certificate is made for you and nothing is reset. Add
# --reset-permissions to have macOS forget all of Sky's permissions and ask anew.
main() {
  set -eu
  download=${SKY_DOWNLOAD:-https://github.com/OWNER/hey-sky/releases/latest/download/Sky.zip}
  folder=${SKY_FOLDER:-"$HOME/Applications"} # Only the tests change these two.
  app="$folder/Sky.app"
  backups="$folder/Sky backups"
  id=local.hey-sky.sky

  what=install dry='' reset='' switch=''
  for word; do
    case $word in
      remove | rollback) what=$word ;;
      --dry-run | plan) dry=yes ;;
      --reset-permissions) reset=yes ;;
      --switch-source) switch=yes ;;
      *) refuse "This installer doesn't know \"$word\"." ;;
    esac
  done
  if [ -e "$app" ] && [ "$(name "$app")" != "$id" ]; then
    refuse "Another app named Sky is already in $folder. Move or rename it first."
  fi
  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  "sky_$what"
}

sky_install() {
  version=$(sw_vers -productVersion)
  [ "${version%%.*}" -ge 26 ] || refuse "Sky needs macOS 26 or later. This is $version."
  [ "$(uname -m)" = arm64 ] || refuse "Sky needs a Mac with Apple silicon."
  found=$(osascript -l JavaScript -e "ObjC.import('AppKit');
    \$.NSWorkspace.sharedWorkspace.URLForApplicationWithBundleIdentifier('com.openai.sky.dive').isNil() ? 'no' : 'yes'")
  [ "$found" = yes ] || refuse "Skydive wasn't found. Install ChatGPT for Mac, set up Skydive in it, then try again."

  # Run as a file in the project folder, this builds from the source there and
  # never downloads. Only the published line, which has no file, downloads.
  here=${SKY_SOURCE:-}
  if [ -z "$here" ] && [ -f "$0" ] && [ -f "$(dirname "$0")/widget/build.sh" ]; then
    here=$(cd "$(dirname "$0")" && pwd)
  fi
  if [ -n "$here" ]; then
    kind="built here"
    how="Build Sky from the source in \"$here\". Nothing is downloaded."
    signer=$(cd "$here" && sh widget/build.sh signer 2>/dev/null) || signer=''
    [ -z "$signer" ] || how="$how
  - Sign it with the certificate \"$signer\". macOS may ask for your login password,
    to use its key."
  else
    kind=downloaded
    how="Download Sky from $download"
    signer='?'
    case $download in # The placeholder could be someone else's account.
      *OWNER*) refuse "Sky isn't published yet. In the project folder, double-click \"Install Sky.command\"." ;;
    esac
  fi
  # A label on the app says how it came, and stays on its backups. Copies from
  # before the label were all built here, because nothing was published then.
  if [ -e "$app" ]; then
    had=$(xattr -p hey-sky.source "$app" 2>/dev/null || echo "built here")
    [ "$kind" = "$had" ] || [ -n "$switch" ] ||
      refuse "The Sky you have was $had. This would replace it with one that is $kind. Add --switch-source if you mean that."
  fi

  keep
  tell "$([ -e "$app" ] && echo Updating || echo Installing) Sky." "$how" "the new Sky"
  [ -z "$dry" ] || return 0
  if [ -n "$here" ]; then
    echo "Building Sky…"
    (cd "$here" && sh widget/build.sh sky "$work/Sky.app" >/dev/null) || refuse "Sky couldn't be built from the source in \"$here\"."
  else
    echo "Downloading Sky…"
    curl -fsSL "$download" -o "$work/Sky.zip" || refuse "The download didn't work."
    ditto -x -k "$work/Sky.zip" "$work"
  fi
  codesign --verify --strict "$work/Sky.app" 2>/dev/null || refuse "Sky didn't arrive in one piece. Try again."
  [ "$(name "$work/Sky.app")" = "$id" ] || refuse "That isn't Sky."
  if [ "$signer" = '?' ]; then
    signer=$(signed_by "$work/Sky.app")
    keep "$work/Sky.app"
    signature
    [ -z "$keeps" ] || echo "The Sky you have is signed by it too, so macOS should keep its permissions."
  else
    [ "$(signed_by "$work/Sky.app")" = "$signer" ] || refuse "The new Sky isn't signed the way this said it would be."
    said=$keeps
    keep "$work/Sky.app"
    if [ -n "$said" ] && [ -z "$keeps" ]; then
      echo "\"$signer\" has the name of the certificate that signed the Sky you have, but it is"
      echo "another one. So after all:"
      again
    fi
  fi
  xattr -w hey-sky.source "$kind" "$work/Sky.app"
  # The same build keeps its permissions, so it isn't replaced for nothing.
  if [ -z "$reset" ] && [ -e "$app" ] && diff -r "$app" "$work/Sky.app" >/dev/null 2>&1; then
    echo "That is the Sky you already have. Nothing was changed."
    return
  fi
  change
  if [ -n "$keeps" ]; then
    echo "Sky is installed. Say \"Open Sky\"."
  else
    echo "Sky is installed. Choose Allow when it asks for the microphone, then say \"Open Sky\"."
  fi
}

sky_rollback() {
  last=''
  for copy in "$backups"/Sky\ 2*; do
    if [ -e "$copy" ]; then last=$copy; fi
  done
  [ -n "$last" ] || refuse "There's no backup to put back."
  whole "$last" || refuse "The newest backup is damaged: $last"
  signer=$(signed_by "$last")
  keep "$last"
  tell "Putting back an earlier Sky." "Take the copy in \"$last\"." "that earlier Sky"
  [ -z "$dry" ] || return 0
  ditto "$last" "$work/Sky.app"
  same "$last" "$work/Sky.app" || refuse "The backup couldn't be copied whole."
  change
  echo "The earlier Sky is back."
}

sky_remove() {
  [ -e "$app" ] || refuse "Sky isn't installed."
  echo "Removing Sky. In this order:"
  echo "  - Stop Sky if it is running. Skydive isn't touched."
  echo "  - Take Sky out of your login items. Delete \"$app\" and Sky's saved settings."
  if [ -n "$reset" ]; then
    echo "  - $forgets"
  else
    echo "macOS keeps Sky's permissions on its lists. Add --reset-permissions to have it"
    echo "forget them, or paste this later: tccutil reset All $id"
  fi
  [ ! -d "$backups" ] || echo "Backups stay in \"$backups\". Delete that folder if you don't want them."
  [ -z "$dry" ] || { echo "This was a dry run. Nothing was changed."; return 0; }
  close_sky
  outside "$app/Contents/MacOS/Sky" --forget # The login item.
  rm -r "$app"
  outside defaults delete "$id" 2>/dev/null || true
  forget
  echo "Sky is removed."
}

# Says what is about to happen, before anything does. $1 is the heading, $2 is
# where the copy comes from and $3 is what to call it.
tell() {
  backup="$backups/Sky (the date and time)"
  [ -n "$dry" ] || while backup="$backups/Sky $(date '+%Y-%m-%d %H.%M.%S')"; [ -e "$backup" ]; do sleep 1; done
  echo "$1 In this order:"
  echo "  - $2"
  if [ -e "$app" ]; then
    echo "  - Copy the Sky you have now to \"$backup\""
    echo "    and check that the copy matches it. Earlier backups are kept as they are."
    if [ -n "$(running)" ]; then
      echo "  - Stop Sky. It can't hear you until it is open again. Skydive isn't touched."
    else
      echo "  - Sky isn't running, so nothing is stopped."
    fi
  fi
  [ -z "$reset" ] || echo "  - $forgets"
  echo "  - Put $3 in \"$app\" and open it."
  signature
  if [ -n "$reset" ] || [ ! -e "$app" ]; then
    echo "macOS then asks for the microphone as Sky opens: choose Allow. It asks for"
    echo "Accessibility the first time Skydive pauses or its voice is off."
  elif [ -n "$keeps" ]; then
    echo "No permission is reset. The Sky you have is signed by it too, so macOS should"
    echo "keep its permissions and not ask again."
  else
    old=$(signed_by "$app")
    case $signer in
      '')
        [ -z "$old" ] || echo "The Sky you have is signed by \"$old\", and this copy isn't."
        echo "No permission is reset. macOS ties Sky's permissions to the exact build, so:"
        ;;
      '?') echo "No permission is reset. Unless the same certificate signed the Sky you have:" ;;
      *) echo "No permission is reset. The Sky you have isn't signed by it, so this one time:" ;;
    esac
    again
    echo "To have macOS forget Sky's permissions and ask anew, add --reset-permissions."
    case $signer in '' | '?') ;; *)
      echo "That is the tidier way for this one change. Later updates signed by"
      echo "\"$signer\" should keep the permissions."
      ;;
    esac
  fi
  [ ! -e "$app" ] || echo "To go back afterwards, run this again with the word rollback."
  [ -z "$dry" ] || echo "This was a dry run. Nothing was changed."
}

again() { # What to expect when macOS doesn't take the new copy for the old one.
  echo "  - Microphone: expect macOS to ask again as Sky opens. Choose Allow."
  echo "  - Accessibility: the Sky switch can look on but do nothing. If Sky can't"
  echo "    press Continue or Start Voice, open System Settings > Privacy & Security >"
  echo "    Accessibility, remove Sky with the minus button, and turn it on again"
  echo "    when Sky asks."
}

# macOS knows an app again by its designated requirement. With a certificate
# that is "signed by this one". Ad hoc, it is "exactly this build". $signer is
# the name on the new copy's certificate, nothing for ad hoc, or "?" for a
# download that isn't here yet. $keeps is set when macOS should take the new
# copy, $1, for the Sky in place. Until the copy is here, the name has to do.
signed_by() { codesign -dvv "$1" 2>&1 | sed -n 's/^Authority=//p' | head -1; }
requires() { codesign -d -r- "$1" 2>/dev/null | sed -n 's/^.*designated => //p'; }
keep() {
  keeps=''
  case $signer in '' | '?') return 0 ;; esac
  [ -z "$reset" ] && [ -e "$app" ] || return 0
  if [ -n "${1:-}" ]; then
    [ "$(requires "$app")" != "$(requires "$1")" ] || keeps=yes
  elif [ "$(signed_by "$app")" = "$signer" ]; then
    keeps=yes
  fi
}
signature() {
  case $signer in
    '') echo "This copy is signed ad hoc, with no certificate." ;;
    '?') echo "How this copy is signed shows once it is downloaded." ;;
    *) echo "This copy is signed by the certificate \"$signer\"." ;;
  esac
}

# Puts the checked copy in $work where Sky lives. Until the backup is checked,
# the Sky in place is left alone and running.
change() {
  if [ -e "$app" ]; then
    whole "$app" || refuse "The Sky you have is damaged, so a backup of it can't be trusted. To replace it anyway, remove it first."
    mkdir -p "$backups"
    ditto "$app" "$backup" && same "$app" "$backup" || {
      rm -rf "$backup"
      rmdir "$backups" 2>/dev/null || true # Only if it holds nothing else.
      refuse "The backup didn't match the Sky you have."
    }
  fi
  close_sky
  forget
  mkdir -p "$folder"
  rm -rf "$app" # A checked copy of it is in the backups by now.
  mv "$work/Sky.app" "$app" || stop "Sky couldn't be put in $folder. If you had one before, this puts it back: sh install.sh rollback"
  outside open "$app" --args --installed
}

forgets="Have macOS forget every permission it holds for Sky (local.hey-sky.sky):
    Microphone, Accessibility and any other. No other app is affected."
forget() { # Only when asked for, and only Sky's own permissions.
  [ -n "$reset" ] || return 0
  outside tccutil reset All "$id" >/dev/null ||
    echo "macOS couldn't reset Sky's permissions. Paste this to try again: tccutil reset All $id" >&2
}

# What reaches beyond Sky's own folder: permissions, settings, the login item
# and opening the app. The tests set SKY_FOLDER, and then these are only written
# to SKY_LOG and never run.
outside() {
  if [ -n "${SKY_FOLDER:-}" ]; then echo "$*" >>"${SKY_LOG:-/dev/null}"; else "$@"; fi
}

name() { plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist" 2>/dev/null || true; }
whole() { codesign --verify --strict "$1" 2>/dev/null && [ "$(name "$1")" = "$id" ]; }
same() { diff -r "$1" "$2" >/dev/null 2>&1 && whole "$2"; } # Every file alike, and still signed.
stop() { printf '\n%s\n' "$1" >&2; exit 1; }
refuse() { stop "$1
Nothing was changed."; }

running() { # Only the Sky in this folder, by its full path.
  ps -axww -o pid=,comm= | awk -v path="$app/Contents/MacOS/Sky" '{ pid = $1; sub(/^ *[0-9]+ /, ""); if ($0 == path) print pid }'
}
close_sky() { # Asks only this copy of Sky to quit. Skydive isn't affected.
  sky=$(running)
  [ -n "$sky" ] || return 0
  kill $sky 2>/dev/null || true
  for _ in 1 2 3 4 5 6 7 8 9 10; do # macOS can't open the new one until this has ended.
    [ -n "$(running)" ] || break
    sleep 0.5
  done
  [ -z "$(running)" ] || stop "Sky was asked to quit but is still running, so it wasn't replaced. Quit it, then try again."
  sleep 1
}

# Last and in braces, so that a download cut short does nothing.
{ main "$@"; }
