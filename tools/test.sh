#!/bin/bash
# Runs every automatic check, the same ones GitHub runs. Needs Godot 4.8 as `godot`, or GODOT=path.
# Usage: tools/test.sh [name ...]    with no name, everything runs
# Checks run side by side, one per processor and four at most. Each must keep its own save file (Career.test_path).
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
LOGS=$(mktemp -d); trap 'rm -rf "$LOGS"' EXIT
ONLY=" $* "; JOBS=$(nproc); [ "$JOBS" -le 4 ] || JOBS=4
names=()

run() {
	local name=$1 start=$SECONDS code=0; shift
	timeout 600 "$GODOT" --headless --fixed-fps 60 --path . "$@" > "$LOGS/$name" 2>&1 || code=$?
	# Godot can finish normally after a script error, so look for those too.
	if [ $code -ne 0 ] || grep -qE '^FAIL|SCRIPT ERROR|Parse Error' "$LOGS/$name" \
			|| { [ "$name" = drive ] && ! grep -q '^DONE trip 1' "$LOGS/drive"; }; then
		echo "FAILED  $name (exit $code)"
		grep -E -A2 "^FAIL|ERROR:|Parse Error" "$LOGS/$name" | head -n 12; echo "..."; tail -n 6 "$LOGS/$name"
	else
		echo "passed  $name ($((SECONDS - start))s)"; touch "$LOGS/$name.passed"
	fi
}

check() {
	[ "$ONLY" = "  " ] || [[ "$ONLY" == *" $1 "* ]] || return 0
	while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do wait -n; done
	names+=("$1"); run "$@" &
}

timeout 900 "$GODOT" --headless --path . --import > "$LOGS/import" 2>&1 || { cat "$LOGS/import"; echo "FAILED  import"; exit 1; }
# New tests/*_test.gd files, and new parts of play_test.gd (its functions without arguments), run without a change here.
for f in tests/*_test.gd; do
	t=$(basename "$f" _test.gd)
	[ "$t" = play ] || check "$t" -s "$f"
done
for part in $(sed -n 's/^func _\([a-z_]*\)() -> void:.*/\1/p' tests/play_test.gd | grep -vx initialize); do
	check "play-$part" -s tests/play_test.gd -- "$part"
done
check drive -- --autodrive --trips=1
wait
[ ${#names[@]} -gt 0 ] || { echo "No check has that name"; exit 1; }
for n in "${names[@]}"; do [ -f "$LOGS/$n.passed" ] || bad=1; done
exit ${bad:-0}
