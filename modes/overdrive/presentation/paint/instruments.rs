//! The guest owns progression and the streak. The counters, short-lived
//! highlights and chord progression here can never feed back into gameplay.
use super::*;

const RED: u32 = 0xff526e;
const HEALTH: u32 = 0x71ffc1;

#[derive(Default)]
pub(in crate::ui::arena) struct Score {
    shown: u32,
    target: u32,
    gain: u32,
    flash: f32,
    last: Mission,
    stage: u8,
    streak: u32,
    earned: u32,
    wakes: [u8; 4],
    pub(super) near: [feedback::NearMiss; 4],
    voices: effects::Voices,
    pub(super) muzzle: [(u32, u8); 4],
    pulse: f32,
    cleared: f32,
    collected: f32,
    next_salvage: u32,
    pub(super) hurt: f32,
    heat: f32,
    shock: f32,
    recoil: Vec2,
    recoil_tick: u32,
    centre: Vec2,
}

impl Score {
    pub(in crate::ui::arena) fn step(
        &mut self,
        ui: &Ui,
        rt: &Runtime,
        before: Status,
        local_seat: usize,
    ) {
        let b = rt.guest.backend();
        let s = b.status;
        let m = b.mission;
        let play =
            |name: &'static str, gain, pan, pitch| effects::cue(ui.audio, name, gain, pan, pitch);
        effects::sound(&before, &s, &b.sprites, play);
        self.voices.step(&b.sprites, play);
        self.spawn_cues(ui, rt);
        for event in b
            .sprites
            .iter()
            .filter(|s| s.kind == NEAR_MISS_FX && s.seat < 4)
        {
            self.near[usize::from(event.seat)].add(rt.tick, event);
        }
        // Preserve the launch flash through a display frame containing
        // multiple simulation steps, including a brief button tap.
        for p in b
            .sprites
            .iter()
            .filter(|p| p.kind == PILOT && p.strength < 3 && p.seat < 4)
        {
            self.muzzle[usize::from(p.seat)] = (rt.tick.saturating_add(4), p.strength);
        }
        if let Some(s) = b.sprites.iter().find(|s| {
            s.kind == REARM_FX
                && s.tint != ANTIMATTER
                && s.strength == 0
                && usize::from(s.seat) == local_seat
        }) {
            self.recoil_tick = rt.tick;
            self.recoil = -Vec2::from_angle(f32::from(s.angle) * TAU / 65536.);
        }
        if before.phase == PLAY {
            match s.phase {
                LOST => effects::cue(ui.audio, "od_break", 0.88, 0., 0.62),
                WON => {
                    effects::cue(ui.audio, "od_cache", 0.78, 0., 0.75);
                    effects::cue(ui.audio, "od_ready", 0.88, 0., 1.5);
                }
                _ => {}
            }
        }
        if s.recharge
            .iter()
            .enumerate()
            .any(|(i, &n)| n == 100 && before.recharge[i] < 100 && s.hp[i] > 0 && before.hp[i] > 0)
        {
            let kit = b
                .sprites
                .iter()
                .find(|p| p.kind == LOADOUT_FX && usize::from(p.seat) == local_seat);
            let (cue, gain) = match kit.map(|p| p.tint) {
                Some(PILUM_RED) => ("od_return", 0.68),
                Some(ANTIMATTER) => ("od_settle", 0.78),
                _ => ("od_ready", 0.85),
            };
            effects::cue(ui.audio, cue, gain, 0.0, 1.0);
        }
        if s.hit != 0
            && (s.hp[local_seat] < before.hp[local_seat]
                || b.sprites.iter().any(|fx| {
                    fx.kind == BURST
                        && fx.shield == 0
                        && fx.tint == 0xff446b
                        && fx.radius == 16
                        && usize::from(fx.seat) == local_seat
                }))
        {
            self.hurt = 0.48;
        }
        if m.done > self.last.done || s.boss_hp < before.boss_hp {
            self.pulse = 0.26;
        }
        let new_target = m.target == BASE && self.last.target == TURRET;
        let complete = m.goal != 0 && m.done == m.goal && self.last.done != m.done;
        if s.boss == 0 && (new_target || complete) {
            self.cleared = 0.77;
            if new_target {
                effects::cue(ui.audio, "od_cache", 0.69, 0.0, 0.86);
            }
        }
        let broken =
            s.boss != 0 && before.boss == s.boss && self.stage > 0 && b.deck.stage > self.stage;
        if broken || (s.boss != 0 && before.boss_hp > 0 && s.boss_hp == 0) {
            self.shock = 0.74;
            self.centre = b
                .sprites
                .iter()
                .find(|e| {
                    e.kind == CORE || (e.kind == BURST && e.tint == 0xffb045 && e.shield == 0)
                })
                .map_or(Vec2::new(600., 220.), |e| Vec2::new(e.x as f32, e.y as f32));
            effects::cue(
                ui.audio,
                "od_break",
                0.92,
                0.0,
                if broken { 1.0 } else { 0.82 },
            );
        }
        let repair = s.hp.iter().zip(before.hp).any(|(&hp, prev)| hp > prev);
        let wake = b
            .log
            .wakes
            .iter()
            .zip(self.wakes)
            .any(|(&n, prev)| n > prev);
        if (repair || wake) && s.wave == before.wave && before.phase == PLAY {
            effects::cue(
                ui.audio,
                "od_cache",
                0.66,
                0.0,
                if wake { 0.78 } else { 1.24 },
            );
        }
        if b.log.earned > self.earned {
            self.collected = 0.5;
        }
        if kill_multiplier(b.log.streak) > kill_multiplier(self.streak) {
            self.heat = 0.8;
            effects::cue(ui.audio, "od_cache", 0.55, 0.0, 1.15);
        }
        self.last = m;
        self.stage = b.deck.stage;
        self.earned = b.log.earned;
        self.streak = b.log.streak;
        self.wakes = b.log.wakes;
    }

