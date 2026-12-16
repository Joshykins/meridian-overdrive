# Overdrive · Reprisal and Pilum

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
