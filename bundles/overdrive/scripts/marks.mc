// A sponsor's first card unlocks its signature. A hit from several pellets
// in one step counts once. Damage from a timer never refreshes another timer.
import parent::*;

struct Marks [default] {
    before: u32,
    sentence: u8,
    weak: u8,
    corrosion: u8,
    stacks: u8,
    corrosion_tick: u8,
}

extend Marks {
    query speed(speed: u32) -> u32 {
        if self.weak > 0 {
            (speed * 3 / 4).max(1)
        } else {
            speed
        }
    }

    query sprite(pos: Point, radius: i32) -> Option<Sprite> {
        if self.sentence == 0 && self.weak == 0 && self.stacks == 0 {
            return None;
        }
        var fx = pos.sprite(MARK_FX, GOLD, radius as u16, Angle(self.corrosion.into()));
        fx.strength = self.sentence;
        fx.shield = self.weak;
        fx.seat = self.stacks;
        Some(fx)
    }

    update advance(hit: bool, [verdict, witness, brazier]: [bool; 3]) -> (u32, u32) {
        self.weak = self.weak.saturating_sub(1);
        let detonate = self.sentence == 1;
        self.sentence = self.sentence.saturating_sub(1);
        self.corrosion = self.corrosion.saturating_sub(1);
        var damage = 0;
        var tint = CORROSION_COLOR;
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

extend Run {
    update resolve_marks() {
        let owned = |first| self.gear.levels[first..first + 4].iter().any(|@n| n != 0);
        let effects = [
            owned(FinalWord as usize),
            owned(Mandate as usize),
            owned(Sanctuary as usize),
        ];
        var apply = |m: ~Marks, hp: ~u32, pos: Point| {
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
        for e in ~self.enemies {
            apply(~e.marks, ~e.hp, e.pos);
        }
        apply(~self.core_marks, ~self.hp, self.core);
    }
}
