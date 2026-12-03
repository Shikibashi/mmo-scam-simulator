#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
if [[ $# -ne 1 || ! -x "$1" ]]; then
    printf 'Usage: %s /absolute/path/to/full-linux-game.x86_64\n' "$0" >&2
    exit 2
fi
mkdir -p store/screenshots .tooling
capture_profile=$(mktemp -d "$PWD/.tooling/capture-profile.XXXXXX")
export XDG_DATA_HOME="$capture_profile"
for scenario in books roadmap dossier internet reckoning; do
    "$1" --display-driver x11 --audio-driver Dummy --resolution 1920x1080 -- \
        "--showcase=$scenario" "--capture=$PWD/store/screenshots/$scenario.png"
done
python3 store/verify_store.py --require-screenshots
