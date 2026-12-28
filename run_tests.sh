#!/bin/sh
# Imports the project, then runs every */tests/run_tests.gd. Fails on a non-zero exit or a script error.
set -e
cd "$(dirname "$0")"
GODOT="${GODOT:-godot}"
status=0
check() {
	out=$("$@" 2>&1) || status=1
	echo "$out"
	if echo "$out" | grep -qE 'SCRIPT ERROR|Parse Error'; then status=1; fi
}
check "$GODOT" --headless --path . --import
for t in */tests/run_tests.gd; do
	[ -f "$t" ] && check "$GODOT" --headless --path . --script "$t"
done
check "$GODOT" --headless --path . --quit-after 60
exit $status
