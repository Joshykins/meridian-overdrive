use super::{arcade::previews, lineup, palette, pen};
use super::{id, mode_kit::options, rgb, type_scale, ButtonKind, Input, Key, Rect, Ui};
use crate::audio::Sfx;
use glam::Vec2;
use mc_map::{bake::SKYLINE_AIRFIELDS, MapFile};
use mc_mode::{OptionValues, Text};
use mc_script_abi::inbox;
use protocol::*;
use runtime::Runtime;
use std::sync::Arc;
use winit::keyboard::KeyCode;

const LANES: [&str; 4] = ["Reef", "Mesa", "Glacier", "Caldera"];
const ICE: u32 = 0x61ecff;
const GOLD: u32 = 0xffbf69;
const WHITE: u32 = 0xf0f7ff;
const DIM: u32 = 0x9caeca;
const FIELDS: &[&str] = &[
    "bank.self.career.1.best",
    "bank.self.career.1.twin",
    "bank.self.career.1.renown",
    "bank.self.career.1.spent",
    "bank.self.career.1.hull",
    "bank.self.career.1.drive",
    "bank.self.career.1.power",
    "bank.self.career.1.rescue",
    "bank.self.career.1.refit",
    "bank.self.career.1.spark",
    "bank.self.career.1.shell",
    "bank.self.career.1.artifact",
    "bank.self.career.1.clear",
    "bank.self.career.1.loader",
    "bank.self.career.1.reactor",
    "bank.self.career.1.tractor",
    "bank.self.career.1.patch",
    "bank.self.career.1.artifacts",
    "bank.self.career.1.vane",
    "bank.self.career.1.lens",
    "bank.self.career.1.aegis",
    "bank.self.career.1.ledger",
    "bank.self.career.1.coil",
    "bank.self.career.1.talon",
];
pub(crate) const MAP: &str = "skyline";

pub(crate) fn supported(mode: Option<&str>, map: &MapFile) -> bool {
    mode == Some("overdrive") && map.size_tiles() == (2, 8)
}

fn flight_map() -> Result<Arc<MapFile>, String> {
    let path = crate::setup::find_map(Some(MAP))?;
    let map = MapFile::open(&path).map_err(|e| e.to_string())?;
    if !supported(crate::setup::map_config(&map).mode.as_deref(), &map) {
        return Err("Skyline requires a 4 × 16 km Overdrive map.".into());
    }
    Ok(Arc::new(map))
}

pub(crate) struct Arena(Result<Box<Studio>, String>);
struct Studio {
    layer: Option<Box<super::game_player::Session>>,
    rt: Runtime,
    values: OptionValues,
    practice: bool,
    paused: bool,
    score: Score,
    draft_time: f32,
    ready: [f32; 4],
    friends: Option<friends::Room>,
    slow: bool,
    pending: i64,
    elapsed: f32,
    notice: String,
    selection: Option<(usize, f32)>,
    staged_still: bool,
    destination: Option<Arc<MapFile>>,
    chart: Option<String>,
    briefing: usize,
    callsign: String,
}

impl Arena {
    pub(crate) fn official(id: &str) -> Self {
        Self(
            Runtime::load(id, false, FIELDS)
                .and_then(|rt| Studio::with_runtime(rt, false))
                .map(Box::new),
        )
    }

    pub(crate) fn open(practice: bool) -> Self {
        Self(Studio::new(practice).map(Box::new))
    }

