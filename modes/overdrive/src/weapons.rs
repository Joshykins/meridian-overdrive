use super::*;
mod abilities;
mod cycle;
mod specials;
pub(crate) use cycle::Cycle;
pub(crate) use specials::Pulse;
#[cfg(test)]
mod tests;
pub(super) use abilities::Volley;

const BOSS_ID: u8 = 64;

#[derive(Clone, Copy)]
enum Source {
    Pilot(u8),
    Chain(u8),
}

pub(super) struct Lightning {
    start: Point,
    source: Source,
    count: u32,
    range: i32,
    power: u32,
}

pub(super) fn storm(start: Point, seat: u8) -> Lightning {
    Lightning {
        start,
        source: Source::Pilot(seat),
        count: 3,
        range: 680,
        power: 60,
    }
}

impl Lightning {
    fn chain(gear: &Gear, start: Point, id: u8) -> Self {
        Self {
            source: Source::Chain(id),
            start,
            count: gear.value(ChainLightning),
            range: 260,
            power: 12,
        }
    }
}

impl Run {
    // Forks travel from the ship, chains jump between targets. An occupied
    // renderer slot is never struck twice in the same discharge.
    pub(super) fn lightning(&mut self, strike: Lightning) {
        let mut source = strike.start;
        let mut seen = match strike.source {
            Source::Chain(id) => 1u128 << id,
            Source::Pilot(_) => 0,
        };
        let power = self.gear.scaled(strike.power);
        let execute = self.gear.value(FinalWord);
        for _ in 0..strike.count {
            let enemy = self
                .enemies
                .iter()
                .enumerate()
                .filter(|(_, e)| e.hp > 0 && !(self.mission.target == TURRET && e.kind == BASE))
                .map(|(i, e)| (i, e.id, e.pos));
            let boss = (self.hp > 0).then_some((usize::MAX, BOSS_ID, self.core));
            let Some((index, id, target)) = enemy
                .chain(boss)
                .filter(|&(_, id, pos)| {
                    seen & (1u128 << id) == 0
                        && (0..HEIGHT * UNIT).contains(&pos.1)
                        && source.near(pos, strike.range)
                })
                .min_by_key(|(_, _, pos)| pos.distance2(source))
            else {
                break;
            };
            seen |= 1u128 << id;
            let (hp, max) = if id == BOSS_ID {
                (&mut self.hp, self.max_hp)
            } else {
                let e = &mut self.enemies[index];
                (&mut e.hp, e.max_hp)
            };
            hit(
                hp,
                max,
                power,
                execute,
                (target, CYAN, BOLT),
                &mut self.status.score,
                &mut self.bursts,
            );
            if self.arcs.len() < 48 {
                let length = (source.distance2(target).isqrt() / UNIT) as u16;
                let mut arc = source.sprite(ARC, CYAN, length, source.bearing(target));
                if let Source::Pilot(seat) = strike.source {
                    arc.seat = seat;
                    arc.shield = 1;
                }
                self.arcs.push((arc, 6));
            }
            if matches!(strike.source, Source::Chain(_)) {
                source = target;
            }
        }
    }
}

fn hit(
    hp: &mut u32,
    max: u32,
    power: u32,
    execute: u32,
    (pos, tint, effect): (Point, u32, u8),
    score: &mut u32,
    bursts: &mut Vec<Burst>,
) {
    let damage = if execute > 0 && *hp * 2 < max {
        power * (100 + execute) / 100
    } else {
        power
    };
    *hp = hp.saturating_sub(damage);
    *score = score.saturating_add(damage);
    // A blast and its splash victims share a single point this tick.
    // Stacking a native implosion for every victim washes out the dark core.
    let duplicate = tint == ANTIMATTER
        && bursts.last().is_some_and(|&(at, color, age, kind, _)| {
            color == tint && kind == effect && age == 8 && at.0 == pos.0 && at.1 == pos.1
        });
    if !duplicate && bursts.len() < 32 {
        bursts.push((pos, tint, 8, effect, 0));
    }
}

