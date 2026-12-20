#!/usr/bin/env bash
# Add a controller only in a disposable local view. Requires ./build.sh first.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${MERIDIAN_REEL:-$PWD/target/reel}/official"
src="${MERIDIAN_OUTPUT:-$PWD/target}/official"
mkdir -p "$out"
if [[ "$src" -ef "$out" ]]; then
    echo "Choose a separate directory for MERIDIAN_REEL" >&2
    exit 1
fi
cp -R "$src/overdrive" "$out/"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R bundles/overdrive "$work/overdrive"
cp tests/reel.mc "$work/overdrive/scripts/"
sed -i '
/^include radios;/a include reel;
/^    seed: u32,/a\    took: u32, delay:u32, held:u32,
s/"boss" | "flight"/"boss" | "flight" | "siege" | "testudo" | "perimeter" | "duel" | "resolute" | "eclipse" | "crownfall" | "carillon" | "casimir"/
s/if d.stage == "boss" {/if d.stage=="testudo" || d.stage=="perimeter" {d.seed=108;}\n            if d.stage=="carillon" {d.room=9;d.mission=1;d.selected=2;}\n            if d.stage=="casimir" {d.room=17;d.mission=4;d.selected=1;}\n            if d.stage=="duel" {d.room=7;}\n            if d.stage=="resolute" {d.room=14;d.stage="duel".into();}\n            if d.stage=="eclipse" {d.room=22;d.stage="duel".into();}\n            if d.stage=="crownfall" {d.room=29;d.stage="duel".into();}\n            if d.stage == "boss" || d.stage=="duel" {/
s/let inspect = ui.input/let inspect = self.shot_list(ui) || ui.input/
s/\[self.command(ui); 4\]/[if self.recording(){self.flyby()}else{self.command(ui)};4]/
' "$work/overdrive/scripts/canvas/cockpit.mc"
for anchor in 'include reel;' 'took: u32' 'd.stage=="duel"' 'self.shot_list(ui)' 'self.flyby()' '"flight" | "siege"'; do
    if ! grep -qF "$anchor" "$work/overdrive/scripts/canvas/cockpit.mc"; then
        echo "Recording hook missing ($anchor). Check the cockpit source." >&2
        exit 1
    fi
done
"${MERIDIAN_TOOLS:-$PWD/.meridian/target/gate}/mc-bundle-build" build "$work/overdrive" "$out/overdrive/bundle.mcbndl" --data "${MERIDIAN_DATA:-$PWD/.meridian/data}"
