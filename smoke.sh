#!/bin/sh
# Install the app on the emulator, open it, and report any crash as a workflow annotation.
adb install app/build/outputs/apk/release/app-release.apk
adb logcat -c; adb logcat -b crash -c
adb shell am start -W -n com.sortedindia.app/com.google.androidbrowserhelper.trusted.LauncherActivity
sleep 25
adb logcat -b crash -d > crash.txt
adb logcat -d | grep -E "AndroidRuntime|sortedindia|TWALauncher|OriginVerif|cr_Origin" | tail -30 > info.txt
enc() { sed 's/%/%25/g' | awk '{printf "%s%%0A", $0}'; }
echo "::notice title=crash::$(grep -vE '^-+ beginning' crash.txt | cut -c 32- | head -40 | enc)"
echo "::notice title=info::$(cut -c 19-260 info.txt | enc)"
adb shell pidof com.sortedindia.app && echo "::notice title=alive::app process is running" || echo "::notice title=alive::app process is NOT running"
