#!/usr/bin/env bash
# Run after build.sh. The sample reuses the same scripts and has its own visual document.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
project="$root/target/cloudbreak"
mkdir -p "$project"/{scripts,view}
cp -R examples/cloudbreak/. "$project/"
cp -R bundles/overdrive/sounds data/music "$project/"
cp target/stable/wasm32-unknown-unknown/release/overdrive.wasm "$project/scripts/"
cp target/view/wasm32-unknown-unknown/release/overdrive_view.wasm "$project/view/view.wasm"
cd .meridian
tool() {
    local name=$1
    shift
    if [[ -n ${MERIDIAN_TOOLS:-} ]]; then
        "$MERIDIAN_TOOLS/$name" "$@"
    else
        cargo run --profile gate -p mc-mappack --bin "$name" -- "$@"
    fi
}
tool mc-bundle-build build "$project" "$root/target/cloudbreak.mcbndl" --data data --playable "$root/maps/skyline.mcmap"
tool mc-mapcheck --data data "$root/target/cloudbreak.mcbndl"
