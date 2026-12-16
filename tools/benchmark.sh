#!/usr/bin/env bash
# CPU cost of the full game simulation (AI, animation trees, physics, navigation),
# measured unthrottled with --fixed-fps so wall time == work done. Headless: this
# does NOT measure GPU/rendering cost.
# Usage: tools/benchmark.sh [frames] [budget_ms]
set -euo pipefail
GODOT="${GODOT:-godot}"
FRAMES="${1:-1800}"
BUDGET="${2:-8.0}"
cd "$(dirname "$0")/.."
run() { local s e; s=$(date +%s%N); "$GODOT" --headless --path . --fixed-fps 60 --quit-after "$1" res://scenes/main/game.tscn >/dev/null 2>&1; e=$(date +%s%N); echo $(( (e - s) / 1000 )); }
base=$(run 60)              # level build + startup
full=$(run "$FRAMES")
per=$(awk -v a="$full" -v b="$base" -v n="$FRAMES" 'BEGIN { printf "%.3f", (a - b) / 1000.0 / (n - 60) }')
echo "startup+60 frames: $((base / 1000)) ms"
echo "simulation: ${per} ms/frame over $((FRAMES - 60)) frames (budget ${BUDGET} ms)"
awk -v p="$per" -v b="$BUDGET" 'BEGIN { exit (p <= b) ? 0 : 1 }'
