#!/usr/bin/env bash
# Uses the release build on a running emulator: adds a customer, tracks time, and checks that
# it is still there after a restart. Finds bugs that only show up when the code is shrunk.
set -euo pipefail
cd "$(dirname "$0")"

app=com.arnellconsulting.syssla
out=app/build/outputs/smoke-test
mkdir -p "$out"

screen=
# The old file goes first, so a failed dump can't be mistaken for the current screen.
read_screen() {
  screen=$(adb shell 'rm -f /sdcard/screen.xml; uiautomator dump /sdcard/screen.xml 2>&1; cat /sdcard/screen.xml' || true)
}

# Presses the thing with this text or description.
tap() {
  local label=$1 bounds
  for _ in $(seq 20); do
    read_screen
    bounds=$(echo "$screen" | grep -oE "(text|content-desc)=\"$label\"[^>]*bounds=\"[^\"]*\"" |
      head -1 | grep -oE 'bounds="[^"]*"' | grep -oE '[0-9]+' | tr '\n' ' ') || true
    if [ -n "$bounds" ]; then
      # shellcheck disable=SC2086
      set -- $bounds
      adb shell input tap $((($1 + $3) / 2)) $((($2 + $4) / 2))
      return
    fi
    sleep 1
  done
  echo "Not on the screen: $label" >&2
  echo "$screen" | grep -oE '(text|content-desc)="[^"]+"|^[^<]+$' >&2 || true
  adb logcat -d -b crash | tail -40 >&2
  picture failed
  return 1
}
# Back would leave the screen if the keyboard isn't open.
close_keyboard() {
  sleep 1
  if adb shell dumpsys input_method | grep -q 'mInputShown=true'; then adb shell input keyevent KEYCODE_BACK; fi
}
picture() { adb exec-out screencap -p >"$out/$1.png"; }
launch() { adb shell am start -W -n "$app/.MainActivity"; }

adb install -r "$1"
launch
picture first-launch
tap "Add a customer"
tap "Name"
adb shell input text Northwind
tap "Rate per hour"
adb shell input text 1100
close_keyboard
tap "Project 1"
adb shell input text Platform
close_keyboard
tap "Save"
tap "Choose project"
tap "Platform"
sleep 2
picture running
adb shell am force-stop "$app"
launch
tap "Stop timer"
adb shell am force-stop "$app"
launch
picture restarted
tap "Start Northwind, Platform again"
tap "Billing"
sleep 1
picture billing
adb shell pidof "$app"
echo "The release build works."