    /// Arcade screenshot fixtures use the real packed guest without a bank.
    pub(crate) fn staged(spec: &str) -> Result<Self, String> {
        let mut s = Studio::new(true)?;
        s.practice = spec == "studio";
        s.staged_still = matches!(spec, "boon-install" | "boon-spawn");
        s.paused = spec == "hangar";
        s.values = s.rt.def.options.defaults();
        s.notice.clear();
        let weapon_preview = match spec {
            "shrike" | "convergence" => Some(0),
            "reprisal" => Some(1),
            "pilum" => Some(2),
            _ => None,
        };
        if let Some(kit) = weapon_preview {
            s.staged_still = true;
            s.values.0.insert("weapon".into(), kit);
            s.values.0.insert("airframe".into(), kit);
        }
        if s.paused {
            s.chart = route_chart();
        }
        s.rt.restart_seeded(
            &s.values,
            1,
            !matches!(spec, "refit" | "hangar" | "routes" | "warp"),
            41,
        )?;
        if let Some(kit) = weapon_preview {
            s.rt.event(inbox::SIGNAL, "boss", 1);
            for tick in 0..160 {
                let key = match kit {
                    0 if spec == "convergence" && tick == 114 => SPECIAL,
                    2 if tick == 135 => SPECIAL,
                    2 if tick % 15 == 0 => PRIMARY,
                    2 => 0,
                    _ if tick >= 128 => PRIMARY,
                    _ => 0,
                };
                s.rt.step(&[AUTO | key; 4], (600, 200))?;
            }
            return Ok(Self(Ok(Box::new(s))));
        }
        if spec == "gates" {
            s.staged_still = true;
            let b = s.rt.guest.backend_mut();
            b.progress.midwave = EXITING;
            b.sprites.retain(|s| matches!(s.kind, PILOT | LOADOUT_FX));
            for p in &mut b.sprites {
                p.y = 265;
            }
            for (i, reward) in [1, 4, WAKE_DEPOT].into_iter().enumerate() {
                b.sprites.push(Sprite {
                    kind: GATE,
                    x: 220 + i as i16 * 380,
                    y: 265,
                    radius: GATE_RADIUS as u16,
                    shield: reward,
                    strength: [PLANE, STRUCTURE, SHIP][i],
                    angle: 1,
                    ..Default::default()
                });
            }
            return Ok(Self(Ok(Box::new(s))));
        }
        if matches!(spec, "routes" | "warp") {
            s.rt.event(inbox::CLICK, "", LAUNCH);
            s.rt.step(&[AUTO; 4], (600, 200))?;
            if spec == "warp" {
                s.staged_still = true;
                s.rt.event(inbox::CLICK, "", 1);
                for _ in 0..8 {
                    s.rt.step(&[AUTO; 4], (600, 200))?;
                }
            }
            return Ok(Self(Ok(Box::new(s))));
        }
        if spec == "refit" {
            return Ok(Self(Ok(Box::new(s))));
        }
        if let Some(boss) = spec.strip_prefix("guardian-") {
            let mut parts = boss.split('-');
            let id = parts.next().and_then(|v| v.parse().ok()).unwrap_or(5);
            let phase = parts.next().and_then(|v| v.parse().ok()).unwrap_or(2);
            s.rt.event(inbox::SIGNAL, "boss", id);
            s.rt.event(inbox::SIGNAL, "stage", phase);
            for _ in 0..311 {
                s.rt.step(&[AUTO | PRIMARY; 4], (600, 200))?;
            }
            return Ok(Self(Ok(Box::new(s))));
        }
        if matches!(spec, "boon" | "lost" | "won") || spec.starts_with("boon-") {
            for _ in 0..12000 {
                let mut buttons = AUTO | PRIMARY;
                if let Some(cache) =
                    s.rt.guest
                        .backend()
                        .sprites
                        .iter()
                        .find(|x| x.kind == CACHE)
                {
                    if let Some(p) =
                        s.rt.guest
                            .backend()
                            .sprites
                            .iter()
                            .find(|x| x.kind == PILOT)
                    {
                        if (cache.x - p.x).abs() > 8 {
                            buttons |= if cache.x < p.x { LEFT } else { RIGHT };
                        }
                    }
                }
                s.rt.step(&[buttons; 4], (600, 200))?;
                if spec == "boon-spawn"
                    && s.rt
                        .guest
                        .backend()
                        .sprites
                        .iter()
                        .any(|spr| spr.kind == CACHE && spr.strength == 14)
                {
                    return Ok(Self(Ok(Box::new(s))));
                }
                if s.status().phase == CHOICE {
                    break;
                }
            }
            s.draft_time = 1.0;
            if s.status().phase != CHOICE {
                return Err("No boon offered".into());
            }
            if spec == "boon-rank" {
                let b = s.rt.guest.backend_mut();
                b.status.choices = [7, 14, 29];
                b.log.offers = [2, 1, 1, 0];
                b.mission.offers = [2, 2, 1];
                b.log.levels[7] = 1;
                b.log.levels[14] = 1;
                b.log.picks = 2;
                b.progress.ranks = [1, 1, 0];
            } else if matches!(spec, "boon-duo" | "boon-install") {
                let b = s.rt.guest.backend_mut();
                b.status.choices = [12, FIRST_DUO + 3, 25];
                b.log.offers = [1, 0, 2, 0];
                b.mission.offers = [1; 3];
                b.log.levels[1] = 1;
                b.log.levels[9] = 1;
                b.log.picks = 2;
                b.progress.ranks = [2, 0, 0];
                if spec == "boon-install" {
                    s.selection = Some((1, 0.56));
                }
            } else if let Some(index) = spec.strip_prefix("boon-") {
                // Preview a triplet of cards with predictable rarities, without a career.
                let n = index
                    .parse::<u8>()
                    .ok()
                    .filter(|n| (1..=12).contains(n))
                    .ok_or("Use boon-1 through boon-12")?;
                let b = s.rt.guest.backend_mut();
                b.status.choices = [n, n + 12, n + 24];
                b.log.offers = [(n - 1) % 4, n % 4, (n + 1) % 4, 0];
                b.mission.offers = [1; 3];
            } else if spec != "boon" {
                let b = s.rt.guest.backend_mut();
                b.status.phase = if spec == "lost" { LOST } else { WON };
                b.status.hp[0] = if spec == "lost" { 0 } else { 4 };
                b.log.levels[1..=20].fill(1);
                b.log.picks = 22;
                b.progress.ranks = [12, 8, 0];
                for i in 1..=20 {
                    b.log.rarities[i] = (i % 4) as u8;
                }
                b.log.legends = 31;
                b.log.earned = 340;
                b.log.experience[0] = 9;
                b.deck.balance = 577;
                b.mission.links = 5;
            }
        } else if !s.paused {
            if matches!(spec, "assault" | "paused" | "mesa" | "reef") {
                s.rt.event(
                    inbox::SIGNAL,
                    "base",
                    match spec {
                        "reef" => 1,
                        "mesa" => 2,
                        _ => 3,
                    },
                );
            }
            for _ in 0..if matches!(spec, "assault" | "paused" | "mesa" | "reef") {
                248
            } else {
                130
            } {
                s.rt.step(&[AUTO | PRIMARY; 4], (600, 200))?;
            }
        }
        s.paused |= spec == "paused";
        Ok(Self(Ok(Box::new(s))))
    }

