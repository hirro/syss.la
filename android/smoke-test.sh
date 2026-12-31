#!/usr/bin/env bash
# Uses the release build on a running emulator: adds a customer, tracks time, and checks that
# it is still there after a restart. Finds bugs that only show up when the code is shrunk.
set -euo pipefail
cd "$(dirname "$0")"

app=com.arnellconsulting.syssla
out=app/build/outputs/smoke-test
mkdir -p "$out"

# Presses the thing with this text or description.
tap() {
  local label=$1 bounds
  for _ in $(seq 20); do
    adb shell uiautomator dump /sdcard/screen.xml >/dev/null 2>&1 || true
    bounds=$(adb shell cat /sdcard/screen.xml | grep -oE "(text|content-desc)=\"$label\"[^>]*bounds=\"[^\"]*\"" |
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
  adb shell cat /sdcard/screen.xml >&2
  return 1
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
adb shell input keyevent KEYCODE_BACK # closes the keyboard
tap "Project 1"
adb shell input text Platform
adb shell input keyevent KEYCODE_BACK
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
