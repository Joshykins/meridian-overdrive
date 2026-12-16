//! Fixed-step interpreter for authored flight games. All clients execute the
//! same checked document, including button events and branch choices.
use super::*;
use mc_mode_sdk::mc_mode::design::*;

#[derive(Default)]
pub(super) struct Director {
    pub design: Option<Box<Design>>,
    pub wave: Option<Encounter>,
    pub chapter: usize,
    pub counter: u32,
    fired: u64,
    pub owned: u32,
    pub saved: u32,
    started: bool,
    pub budget: u8,
    pub sounds: u64,
}

impl Run {
    pub(super) fn start_design(&mut self) {
        if self.director.started || self.director.design.is_none() {
            return;
        }
        self.director.started = true;
        let d = self.director.design.as_ref().unwrap();
        let custom = !d.chapters.is_empty();
        let c = &d.controller;
        self.gear.hull = c.hull.saturating_add(self.log.ranks[0]);
        self.gear.dash = (u32::from(c.dash) * HZ)
            .saturating_sub(u32::from(self.log.ranks[1]) * 10)
            .max(1);
        for p in &mut self.pilots {
            p.hp = self.gear.for_pilot(p).capacity();
        }
        for i in 0..d.rewards.len() {
            let reward = &self.director.design.as_ref().unwrap().rewards[i];
            if reward.persistent && self.director.saved & (1 << (reward.slot - 1)) != 0 {
                self.grant(reward.clone(), true);
            }
        }
        if custom {
            self.chapter(0);
        }
        self.trigger(When::Start, None);
        self.trigger(When::Mission, None);
    }

    fn chapter(&mut self, index: usize) {
        let d = self.director.design.as_ref().unwrap();
        let c = &d.chapters[index];
        let wave = d
            .encounters
            .iter()
            .find(|w| w.name == c.encounter)
            .unwrap()
            .clone();
        self.director.chapter = index;
        self.status.wave = u32::from(c.district);
        self.status.total = d.chapters.len() as u32;
        self.status.phase = PLAY;
        self.status.remaining = 0;
        self.status.choices = [0; 3];
        self.mission = Mission::default();
        self.drops = Drops::default();
        self.warp = None;
        self.progress.midwave = 0;
        self.deck.stage = 0;
        self.deck.stages = 0;
        self.status.boss = 0;
        self.max_hp = 0;
        self.hp = 0;
        self.clear_field();
        self.traffic = wave.traffic.into();
        self.density = wave.density.into();
        self.speed = wave.speed.into();
        match wave.objective {
            Objective::Fighters => self.objective(PLANE, wave.goal),
            Objective::Convoys => self.objective(SHIP, wave.goal),
            Objective::Sensors => self.objective(STRUCTURE, wave.goal),
            Objective::Airfield => self.stronghold(),
            Objective::Guardian => {
                self.boss(wave.boss);
                self.deck.stages = wave.phases;
                self.max_hp = wave.health * self.pilots.len() as u32;
                self.hp = self.max_hp;
            }
        }
        self.director.wave = Some(wave);
    }

    pub(super) fn branch(&mut self, index: usize) {
        let Some(d) = self.director.design.as_deref() else {
            return;
        };
        let Some(name) = d.chapters[self.director.chapter].exits.get(index) else {
            return;
        };
        if let Some(i) = d.chapters.iter().position(|m| &m.name == name) {
            self.chapter(i);
            self.trigger(When::Mission, None);
        }
    }

    pub(super) fn resolve_chapter(&mut self) {
        let done = if self.status.boss != 0 {
            self.hp == 0
        } else {
            self.mission.done >= self.mission.goal
        };
        if !done || self.status.phase != PLAY {
            return;
        }
        if self.mission.target == TURRET {
            self.objective(BASE, self.status.wave as u8);
            return;
        }
        if self.status.boss != 0 {
            self.status.score = self.status.score.saturating_add(5000);
            self.progress.kills = self.progress.kills.saturating_add(1);
        }
        self.encounter_cleared();
        self.end_combat();
        let d = self.director.design.as_ref().unwrap();
        let c = &d.chapters[self.director.chapter];
        let reward = d.rewards.iter().find(|r| r.name == c.reward).cloned();
        let last = c.exits.iter().all(String::is_empty);
        if let Some(r) = reward {
            self.grant(r, false);
        }
        self.status.phase = if last { WON } else { CHOICE };
        self.progress.midwave = BRANCH;
        self.trigger(When::Clear, None);
    }

