//! A sponsor's first card unlocks its signature. A hit from several pellets
//! in one step counts once. Damage from a timer never refreshes another timer.
use super::*;

#[derive(Default)]
pub(super) struct Marks {
    pub before: u32,
    sentence: u8,
    weak: u8,
    corrosion: u8,
    stacks: u8,
    corrosion_tick: u8,
}

impl Marks {
    pub fn speed(&self, speed: u32) -> u32 {
        if self.weak > 0 {
            (speed * 3 / 4).max(1)
        } else {
            speed
        }
    }

    pub fn sprite(&self, pos: Point, radius: i32) -> Option<Sprite> {
        if self.sentence == 0 && self.weak == 0 && self.stacks == 0 {
            return None;
        }
        let mut fx = pos.sprite(MARK_FX, GOLD, radius as u16, Angle(self.corrosion.into()));
        fx.strength = self.sentence;
        fx.shield = self.weak;
        fx.seat = self.stacks;
        Some(fx)
    }

    fn advance(&mut self, hit: bool, [verdict, witness, brazier]: [bool; 3]) -> (u32, u32) {
        self.weak = self.weak.saturating_sub(1);
        let detonate = self.sentence == 1;
        self.sentence = self.sentence.saturating_sub(1);
        self.corrosion = self.corrosion.saturating_sub(1);
        let mut damage = 0;
        let mut tint = CORROSION_COLOR;
        if detonate {
            damage += 60;
            tint = FinalWord.tint();
        }
        if self.stacks > 0 {
            self.corrosion_tick += 1;
            if self.corrosion_tick == 30 {
                damage += u32::from(self.stacks) * 6;
                self.corrosion_tick = 0;
            }
            if self.corrosion == 0 {
                self.stacks = 0;
                self.corrosion_tick = 0;
            }
        }
        if hit {
            if verdict && self.sentence == 0 {
                self.sentence = SENTENCE_TICKS;
            }
            if witness {
                self.weak = WEAK_TICKS;
            }
            if brazier {
                // Preserve the next tick even under sustained fire.
                self.corrosion = CORROSION_TICKS;
                self.stacks = (self.stacks + 1).min(5);
            }
        }
        (damage, tint)
    }
}

impl Run {
    pub(super) fn resolve_marks(&mut self) {
        let owned = |first| self.gear.levels[first..first + 4].iter().any(|&n| n != 0);
        let effects = [
            owned(FinalWord as usize),
            owned(Mandate as usize),
            owned(Sanctuary as usize),
        ];
        let mut apply = |m: &mut Marks, hp: &mut u32, pos: Point| {
            if *hp == 0 {
                return;
            }
            let (damage, tint) = m.advance(*hp < m.before, effects);
            if damage > 0 {
                let amount = damage.min(*hp);
                *hp -= amount;
                self.status.score = self.status.score.saturating_add(amount);
                if self.bursts.len() < 48 {
                    self.bursts.push((pos, tint, 24, MARK_FX, amount as u8));
                }
            }
        };
        for e in &mut self.enemies {
            apply(&mut e.marks, &mut e.hp, e.pos);
        }
        apply(&mut self.core_marks, &mut self.hp, self.core);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn repeated_hits_preserve_both_timers_and_cap_corrosion() {
        let mut m = Marks::default();
        let mut ticks = Vec::new();
        for t in 0..=180 {
            let (amount, _) = m.advance(t < 60, [true; 3]);
            if amount != 0 {
                ticks.push((t, amount));
            }
            if t == 59 {
                assert_eq!(m.speed(80), 60);
                assert_eq!(m.stacks, 5);
            }
        }
        assert_eq!(
            ticks,
            [(30, 30), (45, 60), (60, 30), (90, 90), (120, 30), (150, 30)]
        );
        assert_eq!(m.speed(80), 80);
        assert!(m.sprite(Point::default(), 20).is_none());
    }

    #[test]
    fn verdict_can_finish_a_guardian_without_rearming_itself() {
        let mut r = Run::new(&ModeInput::default(), 0, false, 0);
        r.boss(1);
        r.gear.levels[Force as usize] = 1;
        r.core_marks.before = 61;
        r.hp = 60;
        r.resolve_marks();
        r.core_marks.before = r.hp;
        for _ in 0..SENTENCE_TICKS {
            r.resolve_marks();
        }
        assert_eq!(r.hp, 0);
        assert_eq!(r.status.score, 60);
        assert_eq!(r.core_marks.sentence, 0);
    }
}
