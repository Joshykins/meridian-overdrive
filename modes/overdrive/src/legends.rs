//! Unit mastery is independent of rarity and of the six cross-unit pairings.
use super::*;
pub(super) const DOCK: u32 = 1 << 1;
pub(super) const SIGHT: u32 = 1 << 5;
pub(super) const WILDFIRE: u32 = 1 << 7;

impl Run {
    pub(super) fn mastery(&mut self) {
        for (i, cards) in self.gear.levels[1..].as_chunks::<4>().0.iter().enumerate() {
            if cards.iter().filter(|&&n| n > 0).count() >= 3 {
                self.log.legends |= 1 << i;
            }
        }
    }

    pub(super) fn legend_fire(&mut self) {
        let active = |unit: u32| self.log.legends & (1u32 << unit) != 0;
        if active(3) {
            if self.hp * 100 < self.max_hp * 8 && self.core.1 >= 0 {
                self.hp = 0;
            }
            for e in &mut self.enemies {
                if (0..HEIGHT * UNIT).contains(&e.pos.1)
                    && !(e.kind == BASE && self.mission.target == TURRET)
                    && e.hp * 100 < e.max_hp * 8
                {
                    e.hp = 0;
                }
            }
        }
        for seat in 0..self.pilots.len() {
            let p = &mut self.pilots[seat];
            if p.hp == 0 {
                continue;
            }
            let gear = self.gear.for_pilot(p);
            if active(2) && p.thrust > 0 {
                self.hostile.retain(|b| {
                    if !b.pos.near(p.pos, 48) {
                        return true;
                    }
                    if self.friendly.len() < MAX_FRIENDLY {
                        let mut bolt = Bolt::new(
                            &gear,
                            Shot::new(b.pos, b.angle + Angle(32768), 16 * UNIT, ShockFront.tint()),
                            true,
                        );
                        if self.mission.links & boons::LIVE_WIRE != 0 {
                            bolt.power *= 2;
                        }
                        self.friendly.push(bolt);
                    }
                    if self.bursts.len() < 32 {
                        self.bursts
                            .push((b.pos, ShockFront.tint(), 16, BLOCK_FX, 0));
                    }
                    false
                });
            }
            if active(4) && p.cycle.finisher {
                for j in -3..=3 {
                    if self.friendly.len() == MAX_FRIENDLY {
                        break;
                    }
                    self.friendly.push(Bolt::new(
                        &gear,
                        Shot::new(
                            p.pos,
                            p.facing + Angle((j * 1870) as u16),
                            19 * UNIT,
                            Starburst.tint(),
                        ),
                        true,
                    ));
                }
            }
            if p.released == SPECIAL {
                if active(6) {
                    p.dash = 0;
                    p.cycle.reload = 0;
                    p.primary = 0;
                }
                if active(8) {
                    self.stasis = HZ;
                }
            }
        }
        if active(0) && self.log.ticks.is_multiple_of(2 * HZ) {
            for i in 0..self.pilots.len() {
                if self.pilots[i].hp > 0 {
                    self.lightning(weapons::storm(self.pilots[i].pos, i as u8));
                }
            }
        }
    }
}
