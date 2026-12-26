#!/bin/sh
# Builds an app. Opens, installs and changes nothing else.
# Needs Apple's developer tools. Usage, from the project folder:
#     sh widget/build.sh                      the usage widget alone, in build/
#     sh widget/build.sh sky "path/Sky.app"   Sky: listens for the phrases too
#     sh widget/build.sh download             build/Sky.zip, the file to share
set -eu
cd "$(dirname "$0")/.."
kind=${1:-widget}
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
  set_text NSMicrophoneUsageDescription "Sky listens for “Open Sky” and “Close Sky”. Sound is handled on this Mac and never saved or sent."
fi
# SKY_FLAGS is for the tests, which use a pretend microphone.
swiftc -O -target "$(uname -m)-apple-macos26.0" -file-prefix-map "$PWD=." ${SKY_FLAGS:-} \
  widget/Usage.swift widget/Launcher.swift widget/Listener.swift widget/UsageWidget.swift widget/main.swift \
  -o "$app/Contents/MacOS/$name"
codesign --force --sign - "$app" 2>/dev/null
codesign --verify --strict "$app"
if [ "$kind" = download ]; then
  ditto -c -k --keepParent "$app" build/Sky.zip
  rm -rf "$app"
  app=build/Sky.zip
fi
echo "Built: $app"
