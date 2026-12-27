#!/bin/sh
# Builds HeroQuest-Windows.zip, HeroQuest-Mac.zip and HeroQuest-Android.apk in export/.
# Needs the Godot export templates (Editor, Manage Export Templates). The Android app also needs
# Java, the Android build tools and the signing key, and is left out without that key.
cd "$(dirname "$0")/.." || exit 1
rm -rf export/windows export/mac export/HeroQuest-*
mkdir -p export/windows/HeroQuest export/mac/HeroQuest
log=$(mktemp)
trap 'rm -f "$log" licences.txt export/licences.txt' EXIT
godot --headless --path . --import >"$log" 2>&1
godot --headless --path . --export-release Windows export/windows/HeroQuest/HeroQuest.exe >>"$log" 2>&1 || { cat "$log"; exit 1; }
godot --headless --path . --export-release Mac export/mac/HeroQuest.zip >>"$log" 2>&1 || { cat "$log"; exit 1; }
godot --headless --path . --script tools/package/licences.gd 2>/dev/null | sed -n "/^HeroQuest is made/,\$p" >export/licences.txt
for system in windows mac; do cp export/licences.txt "export/$system/HeroQuest/Licences.txt"; done
cp "tools/package/Windows, read me.txt" "export/windows/HeroQuest/Read me.txt"
cp "tools/package/Mac, read me.txt" "export/mac/HeroQuest/Read me.txt"
ditto -x -k export/mac/HeroQuest.zip export/mac/HeroQuest
rm export/mac/HeroQuest.zip
(cd export/windows && zip -9 -q -r -X ../HeroQuest-Windows.zip HeroQuest)
(cd export/mac && zip -9 -q -r -X -y ../HeroQuest-Mac.zip HeroQuest)

key=~/.config/heroquest/android
if [ -f "$key.keystore" ]; then
	cp export/licences.txt licences.txt  # An APK has no folder to put it in.
	ANDROID_HOME=${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools} \
		JAVA_HOME=${JAVA_HOME:-$(/usr/libexec/java_home)} \
		GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$key.keystore \
		GODOT_ANDROID_KEYSTORE_RELEASE_USER=heroquest \
		GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$(cat "$key.password") \
		godot --headless --path . --export-release Android export/HeroQuest-Android.apk >>"$log" 2>&1 || { cat "$log"; exit 1; }
	rm -f export/HeroQuest-Android.apk.idsig
else
	echo "No $key.keystore, so no Android app."
fi
grep "ERROR" "$log"
ls -lh export/HeroQuest-*