    pub(in crate::ui::arena) fn update(&mut self, ui: &Ui, rt: &Runtime) {
        let dt = ui.dt.clamp(0.0, 0.1);
        let target = rt.guest.backend().status.score;
        for timer in [
            &mut self.flash,
            &mut self.shock,
            &mut self.cleared,
            &mut self.collected,
            &mut self.hurt,
            &mut self.pulse,
            &mut self.heat,
        ] {
            *timer = (*timer - dt).max(0.0);
        }
        if target < self.target {
            *self = Self::default();
        }
        if target > self.target {
            if self.flash < 0.32 {
                self.gain = 0;
            }
            self.gain = self.gain.saturating_add(target - self.target);
            self.target = target;
            self.flash = 0.65;
        }
        if self.shown < target {
            let delta = target - self.shown;
            let rate = mc_render::tune!("overdrive.score_rate", 14.0).clamp(4.0, 35.0);
            self.shown +=
                ((delta as f32 * (1.0 - (-dt * rate).exp())).ceil() as u32).clamp(1, delta);
        }
    }

    pub(in crate::ui::arena) fn shake(&self, mut r: Rect, tick: u32) -> Rect {
        let age = tick.saturating_sub(self.recoil_tick);
        if age < 9 {
            let t = age as f32 / 9.;
            let amount = mc_render::tune!("overdrive.finisher_kick", 3.).clamp(0., 6.);
            let delta = self.recoil * (amount * (1. - t).powi(2) * (t * 5.).cos());
            r.x += delta.x;
            r.y += delta.y;
        }
        if self.hurt > 0. {
            let kick = (self.hurt / 0.48).powi(3)
                * mc_render::tune!("overdrive.hit_shake", 6.).clamp(0., 10.);
            r.x += (self.hurt * 99.).sin() * kick;
            r.y += (self.hurt * 79.).cos() * kick;
        }
        let kick = ((self.shock - 0.44) / 0.30).clamp(0., 1.);
        if kick > 0.0 {
            let amount = mc_render::tune!("overdrive.phase_shake", 4.0).clamp(0., 9.) * kick * kick;
            let t = (tick % 997) as f32;
            r.x += (t * 2.4).sin() * amount;
            r.y += (t * 1.8).cos() * amount;
        }
        r
    }

