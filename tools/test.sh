#!/bin/bash
# Runs every automatic check, the same ones GitHub runs. Needs Godot 4.8 as `godot`, or GODOT=path.
# Usage: tools/test.sh [name ...]    with no name, everything runs
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
LOGS=$(mktemp -d); trap 'rm -rf "$LOGS"' EXIT
ONLY=" $* "; bad=0

check() {
	local name=$1 start=$SECONDS code=0; shift
	[ "$ONLY" = "  " ] || [[ "$ONLY" == *" $name "* ]] || return 0
	timeout 600 "$GODOT" --headless --fixed-fps 60 --path . "$@" > "$LOGS/$name" 2>&1 || code=$?
	# Godot can finish normally after a script error, so look for those too.
	if [ $code -ne 0 ] || grep -qE '^FAIL|SCRIPT ERROR|Parse Error' "$LOGS/$name"; then
		echo "FAILED  $name (exit $code)"; tail -n 60 "$LOGS/$name"; bad=1
	else
		echo "passed  $name ($((SECONDS - start))s)"
	fi
}

timeout 900 "$GODOT" --headless --path . --import > "$LOGS/import" 2>&1 || { cat "$LOGS/import"; echo "FAILED  import"; exit 1; }
for t in career standing touch route map hidden; do check $t -s tests/${t}_test.gd; done
for part in conduct cabin offences own; do check play-$part -s tests/play_test.gd -- $part; done
check drive -- --autodrive --trips=1
if [ "$ONLY" = "  " ] || [[ "$ONLY" == *" drive "* ]]; then
	grep -q '^DONE trip 1' "$LOGS/drive" || { echo "FAILED  drive did not finish its trip"; bad=1; }
fi
exit $bad
