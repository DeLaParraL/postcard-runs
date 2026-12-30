#!/bin/bash
# Opens the built app on a simulator with each sample runner and saves a picture of each tab.
set -euo pipefail
app=$(find build/Build/Products/Debug-iphonesimulator -maxdepth 1 -name PostcardRuns.app)
id=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")
phone=$(xcrun simctl list devices available | grep -E '^ +iPhone' | grep -oE '[0-9A-F-]{36}' | head -1)
xcrun simctl boot "$phone" || true
xcrun simctl bootstatus "$phone" -b > /dev/null
xcrun simctl status_bar "$phone" override --time 9:41 || true
xcrun simctl install "$phone" "$app"
mkdir -p screenshots
shot() {
  name=$1; shift
  xcrun simctl launch --terminate-running-process "$phone" "$id" "$@" > /dev/null
  sleep 6
  xcrun simctl io "$phone" screenshot "screenshots/$name.png"
}
shot goal -sample firstDay
shot today-run -sample freshMorning
shot today-rest -sample tiredMorning
shot today-numbers -sample weekNine
for tab in progress postcards learn; do shot "$tab" -sample weekNine -tab "$tab"; done
