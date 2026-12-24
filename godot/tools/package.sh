#!/bin/sh
# Builds export/HeroQuest-Windows.zip and export/HeroQuest-Mac.zip.
# Needs the Godot export templates (Editor, Manage Export Templates).
cd "$(dirname "$0")/.." || exit 1
rm -rf export/windows export/mac export/HeroQuest-Windows.zip export/HeroQuest-Mac.zip
mkdir -p export/windows/HeroQuest export/mac/HeroQuest
log=$(mktemp)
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
grep "ERROR" "$log"
rm "$log" export/licences.txt
ls -lh export/*.zip
