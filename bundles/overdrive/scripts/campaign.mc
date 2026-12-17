// Three moving objectives, a fortified airfield and a guardian in each
// district. The last mission starts directly in the Caldera.
import parent::*;

const ROUTES: [[(u8, u8); 3]; 3] = [
    [(PLANE, 180), (SHIP, 36), (STRUCTURE, 26)],
    [(SHIP, 46), (PLANE, 200), (SHIP, 40)],
    [(STRUCTURE, 44), (SHIP, 65), (PLANE, 250)],
];
const INTERCEPTOR: u8 = 4;

extend Run {
    update approach() {
        self.clear_field();
        self.status.boss = 0;
        self.status.remaining = 0;
        self.deck.stage = 0;
        self.deck.stages = 0;
        self.max_hp = 0;
        let (kind, goal) = ROUTES[self.status.wave as usize - 1][self.deck.sector as usize];
        self.objective(kind, goal);
    }

    update resume_route() {
        if self.deck.intermission != 0 {
            self.status.wave += 1;
            self.begin();
        } else if self.status.boss == INTERCEPTOR {
            self.approach();
        } else {
            self.deck.sector += 1;
            if self.deck.sector == 3 {
                self.stronghold();
            } else if self.status.wave == 2 && self.deck.sector == 2 {
                self.boss(INTERCEPTOR);
            } else {
                self.approach();
            }
        }
    }

    update aftermath() {
        self.status.remaining -= 1;
        if self.status.remaining > 50 && self.status.remaining.is_multiple_of(14) {
            let angle = Angle(self.status.remaining.wrapping_mul(3911) as u16);
            let pos = self
                .core
                .offset(Point::vector(angle, self.radius() * UNIT * 2 / 3));
            self.bursts.push((pos, ANTIMATTER, 8, BOLT, 0));
        }
        if self.status.remaining != 0 {
            return;
        }
        if self.status.boss == OBLIVION {
            self.status.phase = WON;
            return;
        }
        if self.status.boss != INTERCEPTOR {
            self.deck.intermission = 1;
            // A checkpoint brings downed squadmates back at low hull.
            self.deck.repaired = 0;
            for p in ~self.pilots {
                let cap = self.gear.for_pilot(p).capacity();
                let before = p.hp;
                p.hp = p.hp.saturating_add(cap.div_ceil(4)).min(cap);
                self.deck.repaired += p.hp - before;
            }
        }
        self.cache(Next::Route);
    }

    update repair(amount: u8) -> u8 {
        var total = 0u8;
        for p in self.pilots.iter_mut().filter(|p| p.hp > 0) {
            let before = p.hp;
            p.hp =
                p.hp.saturating_add(amount)
                    .min(self.gear.for_pilot(p).capacity());
            total = total.saturating_add(p.hp.saturating_sub(before));
        }
        total
    }

    update engineer_repair(amount: u8) {
        for p in self.pilots.iter_mut().filter(|p| p.hp != 0) {
            let cap = self.gear.for_pilot(p).capacity();
            if p.hp < cap {
                p.hp = p.hp.saturating_add(amount).min(cap);
                self.bursts.push((p.pos, RepairPulse.tint(), 18, REPAIR, 0));
            }
        }
    }

    update complete_encounter() {
        if self.log.legends & legends::DOCK != 0 && self.mission.target == BASE {
            self.engineer_repair(1);
        }
        self.encounter_cleared();
    }

    update resolve() {
        if self.status.boss != 0 {
            if self.hp > 0 {
                return;
            }
            self.status.score = self.status.score.saturating_add(5000);
            self.bursts.push((self.core, GOLD, 30, 0, 0));
            self.progress.kills = self.progress.kills.saturating_add(1);
            self.complete_encounter();
            if !self.practice && self.pilots.len() == 1 {
                self.drops.spawn(RENOWN, self.core, 25);
            }
            if self.status.boss == OBLIVION {
                self.status.unlocked = 1;
                self.deck.cleared = 1;
            }
            self.status.remaining = CLEAR_TICKS;
            self.end_combat();
        } else {
            if matches(self.mission.target, PLANE | SHIP | STRUCTURE) {
                let thirds = u16::from(self.mission.done) * 3 / u16::from(self.mission.goal);
                while self.drops.milestones < thirds.min(2) as u8 {
                    self.drops.milestones += 1;
                    self.cache(Next::Fight);
                }
            }
            if self.mission.done != self.mission.goal {
                return;
            }
            if self.mission.target != TURRET {
                self.complete_encounter();
            }
            match self.mission.target {
                TURRET => self.objective(BASE, self.status.wave as u8),
                BASE => {
                    if !self.practice && self.pilots.len() == 1 {
                        self.drops.spawn(RENOWN, Point::at(600, 180), 10);
                    }
                    self.cache(Next::Guardian);
                }
                _ => self.cache(Next::Route),
            }
        }
    }
}