    #[cfg(test)]
    pub(crate) fn draw(&mut self, ui: &mut Ui) -> bool {
        self.draw_with_previews(ui, None)
    }

    pub(crate) fn chart_urls(&self) -> impl Iterator<Item = &str> {
        self.0.iter().flat_map(|s| s.chart.as_deref())
    }

    #[cfg(test)]
    pub(crate) fn selected_fighter(&self) -> u8 {
        self.0.as_ref().unwrap().option("airframe")
    }

    pub(crate) fn take_destination(&mut self) -> Option<Arc<MapFile>> {
        self.0.as_mut().ok()?.destination.take()
    }

    pub(crate) fn draw_with_previews(
        &mut self,
        ui: &mut Ui,
        charts: Option<&mut previews::Previews>,
    ) -> bool {
        // Replace the range's map annotations or the Arcade director's fade.
        ui.o.clear();
        match &mut self.0 {
            Ok(s) => match s.draw(ui, charts) {
                Ok(exit) => {
                    if !exit {
                        if let Some(layer) = s.layer.as_mut() {
                            let b = s.rt.guest.backend();
                            layer.draw_overlay(
                                ui,
                                &[
                                    ("tick", s.rt.tick),
                                    ("seconds", s.rt.tick / HZ),
                                    ("score", b.status.score),
                                    ("phase", b.status.phase.into()),
                                    ("wave", b.status.wave),
                                    ("kills", b.progress.kills),
                                    ("hull", b.status.hp[0].into()),
                                    ("renown", b.progress.renown),
                                ],
                            );
                        }
                    }
                    return exit;
                }
                Err(e) => self.0 = Err(e),
            },
            Err(message) => {
                ui.fill(
                    Rect::new(0.0, 0.0, ui.size.x, ui.size.y),
                    rgb(0x060b16, 0.97),
                );
                let c = ui.size * 0.5;
                ui.text_centred(
                    c.x,
                    c.y - 90.0,
                    type_scale::TITLE,
                    rgb(WHITE, 1.0),
                    "Game unavailable",
                );
                ui.text_fit(
                    c.x,
                    c.y - 35.0,
                    ui.size.x * 0.8,
                    type_scale::BODY,
                    rgb(GOLD, 1.0),
                    message,
                );
                if ui.button(
                    id("arena-back", 0),
                    Rect::new(c.x - 100.0, c.y, 200.0, 44.0),
                    "Back",
                    ButtonKind::Secondary,
                    true,
                ) || ui.input.key(Key::Escape)
                {
                    return true;
                }
            }
        }
        false
    }
}

