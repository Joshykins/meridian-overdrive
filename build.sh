#!/usr/bin/env bash
# Build from the public project files. The historical Rust guests are references only.
set -euo pipefail
cd "$(dirname "$0")"
root=$PWD
mode=overdrive
out="${MERIDIAN_OUTPUT:-$root/target}"
dest="$out/official/$mode"
mkdir -p "$dest/maps"
if [[ -z ${MERIDIAN_TOOLS:-} ]]; then
    engine=$(cd -P .meridian && pwd)
    (cd "$engine" && ./scripts/script-kit.sh && cargo build --locked --profile gate -p mc-mappack --bins)
    # Canvas can sample terrain only in the local view. Bake the shared
    # contour when building from source so all pilots use the same map.
    (cd "$engine" && cargo build --locked --profile gate -p mc-map --lib)
    rustc --edition 2021 maps/source/ridges.rs -L "dependency=$engine/target/gate/deps" \
        --extern "mc_map=$engine/target/gate/libmc_map.rlib" -o "$out/ridges"
    "$out/ridges" >"$out/relief.mc"
    if ! cmp -s "$out/relief.mc" bundles/overdrive/scripts/relief.mc; then
        cp "$out/relief.mc" bundles/overdrive/scripts/
    fi
    MERIDIAN_TOOLS="$engine/target/gate"
fi
data="${MERIDIAN_DATA:-$root/.meridian/data}"
build() {
    local project=$1 target=$2
    shift 2
    "$MERIDIAN_TOOLS/mc-bundle-build" build "$root/bundles/$project" "$target" --data "$data" "$@"
    "$MERIDIAN_TOOLS/mc-mapcheck" --data "$data" "$target"
}
if [[ ${1:-} != --cloudbreak ]]; then
    build "$mode" "$dest/bundle.mcbndl"
    build "$mode" "$out/$mode.mcbndl" --playable "$root/maps/skyline.mcmap"
    cp listing.ron "$dest/"
    cp -R "data/arcade/media/$mode/." "$dest/"
    cp maps/*.mcmap maps/*.ron "$dest/maps/"
    cp template.ron "$dest/"
fi
build cloudbreak "$out/cloudbreak.mcbndl" --playable "$root/maps/skyline.mcmap"
# Only an explicit refresh updates the downloads tracked with the sources.
if [[ ${1:-} == --refresh-playable ]]; then
    cp "$out/overdrive.mcbndl" "$out/cloudbreak.mcbndl" playable/
    cp "$dest/bundle.mcbndl" playable/overdrive-module.mcbndl
fi
