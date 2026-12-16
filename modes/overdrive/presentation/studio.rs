use glam::Vec2;
use mc_view::ui::*;
const SKYLINE_AIRFIELDS: [[i32; 2]; 4] = [[800, 1200], [1600, 5296], [2400, 9392], [3200, 13488]];
use mc_mode::{OptionValues, Text};
use mc_script_abi::inbox;
use protocol::*;
use runtime::Runtime;
use std::sync::Arc;

const LANES: [&str; 4] = ["Reef", "Mesa", "Glacier", "Caldera"];
const ICE: u32 = 0x61ecff;
const GOLD: u32 = 0xffbf69;
const WHITE: u32 = 0xf0f7ff;
const DIM: u32 = 0x9caeca;
struct Studio {
    world: world::World,
    reload: bool,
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
    advance: usize,
    destination: bool,
    chart: Option<String>,
    briefing: usize,
    callsign: String,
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
    fn new(launch: mc_view::Launch) -> Result<Self, String> {
        let practice = launch.practice || launch.stage == "studio";
        let staged = matches!(launch.stage.as_str(), "assault" | "reef" | "mesa" | "refit");
        let callsign = launch.callsign;
        let chart = Some(String::new());
        let mut rt = Runtime::new(launch.def, launch.title, launch.preview, launch.seed);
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
        rt.restart(&values, 1, practice || staged && launch.stage != "refit")?;
        if staged && launch.stage != "refit" {
            rt.event(
                inbox::SIGNAL,
                "base",
                match launch.stage.as_str() {
                    "reef" => 1,
                    "mesa" => 2,
                    _ => 3,
                },
            );
        }
        Ok(Self {
            world: Default::default(),
            reload: false,
            rt,
            values,
            practice,
            paused: !practice && !staged,
            draft_time: 0.0,
            score: Score::default(),
            ready: [0.0; 4],
            friends: if launch.host {
                Some(friends::Room::new()?)
            } else {
                None
            },
            slow: false,
            pending: 0,
            elapsed: 0.0,
            notice,
            selection: None,
            staged_still: staged,
            advance: if staged && launch.stage != "refit" {
                248
            } else {
                0
            },
            destination: false,
            briefing: 0,
            callsign,
            chart,
        })
    }

    fn reset(&mut self) -> Result<(), String> {
        self.world = Default::default();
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
        // Spread screenshot preparation over bounded callbacks.
        let steps = self.advance.min(24);
        for _ in 0..steps {
            self.rt.step(&[AUTO | PRIMARY; 4], (600, 200))?;
        }
        self.advance -= steps;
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
            music(ui.audio, 0, false, true);
            let exit = self.hangar(ui, charts)?;
            self.widgets(ui, mc_mode::design::Page::Menu);
            return Ok(exit);
        }
        if self.status().phase == REFIT {
            music(ui.audio, 0, false, true);
            self.world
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
        music(
            ui.audio,
            self.status().wave.saturating_sub(1) as u8,
            self.status().boss != 0,
            self.paused || self.status().phase != PLAY,
        );
        let field = self.score.shake(field, self.rt.tick);
        self.world.queue(field, ui.s, &self.rt, airframes);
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
