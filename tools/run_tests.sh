#!/usr/bin/env bash
# Runs the full automated suite headless and FAILS if Godot logged any runtime
# script error -- Godot 4.4 offers no in-engine hook for those, so we scan the log.
# Usage: tools/run_tests.sh [godot-binary]   (env GODOT overrides)
set -uo pipefail
GODOT="${GODOT:-${1:-godot}}"
cd "$(dirname "$0")/.."
LOG="$(mktemp)"
# Two passes: Godot imports scenes (glTF models) after the textures they depend on, and a single
# --import run can exit after the texture batch.
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . res://tests/test_runner.tscn -- --junit=test-results.xml 2>&1 | tee "$LOG"
status=${PIPESTATUS[0]}
# Known-benign engine noise in headless CI. The exit-time leak reports were inspected with
# --verbose: they are AudioStreamPlayback objects held by the dummy audio driver and pending
# SceneTreeTimers at the instant of quit -- engine shutdown, not game-logic leaks (KI-008).
errors="$(grep -E 'SCRIPT ERROR|^ERROR:' "$LOG" \
  | grep -vE 'resources still in use at exit|ObjectDB instances leaked|Condition "status < 0" is true. Returning: ERR_CANT_OPEN|Parse JSON failed|Pages in use exist at exit' || true)"
if [ -n "$errors" ]; then
  echo
  echo "==== runtime errors detected in log ===="
  echo "$errors" | sort | uniq -c
  status=1
fi
rm -f "$LOG"
exit $status
