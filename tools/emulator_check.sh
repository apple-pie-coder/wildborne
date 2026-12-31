#!/usr/bin/env bash
# Lets the game play itself (scripts/debug/smoke_test.gd) on an emulated phone. Made for the
# Linux computers of GitHub, which have Android's emulator tools and /dev/kvm. The package has
# to be an x86_64 one that starts with the check:
#   WB_EXPORT=debug WB_ANDROID_ABI=x86_64 WB_ANDROID_ARGS="-- --smoke-test" tools/export.sh android
#   tools/emulator_check.sh builds/android/Wildborne.apk
set -uo pipefail
package="$1"; system="system-images;android-34;google_apis;x86_64"; game=org.wildborne.game
sdk="${ANDROID_HOME:?}"; tools="$sdk/cmdline-tools/latest/bin"; adb="$sdk/platform-tools/adb"
tell() { echo "::$1 title=Android::$2"; }
fail() { tell error "$1"; exit 1; }
# One tool makes the phone in ~/.config, the other looks for it in ~/.android, unless both are told.
export ANDROID_USER_HOME="$HOME/.android" ANDROID_AVD_HOME="$HOME/.android/avd"; mkdir -p "$ANDROID_AVD_HOME"
sudo chmod 666 /dev/kvm || fail "no KVM on this computer"
"$tools/sdkmanager" --install emulator platform-tools "$system" >sdk.log 2>&1 || fail "the emulator could not be fetched: $(tail -c 300 sdk.log | tr '\n' ' ')"
echo no | "$tools/avdmanager" create avd --force --name phone --package "$system" >>sdk.log 2>&1 || fail "no phone could be made: $(tail -c 300 sdk.log | tr '\n' ' ')"
"$sdk/emulator/emulator" -list-avds 2>/dev/null | grep -qx phone || fail "the emulator does not know the phone"
settings="$ANDROID_AVD_HOME/phone.avd/config.ini"
printf 'hw.ramSize=6144\nhw.cpu.ncore=4\nhw.lcd.width=540\nhw.lcd.height=1200\nhw.lcd.density=240\ndisk.dataPartition.size=6G\nhw.gpu.enabled=yes\nhw.gpu.mode=swiftshader_indirect\n' >>"$settings"
"$sdk/emulator/emulator" -avd phone -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -memory 6144 -cores 4 -no-metrics >emulator.log 2>&1 & phone=$!
timeout 240 "$adb" wait-for-device || fail "no phone appeared: $(tail -c 700 emulator.log | tr '\n' ' ')"
for i in $(seq 150); do kill -0 $phone 2>/dev/null || fail "the emulator ended: $(tail -c 700 emulator.log | tr '\n' ' ')"; [ "$("$adb" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 2; done
[ "$("$adb" shell getprop sys.boot_completed | tr -d '\r')" = 1 ] || fail "the phone did not start"
"$adb" shell settings put global window_animation_scale 0; "$adb" shell settings put secure immersive_mode_confirmations confirmed
for i in 1 2 3; do "$adb" install -r "$package" >install.log 2>&1 && break; sleep 10; done
grep -q Success install.log || fail "it could not be installed: $(tail -c 400 install.log | tr '\n' ' ')"
"$adb" logcat -G 8M; "$adb" logcat -c
"$adb" logcat -v time >phone.log 2>&1 &
"$adb" logcat -b events -v time >events.log 2>&1 &
# A phone that has only just started sometimes ignores the first request. Asked again only while the
# game has never run: one that began and ended by itself is a fault, and is reported as one.
is_running() { "$adb" shell pidof $game >/dev/null 2>&1; }
open_game() {
  local try s; : >launch.log
  for try in 1 2 3 4 5; do
    echo "request $try:" >>launch.log; "$adb" shell monkey -p $game -c android.intent.category.LAUNCHER 1 >>launch.log 2>&1
    for s in $(seq "${WB_OPEN_SECONDS:-15}"); do if is_running || grep -aq "smoke: " phone.log; then return 0; fi; sleep 1; done
  done
  return 1
}
# What Android itself wrote down about the last end of the game: reason=5 (CRASH NATIVE) and so on.
how_it_ended() { "$adb" shell dumpsys activity exit-info $game 2>/dev/null | tr -d '\r' | grep -aoE '(^| )reason=[0-9]+ .*|description=.*' | head -2 | tr '\n' ' ' | cut -c1-300; }
# What Android did with the game's window, and which of its settings changed: 1 and 2 are the network.
what_android_did() { tr -d '\r' <events.log | grep -aE "configuration_changed|(wm|am)_[a-z_]*(relaunch|destroy|finish|kill|died|crash|anr).*$game" | tail -8 | cut -c1-180 | tr '\n' ' '; }
settings_of_phone() { "$adb" shell am get-config 2>/dev/null | tr -d '\r' | sed -n 's/^config: //p' | head -1; }
# The connection to the phone may stumble. Gone is only what is missing three times in a row.
is_gone() { local try; for try in 1 2 3; do is_running && return 1; sleep 2; done; return 0; }
at_first="$(settings_of_phone)"
open_game || fail "the phone never opened the game: $(tail -c 700 launch.log | tr '\r\n' '  ')"
echo "opened with $(grep -c '^request' launch.log) request(s)"
last=0; ended=""; again=0
for i in $(seq 400); do
  sleep 5; grep -qE "smoke: (PASS|FAIL)$|smoke: FAIL took" <(tr -d '\r' <phone.log) && break
  # Something to look at from the time while it plays.
  now="$(grep -c 'smoke: ' phone.log)"; [ "$now" = "$last" ] || { "$adb" exec-out screencap -p >android.png 2>/dev/null; last=$now; }
  [ "$i" -ge 6 ] && is_gone || continue
  how="$(how_it_ended)"
  # While a new phone sets itself up it also closes programs for reasons of its own. When it says so,
  # and the game had not said a word yet, it is opened again. A crash, a hang or a lack of memory never is.
  # Reopening its window ends a game of Godot too: it stops itself then, which is reason=2 with status=9.
  if [ "$again" -lt 2 ] && ! grep -aq "smoke: " phone.log && { grep -qE 'reason=(8|1[0-9]) ' <<<"$how" ||
      { grep -q 'reason=2 .*status=9' <<<"$how" && grep -aqE "wm_[a-z_]*relaunch.*$game" events.log; }; }; then
    again=$((again + 1)); tell notice "the phone closed the game before it began ($how), opened again. $(what_android_did)"; open_game && continue
  fi
  ended=" It was opened and ended by itself. The phone says: ${how:-nothing}."; break
done
"$adb" logcat -d -b crash >crash.log 2>&1
grep -aoE "smoke: .*" phone.log | tr -d '\r'
if grep -aq "smoke: PASS" phone.log && ! grep -aq "smoke: FAIL" phone.log; then
  tell notice "starts, draws, plays, saves and loads: $(grep -aoEm1 'smoke: .*' phone.log | tr -d '\r')"
  now="$(settings_of_phone)"; [ "$now" = "$at_first" ] || tell notice "the phone changed its settings meanwhile, and the game stayed open. Before: $at_first Now: $now"
else
  tell error "the check did not pass.${ended:-} Last words: $(grep -aoE 'smoke: .*' phone.log | tail -4 | tr '\r\n' '  ')"
  grep -aE "godot|Godot|vulkan|FATAL|lowmemory|am_proc" phone.log | tail -60
  tell error "from the phone: $( (grep -aE ' E/| F/' phone.log | grep -aE 'godot|[Vv]ulkan|FATAL|lmkd|wildborne|F/DEBUG' | tail -8; echo; head -c 900 crash.log) | tr '\r\n' '  ' | cut -c1-1500)"
  tell error "what Android did: $(what_android_did)"
  tell error "from its graphics: $(grep -aE -B1 -A3 'VkEncoder|vulkan.*(rror|ail)|VK_ERROR' phone.log | cut -c1-220 | sort -u | head -14 | tr '\r\n' '  ' | cut -c1-1800)"
  exit 1
fi
