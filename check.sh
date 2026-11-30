#!/usr/bin/env bash
# Import assets, then run the headless test suite. Run before every commit.
# Extra arguments (for example --slow) go to the test runner.
set -uo pipefail
cd "$(dirname "$0")"

log=$(mktemp)
trap 'rm -f "$log"' EXIT

if ! godot --headless --audio-driver Dummy --import >"$log" 2>&1; then
	echo "IMPORT FAILED"
	tail -n 40 "$log"
	exit 1
fi
if grep -qE 'SCRIPT ERROR|Parse Error|ERROR:|Failed to load script' "$log"; then
	echo "IMPORT LOGGED ERRORS"
	grep -E 'SCRIPT ERROR|Parse Error|ERROR:|Failed to load script' "$log" | head -n 20
	exit 1
fi

status=0
godot --headless --audio-driver Dummy -s tests/run_all.gd -- "$@" 2>&1 | tee "$log"
if [[ ${PIPESTATUS[0]} -ne 0 ]]; then
	status=1
fi
if grep -qE 'SCRIPT ERROR|Parse Error|ERROR:|Failed to load script' "$log"; then
	echo "check.sh: the run logged script or engine errors"
	status=1
fi
exit $status