    pub(super) fn shockwave(&self, ui: &mut Ui, origin: Vec2, k: f32) {
        if self.shock <= 0.0 {
            return;
        }
        let a = self.shock / 0.74;
        let centre = origin + self.centre * k;
        let radius = (80.0 + 780.0 * (1.0 - a * a)) * k;
        ui.arc(centre, radius, 0.0, TAU, 25.0 * k * a, rgb(GOLD, a * 0.16));
        ui.arc(centre, radius, 0.0, TAU, 3.4 * k * a, rgb(WHITE, a * 0.91));
        for n in 0..9 {
            let t = n as f32 * TAU / 9. + 0.35 * a;
            ui.arc(centre, radius * 0.8, t, t + 0.49, 2.0, rgb(ICE, a * 0.6));
            let ember = centre + Vec2::from_angle(t) * (radius * 0.41);
            ui.dot(ember, 43.0 * k * a, rgb(0xff742c, a * 0.34));
            ui.dot(ember, 21.0 * k * a, rgb(GOLD, a * 0.57));
            ui.dot(ember, 10.0 * k * a, rgb(WHITE, a * 0.86));
        }
    }

    fn tally(&self, ui: &mut Ui, r: Rect, b: &runtime::Backend, time: f32) {
        let log = &b.log;
        let y = r.mid_y();
        let hot = log.streak >= 10;
        let accent = if hot { 0xff9148 } else { GOLD };
        if self.flash > 0.0 {
            let a = (self.flash * 4.0).min(1.0);
            ui.gradient_h(
                r,
                rgb(accent, 0.),
                rgb(accent, a * (0.12 + self.heat * 0.24)),
            );
            let w = r.w * 0.37;
            ui.text_fit(
                r.x + w * 0.5,
                y + 9.0 + self.flash * 9.0,
                w,
                type_scale::ITEM,
                rgb(accent, a),
                &format!("+{}", self.gain),
            );
            for i in 0..if hot { 18 } else { 6 } {
                let t = (time * 1.73 + i as f32 * 0.37).fract();
                let x = r.x + ((i * 29) % 31) as f32 * w / 31.;
                let p = Vec2::new(x, r.bottom() - 4. - t * 46.);
                ui.stroke(
                    p,
                    p + Vec2::new(2., -3. - self.heat * 10.),
                    1.6,
                    rgb(accent, 0.7 * a * (1. - t)),
                );
            }
        }
        let stats = format!(
            "{} KILLS   {} NEAR MISSES   {} STREAK   ×{}",
            b.progress.kills,
            b.status.grazes,
            log.streak,
            kill_multiplier(log.streak)
        );
        let (style, line) = ui.fitted(type_scale::CAPTION, &stats, r.w - 12.);
        ui.text_right(
            r.right() - 8.,
            y - 14.,
            style,
            rgb(if hot { accent } else { DIM }, 1.),
            &line,
        );
        let mut digits = type_scale::ITEM;
        digits.size = 25. + 4. * self.heat;
        let (style, text) = ui.fitted(digits, &format!("{:08}", self.shown), r.w * 0.61 - 8.);
        ui.text_right(r.right() - 8., y + 12., style, rgb(WHITE, 1.), &text);
    }
}

