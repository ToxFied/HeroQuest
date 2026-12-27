#!/bin/sh
# Runs the rules tests, the screen tests and the bot playthroughs side by side, eight at a time.
# Extra arguments go to every part, for example: tests/run.sh --runs=60
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
export out
extra="$*"
export extra
{
	for part in maps goals rules; do echo "$part 0"; done
	for part in resume win typed menus moves extras; do echo "$part ui"; done
	echo "fingers ui --touch"
	for party in 0 1 2 3 4; do
		for difficulty in easy medium impossible; do echo "$difficulty $party"; done
	done
} | xargs -P 8 -L 1 sh -c '
	# A home of its own, so tests never touch a real save.
	export HOME="$out/home_$0$1"
	mkdir -p "$HOME"
	if [ "$1" = ui ]; then
		godot --headless --path . res://tests/ui_tests.tscn -- --part=$0 $2
	else
		godot --headless --path . --script tests/run_tests.gd -- --part=$0 --party=$1 $extra
	fi >"$out/$0$1.log" 2>&1 || touch "$out/failed"'
for part in maps goals rules resume win typed menus moves extras fingers easy medium impossible; do
	cat "$out/$part"*.log | grep "checks\|wins\|FAIL\|SCRIPT ERROR"
done
code=0
[ -e "$out/failed" ] && code=1
grep -q "SCRIPT ERROR" "$out"/*.log && code=1
rm -r "$out"
exit $code
