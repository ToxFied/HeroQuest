#!/bin/sh
# Builds origin/main and sends it to every installed copy of the game. Runs on the Mac mini.
# Usage: scripts/release.sh [--dry-run]
set -eu
cd "$(dirname "$0")/.."
site=hq-861c76
[ "$(uname -m)" = arm64 ] && system_profiler SPHardwareDataType | grep -q "Mac mini" || { echo "Run this on the Mac mini."; exit 1; }
free=$(df -g /System/Volumes/Data | awk 'NR == 2 {print $4}')
[ "$free" -ge 2 ] || { echo "Only $free GB free. A build needs 2."; exit 1; }

git fetch -q --tags origin main
commit=$(git rev-parse origin/main)
home=$(git show "$commit:godot/src/updates.gd" | sed -n 's/^const HOME := "\(.*\)"$/\1/p')
version=$(git show "$commit:godot/project.godot" | sed -n 's/^config\/version="\(.*\)"$/\1/p')
live=$(curl -fsS --retry 3 "${home}latest.json" | python3 -c 'import json, sys; print(json.load(sys.stdin)["version"])')
newest=$(printf '%s\n%s\n' "$live" "$version" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)
if [ "$live" = "$version" ] || [ "$newest" = "$live" ]; then
	echo "Nothing to send: $live is out and main is at $version. Raise config/version in godot/project.godot to send an update."
	exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git archive "$commit" | tar -x -C "$work"
cd "$work"
# Everything an update pack can't change: the project settings and Godot itself.
base=$({ sed '/^config\/version=/d' godot/project.godot; godot --version; } | shasum -a 256 | cut -c1-12)
sed -i '' "s/^config\/base=.*/config\/base=\"$base\"/" godot/project.godot
sed -i '' -E "s/^(application\/(file|product)_version)=.*/\1=\"$version.0\"/; s/^(application\/(short_)?version)=.*/\1=\"$version\"/" godot/export_presets.cfg
echo "Building $version from $(echo "$commit" | cut -c1-7)"
make test
godot --headless --path godot --import >/dev/null 2>&1 || true
godot/tests/run.sh
godot/tools/package.sh

secret=$(basename "$home")
out="$work/site/$secret"
mkdir -p "$out"
for system in Windows Mac; do
	godot --headless --path godot --export-pack "$system" "$out/$(echo $system | tr A-Z a-z)-$version.pck" >/dev/null 2>&1
done
python3 - "$out" "$version" "$base" "https://github.com/ToxFied/HeroQuest/releases/tag/v$version" <<'P'
import hashlib, json, pathlib, sys
out, version, base, page = pathlib.Path(sys.argv[1]), *sys.argv[2:]
files = {}
for system, name in (("windows", "windows"), ("macos", "mac")):
    pack = out / f"{name}-{version}.pck"
    assert 5e6 < pack.stat().st_size < 25 * 2**20, f"{pack.name} is {pack.stat().st_size} bytes and Cloudflare takes up to 25 MB"
    files[system] = {"file": pack.name, "sha256": hashlib.sha256(pack.read_bytes()).hexdigest()}
(out / "latest.json").write_text(json.dumps({"version": version, "base": base, "page": page, "files": files}))
P

# The packaged Mac app updates itself to a pretend next version before anybody gets this one.
next=$(echo "$version" | awk -F. '{print $1 "." $2 "." $3 + 1}')
BASE=$base godot/tests/updates.sh macos - "$out/mac-$version.pck" "$next" "$(find "$work/godot/export/mac" -path '*Contents/MacOS/*' -type f)"

if [ "${1:-}" = --dry-run ]; then echo "Dry run: $version works and was not sent."; exit 0; fi
gh release view "v$version" -R ToxFied/HeroQuest >/dev/null 2>&1 ||
	gh release create "v$version" -R ToxFied/HeroQuest --target "$commit" --title "HeroQuest $version" --generate-notes
gh release upload "v$version" -R ToxFied/HeroQuest --clobber godot/export/HeroQuest-Windows.zip godot/export/HeroQuest-Mac.zip
npx -y wrangler@latest deploy --name "$site" --assets site --compatibility-date 2026-12-01 >"$work/deploy.log" 2>&1 || { cat "$work/deploy.log"; exit 1; }
for try in 1 2 3 4 5 6; do
	curl -fsS "${home}latest.json" | cmp -s - "$out/latest.json" && break
	[ "$try" = 6 ] && { echo "Cloudflare still has the old version."; exit 1; }
	sleep 10
done
for pack in "$out"/*.pck; do curl -fsS "$home$(basename "$pack")" | cmp - "$pack"; done
echo "$version is out."
