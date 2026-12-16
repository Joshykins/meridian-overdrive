//! Gather simultaneous pilots before choosing voices. Two pilots firing
//! different kits should both be audible. Identical volleys share one voice.
use crate::ui::arena::protocol::*;

#[derive(Default)]
pub(in crate::ui::arena) struct Voices {
    charge: [u8; 4],
    casting: [bool; 4],
}

impl Voices {
    pub(in crate::ui::arena) fn step(
        &mut self,
        sprites: &[Sprite],
        mut play: impl FnMut(&'static str, f32, f32, f32),
    ) {
        let mut load = [0; 4];
        let mut firing = [false; 4];
        let mut finishing = [false; 4];
        let mut next = Self::default();
        for s in sprites.iter().filter(|s| s.seat < 4) {
            let i = usize::from(s.seat);
            match s.kind {
                LOADOUT_FX => {
                    load[i] = s.strength;
                    if s.tint == PILUM_RED {
                        next.charge[i] = s.strength;
                    }
                }
                PILOT => firing[i] = s.strength < 3,
                REARM_FX => finishing[i] = s.strength == 0,
                ATTACK_FX if s.radius == 2 && s.shield != 0 => next.casting[i] = true,
                _ => {}
            }
        }

        let mut heard = [false; 19];
        for s in sprites.iter().filter(|s| s.seat < 4) {
            let i = usize::from(s.seat);
            let pan = (f32::from(s.x) / 600. - 1.).clamp(-1., 1.) * 0.55;
            let (voice, name, gain, pitch) = match s.kind {
                PILOT => match s.strength {
                    0 if finishing[i] => (0, "od_cannon", 0.84, 1.12),
                    0 => (1, "od_arc", 0.49, 1.08 - f32::from(load[i]) * 0.009),
                    1 if finishing[i] => (2, "od_finisher", 1., 1.),
                    1 if load[i] == 2 => (3, "od_split", 0.94, 1.),
                    1 => (4, "od_lance", 0.94, 1.),
                    2 if finishing[i] => (5, "od_disc", 1., 0.78),
                    2 => (6, "od_disc", 0.92, 1.),
                    _ => continue,
                },
                REARM_FX if s.radius == 0 => match s.tint {
                    ARC_BLUE => (7, "od_seat", 0.82, 1.),
                    // The next launch is already an audible ready signal.
                    _ if firing[i] => continue,
                    ANTIMATTER => (8, "od_settle", 0.66, 1.),
                    _ => (9, "od_return", 0.58, 1.),
                },
                REARM_FX if s.strength == 0 && s.tint == ARC_BLUE => (10, "od_vent", 0.72, 1.),
                REARM_FX if s.strength == 0 && s.tint == ANTIMATTER => {
                    (11, "od_recover", 0.94, (30. / f32::from(s.radius)).min(2.))
                }
                LOADOUT_FX if next.charge[i] > self.charge[i] => {
                    (12, "regency_carillon_make", 0.50, 1.)
                }
                ATTACK_FX if next.casting[i] && !self.casting[i] => match s.tint {
                    ANTIMATTER => (14, "od_focus", 0.88, 1.),
                    ARC_BLUE => (15, "od_spin", 0.84, 1.28),
                    _ => continue,
                },
                SURGE_FX if s.tint == ANTIMATTER && s.shield == 1 && s.strength == 0 => {
                    (18, "od_collapse", 0.95, 1.)
                }
                SURGE_FX if s.tint == ARC_BLUE && s.radius == 24 => {
                    (17, "aster_bore_strike", 0.72, 1.14)
                }
                _ => continue,
            };
            if !std::mem::replace(&mut heard[voice], true) {
                play(name, gain, pan, pitch);
            }
        }
        *self = next;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pilum_rings_once_per_new_orb_and_stays_quiet_on_release() {
        let mut voices = Voices::default();
        let mut cues = vec![];
        for strength in [1, 1, 2, 2, 0, 0, 1] {
            let s = Sprite {
                kind: LOADOUT_FX,
                tint: PILUM_RED,
                strength,
                ..Sprite::default()
            };
            voices.step(&[s], |cue, _, _, _| cues.push(cue));
        }
        assert_eq!(cues, ["regency_carillon_make"; 3]);
    }

    #[test]
    fn ready_does_not_double_a_fresh_shot() {
        for (strength, tint, name) in [(1, ANTIMATTER, "od_lance"), (2, PILUM_RED, "od_disc")] {
            let ready = Sprite {
                kind: REARM_FX,
                strength: 100,
                tint,
                ..Sprite::default()
            };
            let fire = Sprite {
                kind: PILOT,
                strength,
                ..Sprite::default()
            };
            let mut cues = vec![];
            Voices::default().step(&[ready, fire], |cue, _, _, _| cues.push(cue));
            assert_eq!(cues, [name]);
        }
    }

    #[test]
    fn mixed_crew_hears_both_finishers_and_one_full_charge() {
        let mut state = Voices::default();
        let pilot = Sprite {
            kind: PILOT,
            ..Sprite::default()
        };
        let rearm = Sprite {
            kind: REARM_FX,
            radius: 22,
            ..pilot
        };
        let charge = Sprite {
            kind: LOADOUT_FX,
            tint: PILUM_RED,
            seat: 2,
            strength: CARILLON_CAP,
            ..pilot
        };
        let mut names = vec![];
        state.step(
            &[
                pilot,
                Sprite {
                    seat: 1,
                    strength: 1,
                    ..pilot
                },
                Sprite { seat: 3, ..pilot },
                Sprite {
                    tint: ARC_BLUE,
                    ..rearm
                },
                Sprite {
                    seat: 1,
                    tint: ANTIMATTER,
                    ..rearm
                },
                Sprite {
                    seat: 3,
                    tint: ARC_BLUE,
                    ..rearm
                },
                charge,
            ],
            |name, _, _, _| names.push(name),
        );
        assert_eq!(
            names,
            [
                "od_cannon",
                "od_finisher",
                "od_vent",
                "od_recover",
                "regency_carillon_make"
            ]
        );
        state.step(&[charge], |_, _, _, _| panic!("held charge repeated"));
        state.step(
            &[
                Sprite {
                    tint: ARC_BLUE,
                    strength: 100,
                    radius: 0,
                    ..rearm
                },
                pilot,
            ],
            |name, _, _, _| names.push(name),
        );
        assert_eq!(&names[5..], ["od_seat", "od_arc"]);
    }
}
