#!/bin/sh
# Builds an app. Opens, installs and changes nothing else.
# Needs Apple's developer tools. Usage, from the project folder:
#     sh widget/build.sh                      the usage widget alone, in build/
#     sh widget/build.sh sky "path/Sky.app"   Sky: listens for the phrases too
#     sh widget/build.sh download             build/Sky.zip, the file to share
#     sh widget/build.sh signer               who would sign it. Builds nothing
#
# macOS knows an app again by the certificate that signed it, and then keeps its
# permissions from one build to the next. So a code-signing certificate named
# "Sky Signing" signs the build when the keychain has one. SKY_IDENTITY names
# another, or "-" for none. With none the build is signed ad hoc, as before, and
# macOS ties its permissions to that one build. Nothing here makes a
# certificate. UPDATE-PLAN.md says how.
set -eu
cd "$(dirname "$0")/.."
kind=${1:-widget}
identity=${SKY_IDENTITY-Sky Signing}
# A test build hears a pretend microphone. It must not pass for the real Sky.
[ -z "${SKY_FLAGS:-}" ] || identity=-
case $identity in
  '' | -) identity=- ;;
  # Only reads the keychain's list. The name must match whole, quotes and all.
  *) security find-identity -p codesigning 2>/dev/null | grep -qF "\"$identity\"" || identity=- ;;
esac
if [ "$kind" = signer ]; then
  [ "$identity" = - ] || echo "$identity"
  exit 0
fi
case $kind in
  widget) app="build/Hey Sky Usage.app"; name=UsageWidget ;;
  sky) app=$2; name=Sky ;;
  download) app=build/Sky.app; name=Sky ;;
esac
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp widget/Info.plist "$app/Contents/Info.plist"
if [ "$name" = Sky ]; then
  set_text() { plutil -replace "$1" -string "$2" "$app/Contents/Info.plist"; }
  set_text CFBundleIdentifier local.hey-sky.sky
  set_text CFBundleName Sky
  set_text CFBundleExecutable Sky
  set_text HeySkyChatApp com.openai.codex
  set_text NSMicrophoneUsageDescription "Sky listens for a few phrases, such as “Open Sky” and “Close Sky”. Sound is handled on this Mac and never saved or sent."
fi
# SKY_FLAGS is for the tests, which use a pretend microphone.
swiftc -O -target "$(uname -m)-apple-macos26.0" -file-prefix-map "$PWD=." ${SKY_FLAGS:-} \
  widget/Usage.swift widget/Launcher.swift widget/Listener.swift widget/UsageWidget.swift widget/main.swift \
  -o "$app/Contents/MacOS/$name"
if [ "$identity" = - ]; then
  codesign --force --sign - "$app" 2>/dev/null
  signed="ad hoc"
else
  # A failure stops the build. Dropping to ad hoc here would lose the
  # permissions without a word.
  said=$(codesign --force --sign "$identity" "$app" 2>&1) || {
    rm -rf "$app"
    echo "$said" >&2
    echo "\"$identity\" couldn't sign this build. If macOS asks to use its key, choose Allow." >&2
    echo "To build without it, put SKY_IDENTITY=- before the command." >&2
    exit 1
  }
  signed="by \"$identity\""
fi
codesign --verify --strict "$app"
if [ "$kind" = download ]; then
  ditto -c -k --keepParent "$app" build/Sky.zip
  rm -rf "$app"
  app=build/Sky.zip
fi
echo "Built: $app, signed $signed"