pub(crate) fn staged_flight(spec: &str) -> bool {
    spec.starts_with("guardian-")
        || spec.starts_with("boon-")
        || matches!(
            spec,
            "shrike"
                | "convergence"
                | "reprisal"
                | "pilum"
                | "lost"
                | "won"
                | "flight-6"
                | "paused"
                | "boon"
                | "studio"
                | "assault"
                | "reef"
                | "mesa"
                | "refit"
                | "routes"
                | "gates"
                | "warp"
        )
}

fn route_chart() -> Option<String> {
    crate::setup::find_map(Some(MAP))
        .ok()
        .map(|p| format!("{}{}", previews::LOCAL, p.display()))
}

fn controls(input: &Input, auto: bool) -> i64 {
    use KeyCode::*;
    let mut bits = if auto { AUTO } else { 0 };
    for (key, bit) in [
        (KeyA, LEFT),
        (KeyD, RIGHT),
        (KeyW, UP),
        (KeyS, DOWN),
        (ShiftLeft, FOCUS),
    ] {
        if input.held.contains(&key) {
            bits |= bit;
        }
    }
    if input.tapped.contains(&Space) {
        bits |= DASH;
    }
    if input.down || input.pressed {
        bits |= PRIMARY;
    }
    if input.tapped.contains(&KeyQ) {
        bits |= SPECIAL;
    }
    if input.tapped.contains(&KeyF) {
        bits |= ENTER_GATE;
    }
    if input.tapped.contains(&KeyE) {
        bits |= WAKE;
    }
    bits
}

impl Studio {
    fn new(practice: bool) -> Result<Self, String> {
        Self::with_runtime(Runtime::load("overdrive", practice, FIELDS)?, practice)
    }

    fn with_runtime(mut rt: Runtime, practice: bool) -> Result<Self, String> {
        let chart = if practice || rt.preview {
            None
        } else if let Some(path) = &rt.terrain {
            Some(format!("{}{}", previews::LOCAL, path.display()))
        } else {
            route_chart()
        };
        let (values, notice) = if practice {
            match editor::load_preset(&rt) {
                Ok(Some(v)) => (v, String::new()),
                Ok(None) => (rt.def.options.defaults(), String::new()),
                Err(e) => (
                    rt.def.options.defaults(),
                    format!("Preset unavailable   /   {e}"),
                ),
            }
        } else {
            (rt.def.options.defaults(), String::new())
        };
        rt.restart(&values, 1, practice)?;
        Ok(Self {
            layer: super::game_player::Session::overlay(&rt.def),
            rt,
            values,
            practice,
            paused: !practice,
            draft_time: 0.0,
            score: Score::default(),
            ready: [0.0; 4],
            friends: None,
            slow: false,
            pending: 0,
            elapsed: 0.0,
            notice,
            selection: None,
            staged_still: false,
            destination: None,
            briefing: 0,
            callsign: crate::account::callsign()
                .map(str::to_owned)
                .unwrap_or_else(|| crate::settings::Settings::load().player_name),
            chart,
        })
    }

    fn reset(&mut self) -> Result<(), String> {
        self.layer = super::game_player::Session::overlay(&self.rt.def);
        self.selection = None;
        self.score = Score::default();
        self.ready = [0.0; 4];
        self.draft_time = 0.0;
        self.pending = 0;
        self.elapsed = 0.0;
        self.rt.restart(&self.values, 1, self.practice)
    }

