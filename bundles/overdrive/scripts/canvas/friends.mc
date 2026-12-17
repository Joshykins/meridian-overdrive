import parent::*;

message Controls { buttons: u16, choice: u8 }

import math::PlayerId;
import canvas::{room, RoomAction::*, RoomEvent};
struct Room {
    lobby: canvas::Room,
    code_input: String,
    message: String,
    busy: bool,
    local: Option<PlayerId>,
    slots: List<PlayerId>,
    saved: Option<OptionValues>,
    loaded: bool,
    pending: i64,
    steps: Queue<([i64; 4], u8)>,
    choice: u8,
    install: Install,
}
extend Room {
    fn new() -> Result<Self, String> {
        Ok(Self {
            lobby: room(Open)?,
            code_input: String::new(),
            message: String::new(),
            busy: false,
            local: None,
            slots: List::new(),
            saved: None,
            loaded: false,
            pending: 0,
            steps: Default::default(),
            choice: 0,
            install: Install::default(),
        })
    }
    query local_index() -> Option<usize> {
        self.slots.iter().position(|slot| Some(*slot) == self.local)
    }
    query host() -> bool {
        self.local.is_some() && self.local == self.lobby.host
    }
    query active() -> bool {
        self.saved.is_some()
    }
    update restore(s: ~Studio) {
        let _ = room(Leave);
        if let Some(values) = self.saved.take() {
            s.values = values
        }
    }
    update pause(on: bool) {
        let _ = room(Pause(on));
    }
    update pump(s: ~Studio, ui: ~Ui) -> Result<(), String> {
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
        for e in take(~self.lobby.events) {
            match e {
                RoomEvent::Joined => {
                    room(Setup(list[s.option("airframe")]))?;
                }
                RoomEvent::Started(seed, players) => {
                    self.slots = players.iter().map(|p| p.0).collect();
                    let fighters = players
                        .iter()
                        .map(|p| fighter(@p.1).ok_or("Invalid fighter"))
                        .collect::<Result<List<_>, _>>()?;
                    let mine = fighters[self.local_index().ok_or("Missing local pilot")?];
                    s.rt.squad(@fighters, seed)?;
                    var values = s.rt.def.options.defaults();
                    values.0.insert("airframe".into(), mine.into());
                    values.0.insert("weapon".into(), mine.into());
                    self.saved = Some(replace(~s.values, values));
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
                    } | take(~self.pending);
                    let pick = if self.host() {
                        take(~self.choice)
                    } else {
                        0
                    };
                    room(Submit(canvas::message(Controls { buttons: steer as u16, choice: pick })))?;
                    let (mut bits, choice) = commands(@tick, @self.slots, self.lobby.host);
                    for i in 0..HZ / math::TICKS_PER_SECOND {
                        self.steps
                            .push_back((bits, if i == 0 { choice } else { 0 }));
                        for b in ~bits {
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
                s.rt.step(@bits, (600, 200))?;
                s.after_step(ui, before);
            }
        }
        Ok(())
    }
}
include squad;
