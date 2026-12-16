//! Area attacks expand in simulation space. The same radius drives the
//! rendered front, projectile clearing and one hit per target per wave.
use super::*;

const CASIMIR_OUT: i32 = 48;
const CASIMIR_BACK: i32 = CASIMIR_RETURN_TICKS as i32;

pub(crate) struct Pulse {
    target: Point,
    age: i32,
    radius: i32,
    reach: i32,
    speed: i32,
    power: u32,
    hits: u128,
    tint: u32,
}

impl Pulse {
    pub(crate) fn new(target: Point, power: u32, tint: u32) -> Self {
        let (reach, speed) = if tint == WAKE_COLOR {
            (1450, 18)
        } else {
            (540, 0)
        };
        Self {
            target,
            age: 0,
            radius: 0,
            reach,
            speed,
            power,
            hits: 0,
            tint,
        }
    }

    pub(crate) fn sprites(&self, out: &mut Vec<Sprite>) {
        let mut s = self
            .target
            .sprite(SURGE_FX, self.tint, self.radius as u16, Angle::ZERO);
        if self.tint == ANTIMATTER {
            s.shield = u8::from(self.age >= CASIMIR_OUT);
            s.strength = if self.age >= CASIMIR_OUT {
                (100 * (self.age - CASIMIR_OUT) / CASIMIR_BACK) as u8
            } else {
                (100 * self.age / CASIMIR_OUT) as u8
            };
        } else {
            s.strength = (100 - 100 * self.radius / self.reach) as u8;
        }
        out.push(s);
    }
}

impl Run {
    pub(crate) fn pulses(&mut self) {
        let radius = self.radius();
        let execute = self.gear.value(FinalWord);
        let locked = self.mission.target == TURRET;
        let bursts = &mut self.bursts;
        let mut sweep =
            |center: Point, (inner, reach): (i32, i32), hits: &mut u128, damage: u32, tint: u32| {
                let mut strike = |id: u8, pos: Point, size, hp: &mut u32, max, protected: bool| {
                    let bit = 1u128 << id;
                    if pos.1 < 0
                        || *hp == 0
                        || *hits & bit != 0
                        || !pos.near(center, reach + size)
                        || (inner > size && pos.near(center, inner - size))
                    {
                        return;
                    }
                    *hits |= bit;
                    if protected {
                        return;
                    }
                    let power = if tint == WAKE_COLOR && id != BOSS_ID {
                        180
                    } else {
                        damage
                    };
                    hit(
                        hp,
                        max,
                        power,
                        execute,
                        (pos, tint, BOLT),
                        &mut self.status.score,
                        bursts,
                    );
                };
                strike(BOSS_ID, self.core, radius, &mut self.hp, self.max_hp, false);
                for e in &mut self.enemies {
                    strike(
                        e.id,
                        e.pos,
                        e.radius,
                        &mut e.hp,
                        e.max_hp,
                        locked && e.kind == BASE,
                    );
                }
            };
        self.pulses.retain_mut(|wave| {
            wave.age += 1;
            if wave.tint == ANTIMATTER {
                // The front decelerates as it opens, then snaps shut. On
                // return only the band crossed this tick can strike a target.
                let previous = wave.radius;
                let back = wave.age - CASIMIR_OUT;
                let (band, power) = if back <= 0 {
                    wave.radius =
                        wave.reach * (CASIMIR_OUT.pow(2) - back.pow(2)) / CASIMIR_OUT.pow(2);
                    ((0, wave.radius), wave.power)
                } else {
                    if back == 1 {
                        wave.hits = 0;
                    }
                    wave.radius =
                        wave.reach * (CASIMIR_BACK.pow(2) - back.pow(2)) / CASIMIR_BACK.pow(2);
                    ((wave.radius, previous), wave.power / 3)
                };
                sweep(wave.target, band, &mut wave.hits, power, wave.tint);
                return back < CASIMIR_BACK;
            }
            wave.radius = (wave.radius + wave.speed).min(wave.reach);
            if wave.tint == WAKE_COLOR {
                self.hostile
                    .retain(|b| !b.pos.near(wave.target, wave.radius));
            }
            sweep(
                wave.target,
                (0, wave.radius),
                &mut wave.hits,
                wave.power,
                wave.tint,
            );
            wave.radius < wave.reach
        });
    }
}