    fn tune(&mut self, mut next: OptionValues) -> Result<(), String> {
        if self.practice {
            for (key, v) in &next.0 {
                if self.values.0.get(key) != Some(v) {
                    self.rt.event(inbox::SIGNAL, key, *v);
                }
            }
            self.notice = "Live changes   /   Not saved".into();
        }
        if !self.practice {
            next.0.insert(
                "weapon".into(),
                next.0.get("airframe").copied().unwrap_or_default(),
            );
        }
        self.values = next;
        if !self.practice {
            self.reset()?;
        }
        Ok(())
    }

    fn status(&self) -> Status {
        self.rt.guest.backend().status
    }

    fn advance(&mut self, ui: &Ui, field: Rect, once: bool) -> Result<(), String> {
        let mut bits = self.bindings(ui.input, !field.contains(ui.cursor));
        if self.practice && !field.contains(ui.cursor) {
            bits &= !PRIMARY;
        }
        self.pending |= bits & (PRIMARY | SPECIAL | ENTER_GATE | WAKE | DASH);
        let at = (ui.cursor - Vec2::new(field.x, field.y)) * WIDTH as f32 / field.w;
        let mut pointer = (
            at.x.clamp(0.0, WIDTH as f32) as i64,
            at.y.clamp(0.0, HEIGHT as f32) as i64,
        );
        if self
            .rt
            .def
            .design
            .as_ref()
            .is_some_and(|d| d.controller.aim == mc_mode::design::Aim::Forward)
        {
            let x = self
                .rt
                .guest
                .backend()
                .sprites
                .iter()
                .find(|s| s.kind == PILOT)
                .map_or(600, |s| s.x);
            pointer = (i64::from(x), 0);
        }
        self.elapsed += if once {
            1.0
        } else {
            ui.dt.clamp(0.0, 0.1) * HZ as f32 * if self.slow { 0.25 } else { 1.0 }
        };
        while self.elapsed >= 1.0 {
            self.elapsed -= 1.0;
            bits |= std::mem::take(&mut self.pending);
            let before = self.status();
            self.rt.step(&[bits, 0, 0, 0], pointer)?;
            self.after_step(ui, before);
            bits &= !(DASH | SPECIAL | ENTER_GATE | WAKE);
            let s = self.status();

            if s.phase != PLAY {
                self.elapsed = 0.0;
                break;
            }
        }
        Ok(())
    }

    fn after_step(&mut self, ui: &Ui, before: Status) {
        let s = self.status();
        let seat = self
            .friends
            .as_ref()
            .and_then(friends::Room::local_index)
            .unwrap_or(0);
        self.score.step(ui, &self.rt, before, seat);
        for i in 0..self.rt.players as usize {
            if s.recharge[i] == 100 && before.recharge[i] < 100 && s.hp[i] > 0 {
                self.ready[i] = 0.5;
            }
        }
        if s.phase == CHOICE {
            self.draft_time = 0.0;
        }
    }

