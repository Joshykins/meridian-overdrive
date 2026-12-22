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
# The headless client is silent and has no base sound library, so recipes that
# borrow an engine sound can't resolve there.
echo '(sounds: {})' > "$work/overdrive/sounds/sounds.ron"
cp tests/reel.mc tests/showroom.mc "$work/overdrive/scripts/"
sed -i '
/^include radios;/a include reel;\ninclude showroom;
/^        if self.paused || self.map.phase == DEFEAT/i\        if self.stage == "panels" { return self.showroom(ui, out); }
/^    seed: u32,/a\    took: u32, delay:u32, held:u32,
s/"boss" | "flight"/"boss" | "flight" | "siege" | "testudo" | "perimeter" | "duel" | "resolute" | "eclipse" | "leviathan" | "naval" | "crownfall" | "carillon" | "casimir" | "panels" | "handoff" | "beams" | "loss-arc" | "loss-edict" | "loss-regency" | "revive-arc" | "revive-edict" | "revive-regency"/
s/if d.stage == "boss" {/if d.stage.starts_with("loss-") || d.stage.starts_with("revive-") {d.seed=if d.stage.starts_with("loss-") {71033} else {71034};d.selected=if d.stage.ends_with("-edict") {1} else if d.stage.ends_with("-regency") {2} else {0};d.room=d.selected as i32*6;d.stage="loss".into();}\n            if d.stage=="beams" {d.room=11;d.seed=71032;d.mission=9;}\n            if d.stage=="handoff" {d.room=2;d.seed=71031;}\n            if d.stage=="testudo" || d.stage=="perimeter" {d.seed=108;}\n            if d.stage=="carillon" {d.room=9;d.mission=1;d.selected=2;}\n            if d.stage=="casimir" {d.room=17;d.mission=4;d.selected=1;}\n            if d.stage=="duel" {d.room=5;}\n            if d.stage=="resolute" {d.room=11;d.stage="duel".into();}\n            if d.stage=="eclipse" {d.room=17;d.stage="duel".into();}\n            if d.stage=="leviathan" {d.room=23;d.stage="duel".into();}\n            if d.stage=="naval" {d.room=19;d.mission=3;d.stage="siege".into();}\n            if d.stage=="crownfall" {d.room=29;d.stage="duel".into();}\n            if d.stage == "boss" || d.stage=="duel" {/
s/let inspect = ui.input/let inspect = self.shot_list(ui) || ui.input/
s/\[self.command(ui); 4\]/[if self.recording(){self.flyby()}else{self.command(ui)};4]/
' "$work/overdrive/scripts/canvas/cockpit.mc"
# The handoff reel shortens combat only in this disposable build. It
# exercises the real station, purchase, cooldown and gate handlers.
sed -i '/^        self.t += 1;/a\        if self.b.seed == 71031 { self.demo(); }\n        if self.b.seed == 71032 && self.t == 1 { self.beam_demo(); }\n        if matches(self.b.seed, 71033 | 71034) { self.loss_demo(); }' "$work/overdrive/scripts/sortie.mc"
cat tests/handoff.mc tests/beams.mc tests/losses.mc >> "$work/overdrive/scripts/sortie.mc"
for anchor in 'self.showroom(ui, out)' 'include showroom;' 'include reel;' 'took: u32' 'd.stage=="duel"' 'self.shot_list(ui)' 'self.flyby()' '"flight" | "siege"'; do
    if ! grep -qF "$anchor" "$work/overdrive/scripts/canvas/cockpit.mc"; then
        echo "Recording hook missing ($anchor). Check the cockpit source." >&2
        exit 1
    fi
done
"${MERIDIAN_TOOLS:-$PWD/.meridian/target/gate}/mc-bundle-build" build "$work/overdrive" "$out/overdrive/bundle.mcbndl" --data "${MERIDIAN_DATA:-$PWD/.meridian/data}"