    fn grant(&mut self, r: Reward, restore: bool) {
        let bit = 1u32 << (r.slot - 1);
        let owns = |r: &Reward| self.director.owned & (1 << (r.slot - 1)) != 0;
        if owns(&r) {
            return;
        }
        if !restore {
            if self.progress.renown < r.unlock
                || !r.prerequisite.is_empty()
                    && !self
                        .director
                        .design
                        .as_ref()
                        .unwrap()
                        .rewards
                        .iter()
                        .any(|other| other.name == r.prerequisite && owns(other))
                || self.rng.below(100) >= u32::from(r.chance)
            {
                return;
            }
            if r.persistent {
                self.director.saved |= bit;
            }
        }
        self.director.owned |= bit;
        let n = u32::from(r.amount) * (1 + r.grade as u32);
        match r.effect {
            Bonus::Hull => {
                let add = (n.min(100) as u8).min(150u8.saturating_sub(self.gear.hull));
                self.gear.hull += add;
                self.repair(add);
            }
            Bonus::Power => self.gear.boost = (self.gear.boost + n).min(500),
            Bonus::Agility => self.gear.agility = (self.gear.agility + n).min(150),
            Bonus::TwinFire => self.gear.twin = true,
            Bonus::Shield => {
                for p in &mut self.pilots {
                    p.shield = p.shield.max(n * HZ);
                }
            }
            Bonus::Repair => {
                self.repair(n.min(255) as u8);
            }
            Bonus::Renown => {
                if !restore {
                    self.reward(n);
                }
            }
            Bonus::Boon => {
                let i = usize::from(r.amount);
                if i >= self.gear.levels.len() {
                    return;
                }
                self.gear.levels[i] = self.gear.levels[i].max(1);
                self.gear.rarities[i] = self.gear.rarities[i].max(r.grade as u8);
                self.log.rarities[i] = self.gear.rarities[i];
                self.mastery();
            }
        }
    }

    fn metric(&self, metric: Metric) -> u32 {
        match metric {
            Metric::Always => 1,
            Metric::Score => self.status.score,
            Metric::Kills => self.progress.kills,
            Metric::Hull => self.pilots[0].hp.into(),
            Metric::Seconds => self.log.ticks / HZ,
            Metric::NearMisses => self.status.grazes,
            Metric::Renown => self.progress.renown,
            Metric::Counter => self.director.counter,
            Metric::Mission => {
                if self.director.wave.is_some() {
                    self.director.chapter as u32 + 1
                } else {
                    self.status.wave
                }
            }
            Metric::BossHealth => self.hp,
        }
    }

    pub(super) fn trigger(&mut self, event: When, only: Option<usize>) {
        let Some(d) = self.director.design.as_ref() else {
            return;
        };
        for i in 0..d.rules.len() {
            if self.director.budget == 0 {
                return;
            }
            let r = &self.director.design.as_ref().unwrap().rules[i];
            if r.event != event
                || only.is_some_and(|j| j != i)
                || r.once && self.director.fired & (1 << i) != 0
            {
                continue;
            }
            if event == When::Every && !self.log.ticks.is_multiple_of(HZ * u32::from(r.period)) {
                continue;
            }
            let value = self.metric(r.condition);
            if r.condition != Metric::Always
                && !match r.compare {
                    Compare::AtLeast => value >= r.threshold,
                    Compare::Equals => value == r.threshold,
                    Compare::Below => value < r.threshold,
                }
            {
                continue;
            }
            let r = r.clone();
            self.director.fired |= 1 << i;
            for _ in 0..r.repeat {
                if self.director.budget == 0 {
                    return;
                }
                self.director.budget -= 1;
                match r.action {
                    Action::Score => self.status.score = self.status.score.saturating_add(r.value),
                    Action::Repair => {
                        self.repair(r.value.min(255) as u8);
                    }
                    Action::Renown => self.reward(r.value),
                    Action::Counter => {
                        self.director.counter = self.director.counter.saturating_add(r.value)
                    }
                    Action::Spawns => self.scripted_formation(r.value),
                    Action::Slow => self.speed = r.value.clamp(50, 175),
                    Action::Traffic => self.traffic = r.value.clamp(50, 150),
                    Action::Pattern => self.pattern = r.value.min(3),
                    Action::Reward => {
                        if let Some(reward) = self
                            .director
                            .design
                            .as_ref()
                            .unwrap()
                            .rewards
                            .iter()
                            .find(|o| o.name == r.argument)
                            .cloned()
                        {
                            self.grant(reward, false);
                        }
                    }
                    Action::Call => {
                        if let Some(j) = self
                            .director
                            .design
                            .as_ref()
                            .unwrap()
                            .rules
                            .iter()
                            .position(|f| f.name == r.argument)
                        {
                            self.trigger(When::Function, Some(j));
                        }
                    }
                    Action::Sound => self.director.sounds |= 1 << i,
                    Action::Victory => self.status.phase = WON,
                    Action::Defeat => self.status.phase = LOST,
                    Action::ClearShots => self.hostile.clear(),
                    Action::DashReady => {
                        for p in &mut self.pilots {
                            p.dash = 0;
                        }
                    }
                }
            }
        }
    }

