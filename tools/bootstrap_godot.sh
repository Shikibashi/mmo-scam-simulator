#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
mkdir -p .tooling
cd .tooling

version=4.7.2
editor_sha=cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4
templates_sha=f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011

download() {
    local file=$1 checksum=$2 query=$3
    if [[ ! -f "$file" ]]; then
        curl --fail --location --retry 2 --max-time 240 --output "$file.part" "https://downloads.godotengine.org/?version=$version&flavor=stable&$query"
        mv -- "$file.part" "$file"
    fi
    printf '%s  %s\n' "$checksum" "$file" | sha256sum --check
}

download godot.zip "$editor_sha" 'slug=linux.x86_64.zip&platform=linux'
download templates.tpz "$templates_sha" 'slug=export_templates.tpz&platform=templates'
if [[ ! -x godot ]]; then
    unzip -joq godot.zip
    mv -- "Godot_v$version-stable_linux.x86_64" godot
fi
unzip -oq templates.tpz 'templates/linux_release.x86_64' 'templates/windows_release_x86_64.exe' 'templates/version.txt'
./godot --version
