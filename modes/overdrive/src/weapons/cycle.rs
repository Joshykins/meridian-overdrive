//! One action per pilot. Q can buffer during light recoil. Light presses
//! survive recoil and held fire. Pilum can cast any stored swarm.
use super::*;

#[derive(Default)]
pub(crate) struct Cycle {
    trigger: i64,
    queued: i64,
    windup: u8,
    recovery: u8,
    elapsed: u8,
    held: bool,
    pub combo: u8,
    combo_time: u8,
    pub spent: u8,
    pub reload: u32,
    rearm_total: u32,
    rearm_left: u32,
    pub finisher: bool,
}

impl Cycle {
    pub(crate) fn beam_tick(&self) -> Option<u8> {
        if self.trigger != SPECIAL {
            return None;
        }
        self.elapsed.checked_sub(self.windup)
    }

    pub(crate) fn rooted(&self, weapon: usize, input: i64) -> bool {
        if self.trigger == SPECIAL {
            return false;
        }
        weapon == 0 && input & PRIMARY != 0 && self.reload == 0
    }

    pub(crate) fn rearm_sprite(&self, p: &Pilot, seat: u8, weapon: usize) -> Option<Sprite> {
        if self.rearm_total == 0 {
            return None;
        }
        let mut s = p.pos.sprite(
            REARM_FX,
            WEAPON_TINT[weapon],
            self.rearm_left as u16,
            p.facing,
        );
        s.seat = seat;
        s.strength = (100 * (self.rearm_total - self.rearm_left) / self.rearm_total) as u8;
        Some(s)
    }

    pub(crate) fn sprite(&self, p: &Pilot, seat: u8, weapon: usize) -> Option<Sprite> {
        let (slot, tint) = match self.trigger {
            SPECIAL => (2, WEAPON_TINT[weapon]),
            PRIMARY => (0, WEAPON_TINT[weapon]),
            _ => return None,
        };
        let mut s = p.pos.sprite(ATTACK_FX, tint, slot, p.facing);
        s.seat = seat;
        let charging = self.elapsed < self.windup;
        let (elapsed, duration) = if charging {
            (self.elapsed, self.windup)
        } else {
            (self.elapsed - self.windup, self.recovery)
        };
        s.shield = u8::from(charging);
        s.strength = (u16::from(elapsed + 1) * 100 / u16::from(duration)) as u8;
        Some(s)
    }
}

impl Pilot {
    pub(crate) fn advance_attack(&mut self, gear: &Gear) -> i64 {
        let c = &mut self.cycle;
        let w = gear.weapon;
        let light = self.input.value & PRIMARY != 0;
        let tap = light && !c.held;
        c.held = light;
        c.finisher = false;
        c.combo_time = c.combo_time.saturating_sub(1);
        if c.combo_time == 0 {
            c.combo = 0;
        }
        c.reload = c.reload.saturating_sub(1);
        if c.reload == 0 && c.spent == MAGAZINE {
            c.spent = 0;
        }
        let rate = 100 + gear.value(Overrule);
        let remainder = rate.saturating_sub(self.primary);
        self.primary = self.primary.saturating_sub(rate);
        // Keep one ready edge through a buffered follow-up. Both reload and
        // recovery can be shortened.
        if c.rearm_left == 0 {
            c.rearm_total = 0;
        } else {
            c.rearm_left = c.rearm_left.saturating_sub(1);
        }
        if c.trigger != SPECIAL {
            let ready = if w == 2 {
                self.orbs > 0
            } else {
                self.special == 0
            };
            if self.input.value & SPECIAL != 0 && ready {
                c.queued = SPECIAL;
            } else if tap && c.queued == 0 {
                c.queued = PRIMARY;
            }
        }
        if c.trigger != 0 {
            c.elapsed += 1;
            if c.elapsed < c.windup + c.recovery {
                return if c.elapsed == c.windup { c.trigger } else { 0 };
            }
            c.trigger = 0;
        }
        if c.queued == SPECIAL {
            c.queued = 0;
            c.trigger = SPECIAL;
            c.elapsed = 0;
            c.windup = [AEB_CHARGE, 12, 6][w];
            c.recovery = [AEB_DURATION, 14, 9][w];
            return 0;
        }
        if c.reload > 0 || self.primary != 0 || (!light && c.queued == 0) {
            return 0;
        }
        c.queued = 0;
        c.trigger = PRIMARY;
        c.elapsed = 0;
        c.windup = 0;
        c.recovery = [3, 6, 5][w];
        let mut delay = [4, 13, 14][w];
        match w {
            0 => {
                c.spent += 1;
                c.finisher = c.spent == MAGAZINE;
                if c.finisher {
                    c.reload = gear.cycle_time(45);
                }
            }
            1 => {
                c.combo = c.combo % 3 + 1;
                c.combo_time = 42;
                c.finisher = c.combo == 3;
                if c.finisher {
                    delay = gear.cycle_time(25);
                }
            }
            _ => {
                c.finisher = self.volleys.wrapping_add(1).is_multiple_of(4);
                if c.finisher {
                    delay = gear.cycle_time(17);
                }
            }
        }
        self.primary = delay * 100 - remainder % rate;
        if c.finisher {
            c.rearm_total = self
                .primary
                .div_ceil(rate)
                .max(c.reload)
                .max(u32::from(c.recovery));
            c.rearm_left = c.rearm_total;
        }
        PRIMARY
    }
}
