// Co-op timing, pilot controls and room UI. The client supplies transport.
/// Wait the same number of simulation steps on every device. Local visual
/// tuning and frame rate must never change the tick that applies a boon.
#[derive(Default)]
struct Install {
    choice: u8,
    elapsed: u8,
}

impl Install {
    fn step(&mut self, choice: u8) -> Option<(usize, f32)> {
        const STEPS: u8 = 35;
        if self.choice == 0 {
            if !(1..=3).contains(&choice) {
                return None;
            }
            self.choice = choice;
        }
        let index = usize::from(self.choice - 1);
        self.elapsed += 1;
        let progress = f32::from(self.elapsed) / f32::from(STEPS);
        if self.elapsed == STEPS {
            *self = Self::default();
        }
        Some((index, progress))
    }
}

impl Room {
    pub fn draw(
        &mut self,
        s: &mut Studio,
        ui: &mut Ui,
        charts: Option<&mut previews::Previews>,
    ) -> Result<bool, String> {
        let (left, r) = lobby::frame(ui, &s.rt.title, "PRIVATE LOBBY");
        s.flight_plan(ui, left, charts)?;
        let row = |y, h| Rect::new(r.x, r.y + y, r.w, h);
        let host = self.host();
        let online = self.server.online() && !self.busy;
        let me = self
            .lobby
            .players
            .iter()
            .find(|p| Some(p.slot) == self.local);
        let ready = me.is_some_and(|p| p.ready);
        let launching = self.lobby.countdown_ms > 0;
        let top = (r.h * 0.46).clamp(260.0, 338.0);
        let (label, enabled) = if self.net.is_some() {
            let craft = r.x + r.w * 0.39;
            let weapon = r.x + r.w * 0.59;
            let badge = r.right() - 136.0;
            for (x, title) in [
                (r.x + 46.0, "Pilot"),
                (craft, "Fighter"),
                (weapon, "Weapon"),
                (badge, "Status"),
            ] {
                ui.label(x, r.y + 10.0, pen::MICRO_DIM, title);
            }
            let step = ((top - 90.0) * 0.25).min(56.0);
            for i in 0..s.rt.def.seats.max_players.min(4) as usize {
                let b = row(26.0 + step * i as f32, step - 4.0);
                let pilot = self.lobby.players.get(i);
                let name = pilot.map_or_else(
                    || "Open seat".to_owned(),
                    |p| {
                        if Some(p.slot) == self.local {
                            format!("{}   (you)", p.name)
                        } else {
                            p.name.clone()
                        }
                    },
                );
                lobby::seat(ui, b, i, &name, craft - b.x - 58.0, pilot.is_some());
                if let Some(p) = pilot {
                    let person = lineup::Occupant {
                        ready: p.ready,
                        host: Some(p.slot) == self.lobby.host,
                        map: p.map,
                        ..Default::default()
                    };
                    if !person.host {
                        lineup::ready_row(ui, i, b, person.ready);
                    }
                    if let Some(n) = fighter(&p.setup) {
                        ui.label(craft, b.mid_y(), pen::VALUE_TEXT, &s.word("airframe", n));
                        ui.label(weapon, b.mid_y(), pen::BODY_DIM, &s.word("weapon", n));
                    }
                    let cell = Rect::new(badge, b.mid_y() - 15.0, 128.0, 30.0);
                    let _ = lineup::ready_cell(ui, i, i, cell, &person, false);
                }
            }
            let invite = row(32.0 + 4.0 * step, 38.0);
            ui.label(
                r.x,
                invite.mid_y(),
                pen::VALUE_TEXT,
                &format!("Room code     {}", self.invite),
            );
            if ui.button(
                id("copy-flight", 0),
                Rect::new(r.right() - 161.0, invite.y, 161.0, invite.h),
                "Copy invite",
                ButtonKind::Secondary,
                !self.invite.is_empty(),
            ) {
                self.message = if crate::clipboard::copy(&self.invite).is_ok() {
                    "Invite copied"
                } else {
                    "Could not copy invite"
                }
                .into();
            }
            let can_launch = self.lobby.players.len() >= s.rt.def.seats.min_players.max(2) as usize
                && self.lobby.players.iter().all(|p| {
                    fighter(&p.setup).is_some() && (Some(p.slot) == self.local || p.ready)
                });
            let synced = me.is_some_and(|p| fighter(&p.setup) == Some(s.option("airframe")));
            let label = if launching {
                "Launching…"
            } else if host {
                "Start Match"
            } else if ready {
                "Not ready"
            } else {
                "Ready"
            };
            (label, synced && (!host || can_launch) && !launching)
        } else {
            ui.section(r.x, r.y + 12.0, r.w, "Host a game");
            ui.label(
                r.x,
                r.y + 49.0,
                pen::BODY_TEXT,
                if online {
                    "Invite friends with a private room code."
                } else if crate::account::licence().is_none() {
                    "Sign in to host or join an online game."
                } else {
                    "Connecting to the lobby server…"
                },
            );
            if ui.button(
                id("flight-host", 0),
                row(73.0, 46.0),
                "Create room",
                ButtonKind::Secondary,
                online,
            ) {
                self.server
                    .client()
                    .unwrap()
                    .create_room(
                        &s.rt.title,
                        s.rt.def.seats.max_players.min(4),
                        true,
                        self.content,
                    )
                    .map_err(|e| e.to_string())?;
                self.busy = true;
            }
            ui.section(r.x, r.y + top - 106.0, r.w, "Join a friend");
            let entry = row(top - 78.0, 46.0);
            ui.label(r.x, entry.mid_y(), pen::VALUE_TEXT, "Room code");
            ui.text_field(
                id("flight-code", 0),
                Rect::new(r.x + 132.0, entry.y, r.w - 132.0, entry.h),
                &mut self.code_input,
                16,
            );
            (
                "Join room",
                online && self.code_input.trim().parse::<mc_net::RoomCode>().is_ok(),
            )
        };
        let previous = s.option("airframe");
        s.fighters(ui, row(top, r.h - top), !ready && !launching)?;
        if self.local.is_some() && previous != s.option("airframe") {
            if let Some(n) = self.net.as_mut() {
                n.set_setup(vec![s.option("airframe")])
                    .map_err(|e| e.to_string())?;
            }
        }
        let note = if self.busy && self.net.is_none() {
            "Connecting…"
        } else if ready {
            "Select Not ready to change your fighter."
        } else if self.message.is_empty() {
            "Private flights do not change your career."
        } else {
            &self.message
        };
        let action = lineup::footer(
            ui,
            "Back",
            (label, ButtonKind::Primary, enabled),
            None,
            note,
            palette::DIM,
            None,
        );
        if action.launch {
            if let Some(net) = self.net.as_mut() {
                if host {
                    net.request_start();
                } else {
                    net.set_ready(!ready);
                }
            } else if let Ok(code) = self.code_input.trim().parse::<mc_net::RoomCode>() {
                self.server.client().unwrap().find_room(code);
                self.busy = true;
            }
        }
        Ok(
            action.back
                || (ui.interactive && ui.mem.editing.is_none() && ui.input.key(Key::Escape)),
        )
    }
}

fn fighter(setup: &[u8]) -> Option<u8> {
    match setup {
        &[n @ 0..=2] => Some(n),
        _ => None,
    }
}

fn commands(tick: &TickBundle, slots: &[PlayerId], leader: Option<PlayerId>) -> ([i64; 4], u8) {
    let mut bits = [AUTO; 4];
    let mut pick = 0;
    for p in &tick.players {
        let Some(i) = slots.iter().position(|slot| *slot == p.slot) else {
            continue;
        };
        for command in &p.commands {
            if let [low, high, choice] = command.as_slice() {
                let keys = i64::from(u16::from_le_bytes([*low, *high]));
                bits[i] = AUTO
                    | (bits[i] & (DASH | SPECIAL | ENTER_GATE | WAKE))
                    | (keys
                        & (LEFT
                            | RIGHT
                            | UP
                            | DOWN
                            | DASH
                            | FOCUS
                            | PRIMARY
                            | SPECIAL
                            | ENTER_GATE
                            | WAKE));
                if Some(p.slot) == leader && (1..=67).contains(choice) {
                    pick = *choice;
                }
            }
        }
    }
    (bits, pick)
}
