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
  local label=$1 attribute=${2:-(text|content-desc)} bounds
  for _ in $(seq 20); do
    read_screen
    bounds=$(echo "$screen" | grep -oE "$attribute=\"$label\"[^>]*bounds=\"[^\"]*\"" |
      head -1 | grep -oE 'bounds="[^"]*"' | grep -oE '[0-9]+' | tr '\n' ' ') || true
    if [ -n "$bounds" ]; then
      # shellcheck disable=SC2086
      set -- $bounds
      y=$((($2 + $4) / 2))
      adb shell input tap $((($1 + $3) / 2)) "$y"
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
  if adb shell dumpsys input_method | grep 'mInputShown=true' >/dev/null; then adb shell input keyevent KEYCODE_BACK; fi
}
# Only the field has a description, the label beside it has the same words as text.
fill() {
  tap "$1" content-desc
  sleep 2 # typing before the field is ready loses the first letter
  adb shell input text "$2"
  close_keyboard
}
picture() { adb exec-out screencap -p >"$out/$1.png"; }
launch() { adb shell am start -W -n "$app/.MainActivity"; }

adb install -r "$1"
width=$(adb shell wm size | grep -oE '[0-9]+x' | tail -1 | tr -d x)
launch
picture first-launch
tap "Add a customer"
fill "Name" Northwind
fill "Rate per hour" 1100
fill "Project 1" Platform
tap "Save"
tap "Choose project"
panel=$y
tap "Platform"
sleep 2
picture running
adb shell am force-stop "$app"
launch
sleep 2
picture still-running
# The screen can't be read while the clock ticks. The stop button is to the right in the
# panel that had "Choose project". If this misses, there is no entry to find below.
adb shell input tap $((width - 180)) "$panel"
sleep 1
adb shell am force-stop "$app"
launch
picture restarted
tap "Billing"
sleep 1
picture billing
tap "Timer"
tap "Start Northwind, Platform again"
sleep 2
picture started-again
adb shell pidof "$app"
echo "The release build works."
