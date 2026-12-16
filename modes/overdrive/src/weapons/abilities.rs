//! Collect instant attacks while moving the pilots. Resolve them only after
//! every pilot has acted, as with ordinary projectiles.
use super::*;

pub(crate) struct Volley<'a> {
    pub friendly: &'a mut Vec<Bolt>,
    pub hostile: &'a mut Vec<Shot>,
    pub bursts: &'a mut Vec<Burst>,
    pub links: u8,
    pub pulses: &'a mut Vec<Pulse>,
    pub beams: Vec<Bolt>,
    pub lightning: Vec<Lightning>,
}

impl Volley<'_> {
    // Reflect before erasing shots so that an upgraded shield never costs
    // you a reflection. Cap feedback separately from the collision checks.
    fn deflect(&mut self, p: &Pilot, gear: &Gear, reflect: i32, erase: i32) {
        if reflect == 0 && erase == 0 {
            return;
        }
        self.hostile.retain(|b| {
            let reflected = reflect > 0 && b.pos.near(p.pos, reflect);
            if reflected {
                if self.friendly.len() < MAX_FRIENDLY {
                    let mut bolt = Bolt::new(
                        gear,
                        Shot::new(b.pos, b.angle + Angle(32768), 16 * UNIT, ShockFront.tint()),
                        true,
                    );
                    if self.links & boons::LIVE_WIRE != 0 {
                        bolt.power *= 2;
                    }
                    self.friendly.push(bolt);
                }
            } else if erase == 0 || !b.pos.near(p.pos, erase) {
                return true;
            }
            if self.bursts.len() < 32 {
                let tint = if reflected {
                    ShockFront.tint()
                } else {
                    Breakwater.tint()
                };
                self.bursts.push((b.pos, tint, 16, BLOCK_FX, 0));
            }
            false
        });
    }

    pub(crate) fn dash(&mut self, p: &mut Pilot, gear: &Gear, seat: u8) {
        p.dash = gear.recharge();
        p.thrust = 9;
        p.shield = p
            .shield
            .max([18, 24, 18][gear.airframe] + gear.value(VaporTrail) + gear.shell * 2);
        self.bursts.push((
            p.pos,
            if gear.airframe == 2 { PILUM_RED } else { CYAN },
            16,
            0,
            seat,
        ));
        self.deflect(
            p,
            gear,
            (gear.value(ShockFront) as i32).max(if self.links & boons::LIVE_WIRE != 0 {
                110
            } else {
                0
            }),
            gear.value(Breakwater) as i32,
        );
        if self.links & STORM != 0 {
            nova(
                self.friendly,
                gear,
                p.pos,
                24 + gear.spread() * 2,
                ChainLightning.tint(),
            );
        }
        if self.links & boons::AFTERBURN != 0 {
            p.special = p.special.saturating_sub(3 * HZ / 2);
        }
        if gear.level(Flare) != 0 {
            nova(
                self.friendly,
                gear,
                p.pos,
                gear.value(Flare) as i32,
                Flare.tint(),
            );
        }
        self.discharge(p, seat, gear.value(ArcDischarge), 260, 45);
    }

    pub(crate) fn trail(&mut self, p: &Pilot, gear: &Gear) {
        if gear.level(VaporTrail) > 0 && p.thrust.is_multiple_of(3) {
            nova(
                self.friendly,
                gear,
                p.pos,
                4 + gear.level(VaporTrail) as i32 * 2,
                VaporTrail.tint(),
            );
        }
        self.deflect(p, gear, 42 * gear.level(ShockFront) as i32, 0);
    }

    fn discharge(&mut self, p: &Pilot, seat: u8, count: u32, range: i32, power: u32) {
        if count != 0 {
            self.lightning.push(Lightning {
                start: p.pos,
                source: Source::Pilot(seat),
                count,
                range,
                power,
            });
        }
    }

    fn launch(&mut self, gear: &Gear, seat: u8, mut b: Bolt) {
        b.seat = seat;
        if gear.weapon == 0 {
            self.beams.push(b);
        } else if self.friendly.len() < MAX_FRIENDLY {
            if gear.weapon == 2 {
                b.kind = DISC;
                b.bounces = if b.finisher { 5 } else { 3 };
            }
            self.friendly.push(b);
        }
    }

    fn primary(&mut self, p: &mut Pilot, gear: &Gear, seat: u8) {
        p.volleys = p.volleys.wrapping_add(1);
        let decree = gear.level(Mandate) > 0 && p.volleys.is_multiple_of(4);
        let w = gear.weapon;
        let finish = p.cycle.finisher;
        let bonus = if finish { gear.value(HeavyImpact) } else { 0 };
        let split = w == 1 && p.cycle.combo == 2;
        let mut count = gear.spread()
            + if decree {
                gear.value(Mandate) as i32
            } else {
                0
            };
        if split {
            count += 1;
        }
        if finish {
            count += gear.value(Barrage) as i32;
            p.dash = p.dash.saturating_sub(gear.value(Draft));
            p.shield = p.shield.max(gear.value(Stasis));
            self.discharge(p, seat, gear.value(ForkedLightning), 460, 35);
            self.deflect(p, gear, gear.value(Parry) as i32, 0);
            nova(
                self.friendly,
                gear,
                p.pos,
                gear.value(Flashpoint) as i32,
                Flashpoint.tint(),
            );
        }
        let scale = match (w, finish, split) {
            (0, true, _) => 300,
            (1, true, _) => 160,
            (1, _, true) => 55,
            (1, _, _) => 65,
            (2, true, _) => 175,
            _ => 100,
        };
        let budget = gear.hundredths() * scale / 100 + gear.power() * bonus + p.carry;
        p.carry = budget % 100;
        let aegis = p.shield > 0 && self.links & AEGIS != 0;
        let piercing = (finish && w != 2) || decree || aegis;
        let budget = if aegis { budget * 3 / 2 } else { budget };
        for i in 0..count {
            let offset = if split {
                2 * i - 1
            } else if i % 2 == 1 {
                i + 1
            } else {
                -i
            };
            let a = p.facing
                + Angle(
                    (offset
                        * if p.input.value & FOCUS != 0 {
                            110
                        } else if finish {
                            860
                        } else {
                            420
                        }) as u16,
                );
            let mut b = Bolt::new(gear, gear.round(p.pos, a), piercing);
            b.finisher = finish;
            b.power = if i == 0 || split && i == 1 {
                budget / 100
            } else {
                (budget * gear.value(Schism).max(if finish { 30 } else { 10 }) / 10000).max(1)
            };
            b.chain = i == 0 && gear.level(ChainLightning) > 0;
            self.launch(gear, seat, b);
        }
    }

    fn special(&mut self, p: &mut Pilot, gear: &Gear, seat: u8) {
        let damage = gear.special_damage();
        match gear.weapon {
            0 => {} // The steerable beam ticks throughout recovery.
            1 => {
                self.pulses.push(Pulse::new(p.pos, damage, ANTIMATTER));
                p.thrust = 0;
                p.recoil = 6;
                p.velocity = Point::vector(p.facing + Angle(32768), 16 * UNIT);
                p.shield = p.shield.max(8);
            }
            _ => {
                let count =
                    usize::from(p.orbs).min(MAX_FRIENDLY.saturating_sub(self.friendly.len())) as u8;
                for j in 0..count {
                    let (forward, side) = carillon_slot(j);
                    let mut start = p
                        .pos
                        .offset(Point::vector(p.facing, forward * UNIT))
                        .offset(Point::vector(p.facing + Angle(16384), side * UNIT));
                    start.0 = start.0.clamp(0, WIDTH * UNIT - 1);
                    start.1 = start.1.clamp(0, HEIGHT * UNIT - 1);
                    let angle = p.facing + Angle((side * 245) as u16);
                    let mut b =
                        Bolt::new(gear, Shot::new(start, angle, 9 * UNIT, PILUM_RED), false);
                    b.kind = SEEKER;
                    b.radius = 9;
                    b.power = damage;
                    b.seat = seat;
                    self.friendly.push(b);
                }
                p.orbs -= count;
            }
        }
    }

    pub(crate) fn fire(&mut self, p: &mut Pilot, gear: &Gear, seat: u8) {
        p.released = p.advance_attack(gear);
        if gear.weapon == 0 && p.cycle.beam_tick().is_some_and(|t| t.is_multiple_of(6)) {
            let mut beam = Bolt::new(gear, gear.round(p.pos, p.facing), true);
            beam.kind = AEB_FX;
            beam.seat = seat;
            beam.power = gear.special_damage();
            self.beams.push(beam);
        }
        if p.echo != 0 {
            p.echo -= 1;
            if p.echo == 0 {
                nova(
                    self.friendly,
                    gear,
                    p.pos,
                    gear.value(Echo) as i32,
                    Echo.tint(),
                );
            }
        }
        if p.released == PRIMARY {
            self.primary(p, gear, seat);
        } else if p.released == SPECIAL {
            if gear.weapon != 2 || p.orbs == CARILLON_CAP {
                p.special = gear.special_reload();
            }
            if gear.level(RepairPulse) > 0 && p.patch == 0 && p.hp < gear.capacity() {
                p.hp += 1;
                p.patch = gear.value(RepairPulse);
                self.bursts.push((p.pos, RepairPulse.tint(), 18, REPAIR, 0));
            }
            self.bursts
                .push((p.pos, WEAPON_TINT[gear.weapon], 24, CAST_FX, seat));
            self.special(p, gear, seat);
            self.discharge(p, seat, gear.value(StormStrikes), 900, 80);
            self.deflect(
                p,
                gear,
                gear.value(MirrorDome) as i32,
                gear.value(Stillwater) as i32,
            );
            nova(
                self.friendly,
                gear,
                p.pos,
                gear.value(Starburst) as i32,
                Starburst.tint(),
            );
            if gear.level(Echo) > 0 {
                p.echo = 15;
            }
        }
    }
}

impl Gear {
    fn special_damage(&self) -> u32 {
        let base = [120, 420, 132][self.weapon];
        self.scaled(base) + base * self.value(Amplifier) / 100
    }

    fn round(&self, pos: Point, angle: Angle) -> Shot {
        Shot::new(
            pos,
            angle,
            [0, 34, 17][self.weapon] * UNIT,
            WEAPON_TINT[self.weapon],
        )
    }
}