impl Studio {
    pub(in crate::ui::arena) fn hud(&self, ui: &mut Ui, field: Rect) {
        let b = self.rt.guest.backend();
        let s = b.status;
        let m = b.mission;
        let deck = b.deck;
        let log = &b.log;
        let time = self.rt.tick as f32 / HZ as f32;
        let mid = field.x + field.w * 0.5;
        let top = Rect::new(field.x, field.y - 84., field.w, 74.);
        let bottom = Rect::new(field.x, field.bottom() + 8., field.w, 64.);
        for rail in [top, bottom] {
            ui.fill_cut(rail, 8., crate::ui::ink(0.91));
            ui.bevel(rail, 8., 0.65);
        }

        let y = top.mid_y();
        let x = top.x + 16.;
        let w = top.w * 0.29 - 20.;
        ui.text_fit_left(
            x,
            y - 14.,
            w,
            type_scale::OVERLINE,
            rgb(ICE, 1.),
            &format!(
                "{}    /    MISSION {} OF {}",
                if self.chapter_name().is_some() {
                    self.rt.title.to_uppercase()
                } else {
                    LANES[s.wave.clamp(1, 4) as usize - 1].to_uppercase()
                },
                if self.chapter_name().is_some() {
                    self.rt.chapter() as u32 + 1
                } else {
                    s.wave
                },
                s.total
            ),
        );
        let name = if self.rt.players > 1 {
            (0..self.rt.players.min(4) as usize)
                .map(|i| format!("P{}  {}", i + 1, s.hp[i]))
                .collect::<Vec<_>>()
                .join("    ")
        } else {
            self.chapter_name()
                .map(str::to_owned)
                .unwrap_or_else(|| self.word("mission", s.wave as u8))
        };
        ui.text_fit_left(x, y + 11., w, type_scale::ITEM, rgb(WHITE, 1.), &name);
        let (title, pct) = if b.progress.midwave == EXITING {
            let wave = b
                .sprites
                .iter()
                .find(|fx| fx.kind == GATE)
                .map_or(s.wave as usize, |g| usize::from(g.angle))
                .clamp(1, 4);
            (
                format!(
                    "{}   /   FLY TO EXIT   ·   F TO ENTER",
                    LANES[wave - 1].to_uppercase()
                ),
                1.,
            )
        } else if s.boss > 0 {
            let boss = self.word("boss", s.boss).to_uppercase();
            let line = if s.boss_hp == 0 {
                format!("{boss} DOWN    +5,000")
            } else if s.remaining > 0 {
                "BARRAGE    /    FIND THE GAP".into()
            } else {
                format!("{boss}    /    PHASE {} OF {}", deck.stage, deck.stages)
            };
            (line, s.boss_hp as f32 / s.boss_max.max(1) as f32)
        } else {
            let name = self.word("target", m.target).to_uppercase();
            let label = if m.goal != 0 && m.done == m.goal {
                "SECTOR CLEAR    /    COLLECT CACHE".into()
            } else {
                format!("{name}    {}/{}", m.done, m.goal)
            };
            (label, f32::from(m.done) / f32::from(m.goal.max(1)))
        };
        let flare = self.score.shock.max(self.score.cleared);
        let bar = Rect::new(mid - top.w * 0.18, y + 12., top.w * 0.36, 6.);
        if flare > 0. {
            ui.gradient_v(
                Rect::new(bar.x, top.y + 1., bar.w, top.h - 2.),
                rgb(GOLD, 0.),
                rgb(GOLD, flare * 0.44),
            );
            let u = 1. - flare / 0.78;
            let p = Vec2::new(bar.x + bar.w * u, bar.bottom() + 8.);
            ui.stroke(p - Vec2::new(u * 50., 0.), p, 2.5, rgb(WHITE, flare));
        }
        ui.text_fit(
            mid,
            y - 9.,
            top.w * 0.39,
            type_scale::ITEM,
            rgb(if flare > 0. { WHITE } else { GOLD }, 1.),
            &title,
        );
        meter(ui, bar, GOLD, pct);
        if self.score.pulse > 0. {
            let p = Vec2::new(bar.x + bar.w * pct.clamp(0., 1.), bar.mid_y());
            ui.dot(p, self.score.pulse * 44., rgb(GOLD, self.score.pulse * 1.3));
            ui.dot(p, 4., rgb(WHITE, self.score.pulse * 3.5));
        }
        if s.boss_hp > 0 {
            for i in 1..deck.stages.min(4) {
                let at = bar.x + bar.w * f32::from(i) / f32::from(deck.stages);
                ui.vline(at, bar.y - 2., 10., rgb(0x0a1019, 1.0));
            }
        }
        self.score.tally(
            ui,
            Rect::new(top.right() - w - 8., top.y + 4., w, top.h - 8.),
            b,
            time,
        );
        let seat = self
            .friends
            .as_ref()
            .and_then(friends::Room::local_index)
            .unwrap_or(0)
            .min(3);
        let hp = s.hp[seat];
        let cap = log.capacity[seat].max(hp).max(1);
        let y = bottom.mid_y();
        let hull = Rect::new(x, y + 6., w, 12.);
        let danger = signals::critical(hp, cap);
        let accent = if danger {
            RED
        } else if u16::from(hp) * 2 <= u16::from(cap) {
            GOLD
        } else {
            HEALTH
        };
        let hurt = self.score.hurt.max(if danger {
            (time * 7.).sin() * 0.12 + 0.18
        } else {
            0.
        });
        ui.gradient_h(
            Rect::new(x - 12., bottom.y + 4., w + 12., bottom.h - 8.),
            rgb(RED, hurt),
            rgb(RED, 0.),
        );
        let state = if hp == 0 {
            "DOWN"
        } else if danger {
            "CRITICAL"
        } else {
            "HULL"
        };
        let label = format!("{state}   {hp} / {cap}");
        ui.text_fit_left(x, y - 11., w, type_scale::ITEM, rgb(accent, 1.), &label);
        if !danger
            && w > 245.
            && b.sprites
                .iter()
                .any(|p| p.kind == PILOT && usize::from(p.seat) == seat && p.shield > 0)
        {
            ui.text_right(
                hull.right(),
                y - 11.,
                type_scale::CAPTION,
                rgb(ICE, 1.),
                "INVULNERABLE",
            );
        }
        let step = hull.w / f32::from(cap);
        for i in 0..cap {
            let r = Rect::new(
                hull.x + f32::from(i) * step,
                hull.y,
                step - (step * 0.2).min(3.),
                hull.h,
            );
            if i < hp {
                ui.gradient_v(r, rgb(accent, 1.), rgb(accent, 0.66));
                ui.hline(r.x, r.y, r.w, rgb(WHITE, 0.46));
            } else {
                ui.fill(r, rgb(0x5c718a, 0.37));
            }
        }
        let weapon = self
            .rt
            .fighters
            .map_or_else(|| self.option("weapon"), |f| f[seat]);
        let cooldown = |ticks: u32, channel: &str| {
            if ticks == 0 {
                self.word(channel, weapon)
            } else {
                format!("{:.1}s", (ticks as f32 / 6.).ceil() / 10.)
            }
        };
        let action = b
            .sprites
            .iter()
            .find(|s| s.kind == ATTACK_FX && usize::from(s.seat) == seat);
        let dash = s.recharge[seat];
        let load = b
            .sprites
            .iter()
            .find(|s| s.kind == LOADOUT_FX && usize::from(s.seat) == seat);
        let recovery = b
            .sprites
            .iter()
            .find(|s| s.kind == REARM_FX && usize::from(s.seat) == seat && s.radius > 0);
        let light = if let Some(s) = recovery {
            let label = if weapon == 0 { "Reload" } else { "Recover" };
            format!("{label} {:.1}s", f32::from(s.radius.div_ceil(6)) / 10.)
        } else {
            match (weapon, load) {
                (0, Some(s)) => format!("Arc  {} / {MAGAZINE}", s.strength),
                (1, Some(s)) => format!("Antimatter  {} / 3", s.strength),
                _ => self.word("weapon", weapon),
            }
        };
        let swarm = load.filter(|s| s.tint == PILUM_RED);
        let ready = swarm.map_or(log.special[seat] == 0, |s| s.strength > 0);
        let special = if b
            .sprites
            .iter()
            .any(|s| s.kind == AEB_FX && usize::from(s.seat) == seat)
        {
            "Firing".into()
        } else if let Some(orbs) = swarm {
            format!("Orbs  {} / {CARILLON_CAP}", orbs.strength)
        } else {
            cooldown(log.special[seat], "special")
        };
        let wake_ready = log.wakes[seat] > 0 && log.wake_cooldown[seat] == 0;
        let cells = [
            ("LMB", light, WEAPON_TINT[usize::from(weapon.min(2))]),
            ("Q", special, WEAPON_TINT[usize::from(weapon.min(2))]),
            (
                "SPACE",
                if dash >= 100 {
                    "DASH".into()
                } else {
                    format!("{dash}%")
                },
                ICE,
            ),
            (
                "E",
                if log.wake_cooldown[seat] > 0 {
                    format!("Wake {:.1}s", log.wake_cooldown[seat] as f32 / 60.)
                } else {
                    format!("Wake  ×{}", log.wakes[seat])
                },
                if wake_ready { WAKE_COLOR } else { DIM },
            ),
        ];
        let right = bottom.right() - bottom.w * 0.19;
        let slot = (right - hull.right() - 10.) / 4.;
        for (n, (key, text, tint)) in cells.iter().enumerate() {
            let x = hull.right() + 10. + slot * n as f32;
            let mid = x + slot * 0.5;
            let active = action.filter(|s| (n == 0 && s.radius == 0) || (n == 1 && s.radius == 2));
            if n == 1 && ready || n == 3 && wake_ready {
                let band = Rect::new(x + 2., y - 24., slot - 4., 48.);
                let pulse = 0.17 + 0.05 * (time * 4.).sin();
                ui.gradient_v(band, rgb(*tint, 0.03), rgb(*tint, pulse));
                ui.hline(band.x, band.bottom(), band.w, rgb(*tint, 0.91));
                ui.dot(Vec2::new(mid - 17., y - 10.), 3., rgb(*tint, 1.));
            }
            if let Some(orbs) = swarm.filter(|s| n == 1 && s.strength < CARILLON_CAP) {
                meter(
                    ui,
                    Rect::new(x + 5., y + 23., slot - 10., 3.),
                    PILUM_RED,
                    f32::from(orbs.radius.min(100)) * 0.01,
                );
            }
            let blocked = n < 2 && active.is_none() && action.is_some();
            if let Some(s) = recovery.filter(|_| n == 0) {
                meter(
                    ui,
                    Rect::new(x + 5., y + 23., slot - 10., 3.),
                    s.tint,
                    f32::from(s.strength) / 100.,
                );
            } else if let Some(a) = active {
                let f = f32::from(a.strength.min(100)) / 100.;
                let power = if a.shield != 0 { f } else { 1. - f };
                let band = Rect::new(x + 2., y - 24., slot - 4., 48.);
                ui.gradient_v(band, rgb(a.tint, 0.03), rgb(a.tint, 0.06 + power * 0.25));
                meter(
                    ui,
                    Rect::new(x + 5., y + 23., slot - 10., 3.),
                    a.tint,
                    power,
                );
            }
            ui.vline(x, y - 19., 38., rgb(DIM, 0.22));
            ui.text_fit(
                mid,
                y - 10.,
                slot - 6.,
                type_scale::CAPTION,
                rgb(
                    active.map_or(*tint, |s| s.tint),
                    if blocked { 0.54 } else { 1. },
                ),
                key,
            );
            ui.text_fit(
                mid,
                y + 10.,
                slot - 6.,
                type_scale::VALUE,
                rgb(WHITE, if blocked { 0.55 } else { 1. }),
                if n == 1 && active.is_some_and(|a| a.shield != 0) {
                    "Charging"
                } else {
                    text
                },
            );
            if n == 2 {
                meter(
                    ui,
                    Rect::new(x + 5., y + 23., slot - 10., 2.),
                    ICE,
                    f32::from(dash) / 100.,
                );
            }
        }
        let cx = right + bottom.w * 0.095;
        ui.vline(right, y - 19., 38., rgb(DIM, 0.22));
        let status = if self.practice {
            "ESC  Exit".into()
        } else if self.rt.players > 1 {
            "ESC  Pause".into()
        } else {
            format!("+{}  Renown", log.earned)
        };
        ui.text_fit(
            cx,
            y - 10.,
            bottom.w * 0.17,
            type_scale::BUTTON,
            rgb(
                if self.score.collected > 0. {
                    WHITE
                } else {
                    ICE
                },
                1.,
            ),
            &status,
        );
        ui.text_fit(
            cx,
            y + 11.,
            bottom.w * 0.17,
            type_scale::VALUE,
            rgb(GOLD, 1.),
            &format!("TAB   {} boons", log.picks),
        );
    }
}

