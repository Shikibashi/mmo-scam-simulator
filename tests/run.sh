#!/usr/bin/env bash
set -euo pipefail

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
godot_binary=${MMO_GODOT_BIN:-"$project_dir/.tooling/godot"}
suite=${1:-acceptance}
if (( $# > 0 )); then
	shift
fi

case "$suite" in
	acceptance|balance|endings|depth|content) display_flags=(--headless) ;;
	accessibility) display_flags=(--audio-driver Dummy) ;;
	*) printf 'Unknown suite: %s\n' "$suite" >&2; exit 2 ;;
esac

run_log=$(mktemp -t mmo-sim-test.XXXXXX)
trap 'rm -f -- "$run_log"' EXIT
set +e
"$godot_binary" "${display_flags[@]}" --path "$project_dir" --script "res://tests/$suite.gd" -- "$@" 2>&1 | tee "$run_log"
status=${PIPESTATUS[0]}
set -e
if (( status != 0 )); then
	exit "$status"
fi
if grep -Eq '^(SCRIPT ERROR|ERROR):' "$run_log"; then
	printf 'Godot reported an error despite exiting successfully.\n' >&2
	exit 1
fi
