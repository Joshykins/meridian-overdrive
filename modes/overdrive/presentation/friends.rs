use super::*;
use mc_core::PlayerId;
use mc_view::{room, RoomAction::*, RoomEvent};
pub(super) struct Room {
    lobby: mc_view::Room,
    code_input: String,
    message: String,
    busy: bool,
    local: Option<PlayerId>,
    slots: Vec<PlayerId>,
    saved: Option<OptionValues>,
    loaded: bool,
    pending: i64,
    steps: std::collections::VecDeque<([i64; 4], u8)>,
    pub choice: u8,
    install: Install,
}
impl Room {
    pub fn new() -> Result<Self, String> {
        Ok(Self {
            lobby: room(Open)?,
            code_input: String::new(),
            message: String::new(),
            busy: false,
            local: None,
            slots: Vec::new(),
            saved: None,
            loaded: false,
            pending: 0,
            steps: Default::default(),
            choice: 0,
            install: Install::default(),
        })
    }
    pub fn local_index(&self) -> Option<usize> {
        self.slots.iter().position(|slot| Some(*slot) == self.local)
    }
    pub fn host(&self) -> bool {
        self.local.is_some() && self.local == self.lobby.host
    }
    pub fn active(&self) -> bool {
        self.saved.is_some()
    }
    pub fn restore(&mut self, s: &mut Studio) {
        let _ = room(Leave);
        if let Some(values) = self.saved.take() {
            s.values = values
        }
    }
    pub fn pause(&mut self, on: bool) {
        let _ = room(Pause(on));
    }
    pub fn pump(&mut self, s: &mut Studio, ui: &mut Ui) -> Result<(), String> {
        if self.active() && !self.loaded && !s.destination {
            room(Loaded)?;
            self.loaded = true;
        }
        self.lobby = room(Poll)?;
        self.local = self.lobby.local;
        if ui.interactive && self.loaded && !s.paused && s.status().phase == PLAY {
            self.pending |=
                s.bindings(ui.input, true) & (PRIMARY | DASH | SPECIAL | ENTER_GATE | WAKE)
        } else {
            self.pending = 0
        }
        for e in std::mem::take(&mut self.lobby.events) {
            match e {
                RoomEvent::Joined => {
                    room(Setup(vec![s.option("airframe")]))?;
                }
                RoomEvent::Started(seed, players) => {
                    self.slots = players.iter().map(|p| p.0).collect();
                    let fighters = players
                        .iter()
                        .map(|p| fighter(&p.1).ok_or("Invalid fighter"))
                        .collect::<Result<Vec<_>, _>>()?;
                    let mine = fighters[self.local_index().ok_or("Missing local pilot")?];
                    s.rt.squad(&fighters, seed)?;
                    let mut values = s.rt.def.options.defaults();
                    values.0.insert("airframe".into(), mine.into());
                    values.0.insert("weapon".into(), mine.into());
                    self.saved = Some(std::mem::replace(&mut s.values, values));
                    s.destination = true;
                    s.paused = false;
                    s.score = Score::default();
                    self.pending = 0;
                }
                RoomEvent::Tick(tick) => {
                    let steer = if ui.interactive {
                        s.bindings(ui.input, true)
                    } else {
                        AUTO
                    } | std::mem::take(&mut self.pending);
                    let pick = if self.host() {
                        std::mem::take(&mut self.choice)
                    } else {
                        0
                    };
                    room(Submit(vec![steer as u8, (steer >> 8) as u8, pick]))?;
                    let (mut bits, choice) = commands(&tick, &self.slots, self.lobby.host);
                    for i in 0..HZ / mc_core::TICKS_PER_SECOND {
                        self.steps
                            .push_back((bits, if i == 0 { choice } else { 0 }));
                        for b in &mut bits {
                            *b &= !(DASH | SPECIAL | ENTER_GATE | WAKE);
                        }
                    }
                }
                RoomEvent::Paused(paused) => s.paused = paused,
            }
        }
        // Present the six steps in a turn at flight speed. Preserve their
        // order through hitches, never predicting another pilot's inputs.
        if self.active() && !s.paused {
            s.elapsed = (s.elapsed + ui.dt.clamp(0.0, 0.1) * HZ as f32).min(8.0);
            if self.steps.is_empty() {
                s.elapsed = s.elapsed.min(1.0);
            }
            while s.elapsed >= 1.0 || self.steps.len() > 12 {
                let Some((bits, choice)) = self.steps.pop_front() else {
                    break;
                };
                s.elapsed = (s.elapsed - 1.0).max(0.0);
                let before = s.status();
                if before.phase == CHOICE {
                    let Some((index, progress)) = self.install.step(choice) else {
                        continue;
                    };
                    if s.rt.guest.backend().progress.midwave == BRANCH {
                        if progress < 1.0 {
                            continue;
                        }
                    } else if s.selection.is_none() {
                        s.start_selection(ui, index);
                    }
                    if progress < 1.0 {
                        s.selection = Some((index, progress));
                        continue;
                    }
                    s.rt.event(inbox::CLICK, "", index as i64 + 1);
                    s.selection = None;
                    effects::install(ui.audio, s.rt.guest.backend().progress.midwave == ROUTING);
                } else if before.phase != PLAY {
                    continue;
                }
                if before.phase == PLAY && choice >= 4 {
                    s.rt.event(DESIGN_BUTTON, "", i64::from(choice - 4));
                }
                s.rt.step(&bits, (600, 200))?;
                s.after_step(ui, before);
            }
        }
        Ok(())
    }
}
include!("squad.rs");
