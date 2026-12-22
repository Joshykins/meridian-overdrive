# Overdrive audio

## Reprisal and Pilum

The `od-*.wav` clips are 48 kHz stereo, 16-bit PCM. They combine original
filtered noise, pressure pulses, drifting partials and short stereo reflections
with material from Meridian's Obligation, Verdict, Exarch and repeater F
renders. No external recordings were used. Playback levels and related
variations live in `bundles/overdrive/sounds/sounds.ron`.

Reprisal uses separate attacks for the opening, split and finishing shots.
The recovery follows the actual reload rate. Casimir's collapse begins when
the field turns around, with its main impact 400 ms into the clip.

Pilum's charge is a single performance split across `od-charge.wav`,
`od-charge-mid.wav`, `od-charge-high.wav` and `od-charged.wav`. They start at
charge ticks 8, 20, 32 and 48 and crossfade over 74 ms. Keep their playback
rates at unity and adjust all four gains together. Releasing early omits the
remaining clips, including the full-charge accent.

## Losing and rebuilding a ship

Each fighter has its own `od_down_*`, `od_crash_*` and `od_revive_*` cue,
ending in `arc`, `edict` or `regency`. `od_cookoff` plays three times while the
Shrike falls. They are written in `sounds.ron` over Meridian's blast and death
recipes and use no samples.

The Reprisal's break at 0.83 s matches `SEIZE` in `wreckage.mc`. The last beat
of every rebuild lands at 1.27 s, on `WHOLE`. Move the sound and the constant
together. The music ducks from the loss until the rebuild begins.

## Music

The playable scores live in [music](../bundles/overdrive/music). Keep
[data/music](../data/music) in sync for standalone edits. The
[canvas](../bundles/overdrive/scripts/canvas.mc) selects a score by region.
Mission 9 takes priority in every region. Pausing and opening a menu duck the
current score without changing its key.

| Region or encounter | Score | Tempo | Part to listen for |
| --- | --- | --- | --- |
| 0 · Reef | [Slipwake](../bundles/overdrive/music/overdrive_twin_shoals.ron) | 116 | A clean picked figure over low strings gives way to the original melody. |
| 1 · Mesa | [Copper Sun](../bundles/overdrive/music/overdrive_amber_veld.ron) | 104 | Hand drums in threes and a sliding guitar over an E pedal. |
| 2 · Glacier | [Glass Meridian](../bundles/overdrive/music/overdrive_frostline.ron) | 148 | Glass bells answer sustained strings over broken drums. |
| 3 · Strait | [Undertow](../bundles/overdrive/music/overdrive_erebus_strait.ron) | 126 | A low guitar doubles the half-time groove. |
| 4 · Caldera | [Kiln](../bundles/overdrive/music/overdrive_cinder_cauldron.ron) | 138 | Toms and a single distorted guitar in 3/4. |
| Boss | [Black Meridian](../bundles/overdrive/music/overdrive_boss.ron) | 144 | Two drop-C rhythm guitars, picked bass and the old Ninth Vector call on lead guitar. |

The campaign view also uses the original **Afterlight** for non-boss waves
from six onward.

Black Meridian runs for 56 bars. The left and right parts have separate
pick timing, tuning and voicings. The short low notes are palm mutes. The
longer chords stagger the root, fifth and octave into a shared distortion
chain on each side. Change the pickup tone in the `overdrive_bridge` and
`overdrive_humbucker` patches, and the amp drive and cabinet EQ in the score.
Overlapping notes on `overdrive_neck` slide into one another. All these
parts use Meridian synthesis and require no recorded guitar samples.

### Auditioning a change

The game looks up package instruments first and falls back to the engine
library for `glass` and `pluck`. To reproduce that lookup with Meridian’s
`mc-music` command on your path, run from the game checkout.

```sh
mkdir -p target/audition/instruments
cp .meridian/data/music/instruments/{glass,pluck}.ron target/audition/instruments/
cp -R bundles/overdrive/music/. target/audition/
mc-music check target/audition/overdrive_*.ron
mc-music render target/audition/overdrive_boss.ron target/audition/boss.wav --rate 48000
```

Expect seven scores with no missing instruments and a boss peak at −2.5 dBFS
with zero clipped samples. A full offline render includes three seconds of
release. To audition the in-game transition, append the first section to the
end of the arrangement in the temporary copy and render again. In Black
Meridian, the break in `Reentry` lands on `Contact` at 93⅓ seconds.
