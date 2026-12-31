#!/usr/bin/env bash
# Uses the release build on a running emulator, like a person would: adds a customer, tracks and
# corrects time, unlocks the amounts with a fingerprint, and checks that the hours are still there
# after a restart. Finds bugs that only show up when the code is shrunk.
set -euo pipefail
cd "$(dirname "$0")"

app=com.arnellconsulting.syssla
out=app/build/outputs/smoke-test
mkdir -p "$out"

step() { echo "== $*"; }
picture() { adb exec-out screencap -p >"$out/$1.png"; }
launch() { adb shell am start -W -n "$app/.MainActivity" >/dev/null; }
restart() {
  adb shell am force-stop "$app"
  launch
}

screen=
# The old file goes first, so a failed dump can't be mistaken for the current screen.
read_screen() {
  screen=$(adb shell 'rm -f /sdcard/screen.xml; uiautomator dump /sdcard/screen.xml 2>&1; cat /sdcard/screen.xml' || true)
}
words() { echo "$screen" | grep -oE '(text|content-desc)="[^"]+"|^[^<]+$' || true; }

# Waits for something with this text or description, and remembers where its middle is.
x= y=
see() {
  local label=$1 attribute=${2:-(text|content-desc)} bounds
  for _ in $(seq 20); do
    read_screen
    bounds=$(echo "$screen" | grep -oE "$attribute=\"$label\"[^>]*bounds=\"[^\"]*\"" |
      head -1 | grep -oE 'bounds="[^"]*"' | grep -oE '[0-9]+' | tr '\n' ' ') || true
    if [ -n "$bounds" ]; then
      # shellcheck disable=SC2086
      set -- $bounds
      x=$((($1 + $3) / 2)) y=$((($2 + $4) / 2))
      return
    fi
    sleep 1
  done
  echo "Not on the screen: $label" >&2
  words >&2
  adb logcat -d -b crash | tail -40 >&2
  picture failed
  exit 1
}
tap() {
  see "$@"
  adb shell input tap "$x" "$y"
}
# Only the field has a description, the label beside it has the same words as text.
fill() {
  tap "$1" content-desc
  sleep 2 # typing before the field is ready loses the first letter
  adb shell input text "$2"
  sleep 1
  # Back would leave the screen if the keyboard isn't open.
  if adb shell dumpsys input_method | grep 'mInputShown=true' >/dev/null; then adb shell input keyevent KEYCODE_BACK; fi
}
finger() {
  adb emu finger touch "$1" >/dev/null
  sleep 1
  adb emu finger remove >/dev/null
}

adb shell svc power stayon true
adb install -r "$1"
width=$(adb shell wm size | grep -oE '[0-9]+x' | tail -1 | tr -d x)

step "Add a customer with a rate and a project"
launch
picture 1-first-launch
tap "Add a customer"
fill "Name" Northwind
fill "Rate per hour" 1100
fill "Project 1" Platform
picture 2-new-customer
tap "Save"

step "Start the timer"
tap "Choose project"
panel=$y
tap "Platform"
sleep 2
picture 3-running

step "The timer still runs after a restart, and stops"
restart
sleep 2
picture 4-running-after-restart
# The screen can't be read while the clock ticks. The stop button is to the right in the
# panel that had "Choose project". If this misses, there is no entry to find below.
adb shell input tap $((width - 180)) "$panel"
sleep 1

step "Edit the entry"
tap "Northwind, Platform"
see "Edit entry"
for _ in $(seq 6); do tap "Start 5 minutes earlier"; done
fill "What did you do\?" Planning
see "0[.,]50 h"
picture 5-edit
tap "Save"

step "The entry is still there after a restart"
restart
see "[^\"]*Planning"
see "0[.,]50 h"
picture 6-entry-after-restart

step "Amounts can't be shown on a phone without a screen lock"
tap "Billing"
see "Amount hidden"
picture 7-billing
tap "Show"
sleep 1
see "Amounts are hidden"

step "Add a fingerprint to the phone"
adb shell locksettings set-pin 1234
forward="(More|MORE|I agree|I AGREE|Agree|AGREE|Next|NEXT|Start|START)"
adb shell am start -a android.settings.FINGERPRINT_ENROLL >/dev/null
for _ in $(seq 40); do
  read_screen
  found=$(words)
  echo "$found" | cut -c1-60 | tr '\n' ' ' && echo
  if echo "$found" | grep -qiE '"Fingerprint added"|"Done"'; then
    break
  elif echo "$found" | grep -qE "\"$forward\""; then
    tap "$forward"
  elif echo "$found" | grep -qiE 'PIN'; then
    adb shell input text 1234
    adb shell input keyevent KEYCODE_ENTER
  else
    finger 1
  fi
  sleep 1
done
adb shell dumpsys fingerprint | grep -m1 '"count":' || true
adb shell am force-stop com.android.settings

step "The wrong finger doesn't show the amounts, the right one does"
launch
tap "Billing"
tap "Show"
see "Show amounts"
sleep 1
picture 8-fingerprint
finger 2
sleep 1
see "Show amounts"
finger 1
see "Amounts are showing"
see "550 kr"
picture 9-amounts-visible-is-black

step "Amounts are hidden again after leaving the app"
adb shell input keyevent KEYCODE_HOME
sleep 1
launch
see "Amounts are hidden"
see "Amount hidden"

step "Start the same work again"
tap "Timer"
tap "Start Northwind, Platform again"
sleep 2
picture 10-started-again
adb shell pidof "$app" >/dev/null
echo "The release build works."
