#!/usr/bin/env bash
# Compile checks in an isolated project. No test entry points in playable builds.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
python3 scripts/sponsors.py
engine=$(cd -P .meridian && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -R bundles/overdrive "$work/overdrive"
cat tests/{scenarios,combat,terrain,stations,encounters}.mc > "$work/overdrive/scripts/scenarios.mc"
sed -i '/^include display;/a include scenarios;' "$work/overdrive/scripts/sortie.mc"
sed -i '/^    init(input) {/a\        if input.map=="test_profile" {sortie::check_profile()?;return Ok(Self::new(input,0,false,0));}\n        if input.map=="test" {let mut r=Self::new(input,0,false,0);r.sortie=sortie::open(input)?;return Ok(r);}' "$work/overdrive/scripts/main.mc"
sed -i '/^    tick(_) {/a\        if let Some(s)=self.sortie.as_mut() {return s.scenario();}' "$work/overdrive/scripts/main.mc"
case ${1:-} in
    --pressure)
        cp tests/pressure.mc "$work/overdrive/scripts/"
        sed -i '/^include scenarios;/a include pressure;' "$work/overdrive/scripts/sortie.mc"
        sed -i 's/return s.scenario();/return s.pressure_scenario();/' "$work/overdrive/scripts/main.mc"
        ;;
    "") ;;
    *) echo "usage: tests/check.sh [--pressure]" >&2; exit 2 ;;
esac
"$engine/target/gate/mc-bundle-build" build "$work/overdrive" "$work/test.mcbndl" --data "$engine/data"
cd "$engine"
MERIDIAN_CANVAS_TEST="$work/test.mcbndl" cargo test --locked --profile gate -p mc-game --bin meridian -- --ignored --nocapture canvas_scenario
