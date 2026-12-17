// Gather simultaneous pilots before choosing voices. Two pilots firing
// different kits should both be audible. Identical volleys share one voice.
import root::protocol::*;

struct Voices [default] {
    charge: [u8; 4],
    casting: [bool; 4],
}

extend Voices {
    update step(
        sprites: @[Sprite],
        mut play: callback FnMut(literal, f32, f32, f32),
    ) {
        var load = [0; 4];
        var firing = [false; 4];
        var finishing = [false; 4];
        var next = Self::default();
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

        var heard = [false; 19];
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
            if !replace(~heard[voice], true) {
                play(name, gain, pan, pitch);
            }
        }
        *self = next;
    }
}