impl Run {
    // Resolve the lightning ray in this tick. Projection and perpendicular
    // distance use the same fixed point vector as the moving projectiles.
    pub(super) fn beam(&mut self, b: Bolt, radius: i32) {
        let start = b.shot.pos;
        let dir = Point::vector(b.shot.angle, 1024);
        let aeb = b.kind == AEB_FX;
        let distance = |p: Point, r: i32| {
            let r = r + if aeb { AEB_RADIUS } else { 0 };
            let (x, y) = (p.0 - start.0, p.1 - start.1);
            let dot = (x * dir.0 + y * dir.1) / 1024;
            let across = (x * dir.1 - y * dir.0) / 1024;
            (dot >= 0 && across.abs() <= r * UNIT).then_some(dot)
        };
        let locked = self.mission.target == TURRET;
        let mut end = 1500 * UNIT;
        let mut nearest = None;
        if self.hp > 0 && self.core.1 >= 0 {
            if let Some(d) = distance(self.core, radius) {
                end = d;
                nearest = Some(usize::MAX);
            }
        }
        for (i, e) in self.enemies.iter().enumerate() {
            if e.hp == 0 || e.pos.1 < 0 || (locked && e.kind == BASE) {
                continue;
            }
            if let Some(d) = distance(e.pos, e.radius) {
                if d < end {
                    end = d;
                    nearest = Some(i);
                }
            }
        }
        let execute = self.gear.value(FinalWord);
        let mut strike = |hp: &mut u32, max, pos| {
            hit(
                hp,
                max,
                b.power,
                execute,
                (
                    pos,
                    CYAN,
                    if b.finisher || aeb {
                        HEAVY_HIT_FX
                    } else {
                        BOLT
                    },
                ),
                &mut self.status.score,
                &mut self.bursts,
            )
        };
        if nearest == Some(usize::MAX)
            || b.pierce && self.hp > 0 && self.core.1 >= 0 && distance(self.core, radius).is_some()
        {
            strike(&mut self.hp, self.max_hp, self.core);
        }
        for (i, e) in self.enemies.iter_mut().enumerate() {
            if nearest == Some(i)
                || b.pierce
                    && e.hp > 0
                    && e.pos.1 >= 0
                    && !(locked && e.kind == BASE)
                    && distance(e.pos, e.radius).is_some()
            {
                strike(&mut e.hp, e.max_hp, e.pos);
            }
        }
        if !aeb && self.arcs.len() < 48 {
            let length = if b.pierce { 1500 } else { end / UNIT };
            let mut arc = start.sprite(ARC, CYAN, length as u16, b.shot.angle);
            arc.seat = b.seat;
            arc.shield = if b.finisher { 2 } else { 1 };
            self.arcs.push((arc, 6));
        }
        if b.chain {
            if let Some(i) = nearest {
                let (pos, id) = self
                    .enemies
                    .get(i)
                    .map_or((self.core, BOSS_ID), |e| (e.pos, e.id));
                self.lightning(Lightning::chain(&self.gear, pos, id));
            }
        }
    }