    pub(super) fn design_step(&mut self) {
        let before = (
            self.progress.kills,
            self.status.grazes,
            self.deck.stage,
            self.status.wave,
        );
        let ticks = self.log.ticks;
        self.step();
        if self.director.design.is_none() {
            return;
        }
        for (event, fire) in [
            (
                When::Every,
                self.log.ticks != ticks && self.log.ticks.is_multiple_of(HZ),
            ),
            (When::Kill, self.progress.kills > before.0),
            (When::NearMiss, self.status.grazes > before.1),
            (When::BossPhase, self.deck.stage > before.2),
            (When::Mission, self.status.wave != before.3),
            (When::Dash, self.status.dashed != 0),
            (When::Hit, self.status.hit != 0),
        ] {
            if fire {
                self.trigger(event, None);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn game(d: Design, saved: u32) -> Run {
        d.check().unwrap();
        let mut run = Run::new(
            &ModeInput {
                players: 1,
                ..Default::default()
            },
            0,
            false,
            0,
        );
        run.director.design = Some(Box::new(d));
        run.director.budget = 64;
        run.director.saved = saved;
        run.fit();
        run.start_design();
        run
    }

    #[test]
    fn campaign_branches_and_preserves_earned_upgrades() {
        let mut d = Design::flight();
        d.controller.hull = 9;
        d.costs[2] = 17;
        d.encounters.push(Encounter::default());
        d.encounters.push(Encounter {
            name: "Final".into(),
            objective: Objective::Guardian,
            phases: 4,
            health: 777,
            ..Default::default()
        });
        d.rewards.push(Reward {
            persistent: true,
            amount: 2,
            ..Default::default()
        });
        d.chapters.push(Chapter {
            reward: "Upgrade".into(),
            exits: ["".into(), "End".into(), "".into()],
            ..Default::default()
        });
        d.chapters.push(Chapter {
            name: "End".into(),
            encounter: "Final".into(),
            ..Default::default()
        });
        let mut r = game(d.clone(), 0);
        assert_eq!(r.log.costs[2], 17);
        assert_eq!(r.gear.hull, 9);
        assert_eq!(r.mission.goal, 12);
        r.mission.done = 12;
        r.resolve_chapter();
        assert_eq!(r.status.phase, CHOICE);
        assert_eq!(r.gear.hull, 11);
        assert_eq!(r.director.saved, 1);
        r.branch(0);
        assert_eq!(r.status.phase, CHOICE);
        r.branch(1);
        assert_eq!(r.status.phase, PLAY);
        assert_eq!(r.deck.stages, 4);
        assert_eq!(r.hp, 777);
        r.hp = 0;
        r.resolve_chapter();
        assert_eq!(r.status.phase, WON);
        let restored = game(d, r.director.saved);
        assert_eq!(restored.gear.hull, 11);
    }

    #[test]
    fn conditions_functions_buttons_and_repeat_share_a_tick_budget() {
        let mut d = Design::flight();
        d.rules = vec![
            Rule {
                name: "increment".into(),
                event: When::Function,
                action: Action::Counter,
                repeat: 3,
                value: 1,
                ..Default::default()
            },
            Rule {
                name: "begin".into(),
                event: When::Start,
                action: Action::Call,
                repeat: 2,
                argument: "increment".into(),
                ..Default::default()
            },
            Rule {
                name: "collect".into(),
                event: When::Button,
                condition: Metric::Counter,
                threshold: 6,
                once: true,
                ..Default::default()
            },
            Rule {
                name: "many".into(),
                event: When::Hit,
                action: Action::Call,
                repeat: 16,
                argument: "increment".into(),
                ..Default::default()
            },
        ];
        let mut r = game(d, 0);
        assert_eq!(r.director.counter, 6);
        for _ in 0..2 {
            r.trigger(When::Button, Some(2));
        }
        assert_eq!(r.status.score, 100);
        r.trigger(When::Hit, None);
        assert_eq!(r.director.budget, 0);
        assert!(r.director.counter < 54);
    }
}