impl Score {
    pub(in crate::ui::arena) fn spawn_cues(&mut self, ui: &Ui, rt: &Runtime) {
        let sprites = &rt.guest.backend().sprites;
        if let Some((name, gain, x)) = spawn_cue(sprites, rt.tick, &mut self.next_salvage) {
            let pan = (f32::from(x) / 600. - 1.).clamp(-1., 1.) * 0.58;
            effects::cue(ui.audio, name, gain, pan, 1.);
        }
    }
}

// Sound the first full tick, once per step even when several steps share a
// display frame. A large drop takes precedence over its wreck's salvage.
fn spawn_cue(
    sprites: &[Sprite],
    tick: u32,
    next_salvage: &mut u32,
) -> Option<(&'static str, f32, i16)> {
    let s = sprites
        .iter()
        .filter(|s| s.strength == 1 && matches!(s.kind, CACHE | REPAIR | WAKE_DROP | RENOWN))
        .min_by_key(|s| s.kind)?;
    let (name, gain) = match (s.kind, s.shield) {
        (REPAIR, _) | (CACHE, REPAIR_BAY | HULL_YARD) => ("od_spawn_repair", 0.82),
        (WAKE_DROP, _) | (CACHE, WAKE_DEPOT) => ("od_spawn_wake", 0.86),
        (CACHE, _) => ("od_spawn_boon", 0.96),
        _ if tick >= *next_salvage => ("od_spawn_salvage", 0.32),
        _ => return None,
    };
    *next_salvage = tick.saturating_add(HZ / 2);
    Some((name, gain, s.x))
}

#[test]
fn pickup_spawn_audio_prioritizes_the_cache_and_throttles_salvage() {
    let pickup = |kind, shield| Sprite {
        kind,
        shield,
        strength: 1,
        x: 320,
        ..Default::default()
    };
    let mut next = 0;
    let mut cue = |list: &[Sprite], tick| spawn_cue(list, tick, &mut next).map(|c| c.0);
    let salvage = pickup(RENOWN, 0);
    let cache = pickup(CACHE, 2);
    assert_eq!(cue(&[salvage, cache], 12), Some("od_spawn_boon"));
    assert_eq!(
        cue(
            &[Sprite {
                strength: 2,
                ..cache
            }],
            13
        ),
        None
    );
    assert_eq!(cue(&[salvage], 14), None);
    assert_eq!(cue(&[salvage, salvage], 42), Some("od_spawn_salvage"));
    assert_eq!(cue(&[salvage], 43), None);
    assert_eq!(cue(&[pickup(REPAIR, 0)], 44), Some("od_spawn_repair"));
    assert_eq!(cue(&[pickup(CACHE, WAKE_DEPOT)], 45), Some("od_spawn_wake"));
}