    pub(super) fn projectiles(&mut self) {
        let locked = self.mission.target == TURRET;
        let execute = self.gear.value(FinalWord);
        let radius = self.radius();
        let mut chains = Vec::new();
        self.friendly.retain_mut(|b| {
            if b.kind == SEEKER {
                b.age += 1;
                if b.age > 120 {
                    return false;
                }
                let start = b.shot.pos;
                // Open into two fans, then converge. Reacquire immediately
                // when another orb destroys the closest eligible target.
                if b.age > 4 {
                    let target = self
                        .enemies
                        .iter()
                        .filter(|e| e.hp > 0 && !(locked && e.kind == BASE))
                        .map(|e| e.pos)
                        .chain((self.hp > 0).then_some(self.core))
                        .filter(|p| (0..HEIGHT * UNIT).contains(&p.1))
                        .min_by_key(|p| start.distance2(*p));
                    if let Some(target) = target {
                        let aim = start.bearing(target);
                        let turn = aim.0.wrapping_sub(b.shot.angle.0) as i16;
                        b.shot.angle = if b.age >= 17 || start.near(target, 95) {
                            aim
                        } else {
                            b.shot.angle + Angle(turn.clamp(-2550, 2550) as u16)
                        };
                    }
                    b.shot.delta =
                        Point::vector(b.shot.angle, (9 + i32::from(b.age.min(14))) * UNIT);
                }
            }
            if !b.shot.advance() {
                if b.kind == SEEKER {
                    b.shot.pos.0 = b.shot.pos.0.clamp(0, WIDTH * UNIT - 1);
                    b.shot.pos.1 = b.shot.pos.1.clamp(0, HEIGHT * UNIT - 1);
                    return true;
                }
                if b.bounces == 0 {
                    return false;
                }
                b.bounces -= 1;
                let p = &mut b.shot.pos;
                if !(0..WIDTH * UNIT).contains(&p.0) {
                    b.shot.delta.0 *= -1;
                }
                if !(0..HEIGHT * UNIT).contains(&p.1) {
                    b.shot.delta.1 *= -1;
                }
                p.0 = p.0.clamp(0, WIDTH * UNIT - 1);
                p.1 = p.1.clamp(0, HEIGHT * UNIT - 1);
                b.shot.angle = Point::default().bearing(b.shot.delta);
                if self.bursts.len() < 48 {
                    self.bursts.push((*p, PILUM_RED, 12, BOUNCE_FX, 0));
                }
            }
            let pos = b.shot.pos;
            let mut strike = |hp: &mut u32, max, power| {
                hit(
                    hp,
                    max,
                    power,
                    execute,
                    (
                        pos,
                        b.shot.tint,
                        if b.kind == SEEKER {
                            SEEKER
                        } else if b.finisher {
                            HEAVY_HIT_FX
                        } else {
                            BOLT
                        },
                    ),
                    &mut self.status.score,
                    &mut self.bursts,
                );
            };
            let mut impact = false;
            if !b.core_hit && self.hp > 0 && self.core.1 >= 0 && pos.near(self.core, radius) {
                strike(&mut self.hp, self.max_hp, b.power);
                if b.chain {
                    chains.push(Lightning::chain(&self.gear, self.core, BOSS_ID));
                    b.chain = false;
                }
                b.core_hit = true;
                impact = true;
            }
            for e in &mut self.enemies {
                if impact && !b.pierce {
                    break;
                }
                let mask = 1_u64 << e.id;
                if (locked && e.kind == BASE)
                    || e.pos.1 < 0
                    || e.hp == 0
                    || b.struck & mask != 0
                    || !pos.near(
                        e.pos,
                        e.radius + if b.shot.tint == ANTIMATTER { 22 } else { 0 },
                    )
                {
                    continue;
                }
                strike(&mut e.hp, e.max_hp, b.power);
                if b.chain {
                    chains.push(Lightning::chain(&self.gear, e.pos, e.id));
                    b.chain = false;
                }
                b.struck |= mask;
                impact = true;
            }
            if !impact {
                return true;
            }
            if b.kind == DISC && !b.pierce && b.bounces > 0 {
                if self.bursts.len() < 48 {
                    self.bursts.push((pos, PILUM_RED, 12, BOUNCE_FX, 0));
                }
                // Snap to the closest unstruck target, then bank off walls.
                let next = self
                    .enemies
                    .iter()
                    .filter(|e| {
                        e.hp > 0
                            && e.pos.1 >= 0
                            && !(locked && e.kind == BASE)
                            && b.struck & (1_u64 << e.id) == 0
                    })
                    .map(|e| e.pos)
                    .chain((!b.core_hit && self.hp > 0 && self.core.1 >= 0).then_some(self.core))
                    .min_by_key(|p| p.distance2(pos));
                b.bounces -= 1;
                b.shot.angle = next.map_or(b.shot.angle + Angle(24576), |p| pos.bearing(p));
                b.shot.delta = Point::vector(b.shot.angle, 17 * UNIT);
                return true;
            }
            if b.shot.tint == ANTIMATTER {
                for e in &mut self.enemies {
                    if e.hp > 0
                        && e.pos.1 >= 0
                        && !(locked && e.kind == BASE)
                        && b.struck & (1_u64 << e.id) == 0
                        && pos.near(e.pos, 152)
                    {
                        strike(&mut e.hp, e.max_hp, b.power / 2);
                    }
                }
            }
            b.pierce
        });
        for chain in chains {
            self.lightning(chain);
        }
    }
}
