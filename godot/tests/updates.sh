#!/bin/sh
# Plays out an update for real: serves a newer version, lets an installed copy fetch it, starts it again.
# Usage: tests/updates.sh <system> <old pack> <new pack> <new version> [app]
# The app is the exported game. Without one, Godot itself runs the old pack.
system=$1 old=$2 new=$3 version=$4 app=$5
work=$(mktemp -d)
export HOME="$work/home"
mkdir -p "$HOME" "$work/site"
port=$((20000 + $$ % 20000))
python3 -m http.server "$port" --bind 127.0.0.1 --directory "$work/site" >/dev/null 2>&1 &
server=$!
trap 'kill $server 2>/dev/null; rm -rf "$work"' EXIT

offer() { # version, pack, base
	cp "$2" "$work/site/$1.pck"
	python3 - "$1" "$2" "$3" "$system" >"$work/site/latest.json" <<'P'
import hashlib, json, sys
version, pack, base, system = sys.argv[1:]
print(json.dumps({"version": version, "base": base, "page": "https://example.com/", "files": {system: {"file": version + ".pck", "sha256": hashlib.sha256(open(pack, "rb").read()).hexdigest()}}}))
P
}
play() { # seconds
	if [ -n "$app" ]; then set -- "$1" "$app"; else set -- "$1" godot --main-pack "$old"; fi
	seconds=$1; shift
	# The game has to quit by itself: a release build holds back what it prints, and a kill loses it.
	"$@" --headless --max-fps 60 --quit-after $((seconds * 60)) -- "--updates=http://127.0.0.1:$port/" >"$work/log" 2>&1 &
	game=$!
	for wait in $(seq $((seconds + 20))); do kill -0 $game 2>/dev/null || break; sleep 1; done
	kill $game 2>/dev/null && echo "The game did not quit." >>"$work/log"
	wait $game 2>/dev/null
	sed -n 's/^HeroQuest \([0-9.]*\)$/\1/p' "$work/log"
}
expect() { # what, wanted, got
	if [ "$2" = "$3" ]; then echo "ok: $1"; else echo "FAILED: $1 (wanted '$2', got '$3')"; cat "$work/log"; exit 1; fi
}
note() { find "$HOME" -name current.json -exec cat {} \;; }

base=${BASE:-dev}
echo '{"broken' >"$work/site/latest.json"
first=$(play 6)
[ -n "$first" ] || { echo "FAILED: the game never said its version"; cat "$work/log"; exit 1; }
expect "bad news from the server is ignored" "" "$(note)"
offer "$version" "$new" "another"
play 6 >/dev/null
expect "a version that needs a full download is not fetched" "" "$(note)"
offer "$version" "$new" "$base"
echo spoiled >>"$work/site/$version.pck"
play 6 >/dev/null
expect "a damaged download is thrown away" "" "$(note)"
offer "$version" "$new" "$base"
expect "the old version runs while the new one downloads" "$first" "$(play 8)"
expect "the next start is the new version" "$version" "$(play 6)"
grep -q "SCRIPT ERROR" "$work/log" && { cat "$work/log"; exit 1; }
expect "it keeps working without a server" "$version" "$(kill $server; play 6)"
# A version that never reaches the title screen.
python3 - "$(find "$HOME" -name current.json)" <<'P'
import json, sys
note = json.load(open(sys.argv[1])); note["tries"] = 3
json.dump(note, open(sys.argv[1], "w"))
P
expect "a version that keeps crashing is dropped" "$first" "$(play 6)"
expect "and remembered" '{"bad":"'"$version"'"}' "$(note)"
