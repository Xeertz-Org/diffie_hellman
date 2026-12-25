#!/usr/bin/env bash
set -euo pipefail

platform=$1
cpu=$2
echo "Checking $platform on $cpu"
parts="$GITHUB_WORKSPACE/.github/release/client"
target="$GITHUB_WORKSPACE/packages/diffie_hellman_native"
flutter_version=3.50.4
flutter_revision=fd84ba6db81a704a5cc59ea539c3ecc244c930b3
if [[ ! -d "$RUNNER_TEMP/flutter" ]]; then
  git clone --quiet --single-branch --depth=1 --branch "$flutter_version" https://github.com/flutter/flutter.git "$RUNNER_TEMP/flutter"
fi
test "$(git -C "$RUNNER_TEMP/flutter" rev-parse HEAD)" = "$flutter_revision"
export FLUTTER_SUPPRESS_ANALYTICS=true
export PATH="$RUNNER_TEMP/flutter/bin:$PATH"
flutter --version
work="$RUNNER_TEMP/$platform-$cpu"
mkdir "$work"
cd "$work"
flutter create --no-pub --empty --org dev.localprobe --platforms="$platform" dhcheck
cd dhcheck
cp "$parts/main.dart" "$parts/probe.dart" lib/
cat > pubspec.yaml <<YAML
name: dhcheck
publish_to: none
version: 1.0.0+1
environment:
  sdk: ^3.13.0
dependencies:
  flutter: {sdk: flutter}
  diffie_hellman: {path: "$GITHUB_WORKSPACE"}
  diffie_hellman_native: {path: "$target"}
YAML
flutter pub get
app=dev.localprobe.dhcheck
case "$platform" in
  ios)
    test "$(uname -m)" = "$cpu"
    flutter build ios --simulator --debug --no-pub --no-codesign
    bundle=build/ios/iphonesimulator/Runner.app
    lipo "$bundle/Frameworks/diffie_hellman_native.framework/diffie_hellman_native" -verify_arch "$cpu"
    device=$(xcrun simctl list devices available -j | jq -er '[.devices | to_entries[] | select(.key | contains(".iOS-")) | .value[] | select(.name|startswith("iPhone")) | .udid] | last')
    echo "Booting iOS simulator"
    xcrun simctl boot "$device"
    trap 'xcrun simctl shutdown "$device" || true' EXIT
    xcrun simctl bootstatus "$device" -b
    xcrun simctl install "$device" "$bundle"
    pid=$(xcrun simctl launch "$device" "$app" | awk 'END{print $NF}')
    [[ $pid =~ ^[0-9]+$ ]]
    logs() {
      xcrun simctl spawn "$device" log show --last 5m --style compact --predicate "process == \"Runner\" AND processIdentifier == $pid AND eventMessage CONTAINS \"DH_CHECK\""
    }
    ;;
  android)
    if [[ $cpu == arm ]];then
      abi=armeabi-v7a
      image='system-images;android-30;google_apis;x86'
    else
      abi=x86_64
      image='system-images;android-37.2;default;x86_64'
    fi
    flutter build apk --release --no-pub --split-per-abi --target-platform "android-$cpu"
    apk="build/app/outputs/flutter-apk/app-$abi-release.apk"
    unzip -Z1 "$apk" | grep -Fx "lib/$abi/libdiffie_hellman_native.so"
    sdk="$ANDROID_HOME/cmdline-tools/latest/bin"
    export PATH="$ANDROID_HOME/platform-tools:$PATH" ANDROID_SERIAL=emulator-5580
    unset ANDROID_SDK_HOME
    export ANDROID_USER_HOME="$work/emulator-user"
    export ANDROID_EMULATOR_HOME="$work/emulator-settings"
    export ANDROID_AVD_HOME="$work/avd"
    mkdir -p "$ANDROID_USER_HOME" "$ANDROID_EMULATOR_HOME" "$ANDROID_AVD_HOME"
    "$sdk/sdkmanager" "emulator" "$image"
    printf 'no\n' | "$sdk/avdmanager" create avd --name dhcheck --package "$image" --device pixel_7 --path "$ANDROID_AVD_HOME/dhcheck.avd"
    test -s "$ANDROID_AVD_HOME/dhcheck.avd/config.ini"
    if [[ ! -s "$ANDROID_AVD_HOME/dhcheck.ini" ]];then
      printf 'avd.ini.encoding=UTF-8\npath=%s/dhcheck.avd\ntarget=%s\n' "$ANDROID_AVD_HOME" "$(cut -d';' -f2 <<< "$image")" > "$ANDROID_AVD_HOME/dhcheck.ini"
    fi
    "$ANDROID_HOME/emulator/emulator" -list-avds | grep -Fx dhcheck
    if [[ ! -w /dev/kvm ]]; then
      if ! command -v setfacl >/dev/null;then sudo apt-get -y install acl;fi
      sudo setfacl -m "u:$(id -un):rw" /dev/kvm
    fi
    "$ANDROID_HOME/emulator/emulator" -accel-check
    "$ANDROID_HOME/emulator/emulator" -avd dhcheck -port 5580 -memory 2304 -cores 2 -no-window -no-snapshot -no-boot-anim -no-audio -no-metrics -gpu swiftshader > ../boot.log 2>&1 &
    emulator_pid=$!
    trap 'adb emu kill || true' EXIT
    for ((i=0;i<120;i++)); do
      kill -0 "$emulator_pid" 2>/dev/null || { tail -40 ../boot.log; exit 1; }
      if [[ $(adb get-state 2>/dev/null || true) == device ]]; then break; fi
      sleep 2
    done
    timeout 30 adb wait-for-device || { tail -40 ../boot.log; exit 1; }
    for ((i=0;i<120;i++)); do
      if [[ $(adb shell getprop sys.boot_completed) == 1 ]]; then break; fi
      sleep 1
    done
    test "$(adb shell getprop sys.boot_completed)" = 1
    adb shell getconf PAGE_SIZE
    adb shell getprop ro.build.version.release
    adb shell getprop ro.product.cpu.abilist
    adb shell getprop ro.dalvik.vm.native.bridge
    adb shell getprop ro.product.cpu.abilist | grep -F "$abi"
    adb install -r "$apk"
    adb shell dumpsys package "$app" | grep -E 'primaryCpuAbi|secondaryCpuAbi' || true
    adb shell am start -W -n "$app/.MainActivity"
    pid=$(adb shell pidof "$app")
    [[ $pid =~ ^[0-9]+$ ]]
    logs() {
      adb logcat -d --pid="$pid" -v raw -s flutter:I '*:S'
    }
    ;;
  *) exit 2 ;;
esac
for ((i=0;i<70;i++)); do
  logs > client.log
  if grep -Eq 'DH_CHECK (PASS|ERROR)' client.log; then break; fi
  sleep 2
done
grep 'DH_CHECK' client.log
grep -Fq "DH_CHECK PASS" client.log
