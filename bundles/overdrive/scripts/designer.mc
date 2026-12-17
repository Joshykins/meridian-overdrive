// Fixed-step interpreter for authored flight games. All clients execute the
// same checked document, including button events and branch choices.
import parent::*;
import mode::design::*;

struct Director [default] {
    design: Option<Box<Design>>,
    wave: Option<Encounter>,
    chapter: usize,
    counter: u32,
    fired: u64,
    owned: u32,
    saved: u32,
    started: bool,
    budget: u8,
    sounds: u64,
}

extend Run {
    update start_design() {
        if self.director.started || self.director.design.is_none() {
            return;
        }
        self.director.started = true;
        let d = self.director.design.as_ref().unwrap();
        let custom = !d.chapters.is_empty();
        let c = @d.controller;
        self.gear.hull = c.hull.saturating_add(self.log.ranks[0]);
        self.gear.dash = (u32::from(c.dash) * HZ)
            .saturating_sub(u32::from(self.log.ranks[1]) * 10)
            .max(1);
        for p in ~self.pilots {
            p.hp = self.gear.for_pilot(p).capacity();
        }
        for i in 0..d.rewards.len() {
            let reward = @self.director.design.as_ref().unwrap().rewards[i];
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

    update chapter(index: usize) {
        let d = self.director.design.as_ref().unwrap();
        let c = @d.chapters[index];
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

    update branch(index: usize) {
        let Some(d) = self.director.design.as_deref() else {
            return;
        };
        let Some(name) = d.chapters[self.director.chapter].exits.get(index) else {
            return;
        };
        if let Some(i) = d.chapters.iter().position(|m| @m.name == name) {
            self.chapter(i);
            self.trigger(When::Mission, None);
        }
    }

    update resolve_chapter() {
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
        let c = @d.chapters[self.director.chapter];
        let reward = d.rewards.iter().find(|r| r.name == c.reward).cloned();
        let last = c.exits.iter().all(String::is_empty);
        if let Some(r) = reward {
            self.grant(r, false);
        }
        self.status.phase = if last { WON } else { CHOICE };
        self.progress.midwave = BRANCH;
        self.trigger(When::Clear, None);
    }

    update grant(r: Reward, restore: bool) {
        let bit = 1u32 << (r.slot - 1);
        let owns = |r: @Reward| self.director.owned & (1 << (r.slot - 1)) != 0;
        if owns(@r) {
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
                for p in ~self.pilots {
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

    query metric(metric: Metric) -> u32 {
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

    update trigger(event: When, only: Option<usize>) {
        let Some(d) = self.director.design.as_ref() else {
            return;
        };
        for i in 0..d.rules.len() {
            if self.director.budget == 0 {
                return;
            }
            let r = @self.director.design.as_ref().unwrap().rules[i];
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
                        for p in ~self.pilots {
                            p.dash = 0;
                        }
                    }
                }
            }
        }
    }

    update design_step() {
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