    fn draw(
        &mut self,
        ui: &mut Ui,
        mut charts: Option<&mut previews::Previews>,
    ) -> Result<bool, String> {
        if self.rt.cues != 0 {
            let mask = std::mem::take(&mut self.rt.cues);
            if let Some(design) = &self.rt.def.design {
                for (_, rule) in design
                    .rules
                    .iter()
                    .enumerate()
                    .filter(|(i, _)| mask & (1 << i) != 0)
                    .take(8)
                {
                    effects::cue(ui.audio, &rule.argument, 1., 0., 1.);
                }
            }
        }
        let (w, h) = (ui.size.x, ui.size.y);
        let bar = if self.practice {
            (w * 0.30).clamp(300.0, 404.0)
        } else {
            0.0
        };
        let fw = (w - bar - 88.0).min((h - 190.0) * 1.5).max(120.0);
        let field = Rect::new(
            (w - bar - fw) * 0.5,
            (h - fw / 1.5) * 0.5 + 10.0,
            fw,
            fw / 1.5,
        );
        let esc = ui.interactive && ui.input.key(Key::Escape);
        if let Some(mut room) = self.friends.take() {
            let action = room.pump(self, ui).and_then(|()| {
                if room.active() {
                    if (esc || ui.input.focus_lost && !self.paused) && self.status().phase == PLAY {
                        room.pause(!self.paused);
                    }
                    Ok(false)
                } else {
                    room.draw(self, ui, charts.take())
                }
            });
            match action {
                Ok(false) => {
                    let lobby = !room.active();
                    self.friends = Some(room);
                    if lobby {
                        return Ok(false);
                    }
                }
                result => {
                    room.restore(self);
                    self.paused = true;
                    self.reset()?;
                    self.notice = result.err().unwrap_or_default();
                    return Ok(false);
                }
            }
        } else if ui.input.focus_lost && ui.interactive {
            // Mark Issue owns input and freezes local steps below. Do not
            // change the pilot's pause state or cover the captured frame.
            self.paused = true;
        }
        if !self.practice && self.paused && self.friends.is_none() && self.rt.tick <= 1 {
            ui.audio.overdrive_music(0, false, true);
            let exit = self.hangar(ui, charts)?;
            self.widgets(ui, mc_mode::design::Page::Menu);
            return Ok(exit);
        }
        if self.status().phase == REFIT {
            ui.audio.overdrive_music(0, false, true);
            ui.mem
                .game_world
                .template
                .queue(field, ui.s, &self.rt, [self.option("airframe"); 4]);
            return self.refit(ui, field);
        }
        let inspecting = ui.interactive
            && ui.input.held.contains(&KeyCode::Tab)
            && !self.practice
            && self.status().phase == PLAY
            && !self.paused;
        let mut once = false;
        if self.practice {
            if esc {
                return Ok(true);
            }
            let panel = Rect::new(w - bar, 0.0, bar, h);
            let (exit, step) = self.editor(ui, panel)?;
            if exit {
                return Ok(true);
            }
            once = step;
        } else if self.friends.is_none() && esc && self.status().phase == PLAY && self.rt.tick > 1 {
            self.paused = !self.paused;
        }
        if self.friends.is_none()
            && ui.interactive
            && !self.staged_still
            && !inspecting
            && (!self.paused || once)
            && self.status().phase == PLAY
        {
            self.advance(ui, field, once)?;
        }
        let airframes = self
            .rt
            .fighters
            .unwrap_or([self.option("airframe").min(2); 4]);
        ui.audio.overdrive_music(
            self.status().wave.saturating_sub(1) as u8,
            self.status().boss != 0,
            self.paused || self.status().phase != PLAY,
        );
        let field = self.score.shake(field, self.rt.tick);
        ui.mem
            .game_world
            .template
            .queue(field, ui.s, &self.rt, airframes);
        if ui.interactive || self.friends.is_some() {
            for t in &mut self.ready {
                *t = (*t - ui.dt).max(0.0);
            }
            self.score.update(ui, &self.rt);
        }
        let local_seat = self
            .friends
            .as_ref()
            .and_then(friends::Room::local_index)
            .unwrap_or(0);
        paint::field(ui, field, &self.rt, self.ready, &self.score, local_seat);
        self.gates(ui, field, local_seat);
        paint::warp(ui, field, &self.rt.guest.backend().sprites);
        if inspecting {
            self.flight_report(ui, field, true);
            return Ok(false);
        }
        if self.practice || (!self.paused && self.status().phase == PLAY) {
            if self.rt.def.design.as_ref().is_none_or(|d| d.stock_hud)
                && self.rt.def.game.as_ref().is_none_or(|g| g.stock_hud)
            {
                self.hud(ui, field);
            }
            self.widgets(ui, mc_mode::design::Page::Game);
        }
        if self.status().phase != PLAY || (self.paused && !self.practice) {
            let choosing = self.status().phase == CHOICE;
            let exit = if choosing && self.rt.guest.backend().progress.midwave == BRANCH {
                self.branch(ui, field)?
            } else {
                self.dialog(ui, field)?
            };
            self.widgets(
                ui,
                if choosing {
                    mc_mode::design::Page::Draft
                } else {
                    mc_mode::design::Page::Report
                },
            );
            return Ok(exit);
        }
        Ok(false)
    }
}

fn meter(ui: &mut Ui, r: Rect, tint: u32, pct: f32) {
    ui.fill(r, rgb(tint, 0.16));
    ui.fill(
        Rect::new(r.x, r.y, r.w * pct.clamp(0.0, 1.0), r.h),
        rgb(tint, 0.95),
    );
}
