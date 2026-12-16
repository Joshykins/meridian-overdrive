//! Squadron setup, in-flight choices and the run report.
use super::*;

// Keep lettering readable over bright water and sunlit hangar scenery.
pub(super) fn shade(ui: &mut Ui, r: Rect) {
    ui.fill_cut(r.inset(2.0), 9.0, mc_view::ui::ink(0.52));
}

pub(super) fn panel(ui: &mut Ui, field: Rect, width: f32, height: f32, practice: bool) -> Rect {
    let w = width.min(field.w - 12.0);
    let top = (field.mid_y() - height * 0.5).max(4.0);
    let r = Rect::new(field.x + (field.w - w) * 0.5, top, w, height);
    if practice {
        ui.fill(field, mc_view::ui::ink(0.55));
    } else {
        ui.veil(0.55);
    }
    ui.panel(r);
    shade(ui, r);
    Rect::new(r.x + 26.0, r.y + 24.0, w - 52.0, height - 48.0)
}

pub(super) fn cell(row: Rect, i: usize, n: usize) -> Rect {
    let pitch = (row.w + 10.0) / n as f32;
    Rect::new(row.x + i as f32 * pitch, row.y, pitch - 10.0, row.h)
}

impl Studio {
    pub(super) fn goal(&self, wave: u32, target: u8) -> u8 {
        self.rt.def.design.as_ref().map_or_else(
            || sector_goal(wave, target),
            |d| {
                let i = match target {
                    PLANE => 0,
                    SHIP => 1,
                    _ => 2,
                };
                d.goals[i][wave.clamp(1, 3) as usize - 1]
            },
        )
    }
    pub(super) fn option(&self, key: &str) -> u8 {
        self.values.0.get(key).copied().unwrap_or(0).clamp(
            0,
            if matches!(key, "airframe" | "weapon") {
                2
            } else {
                255
            },
        ) as u8
    }

    pub(super) fn word(&self, key: &str, n: u8) -> String {
        self.rt.strings.say(&Text::key(format!("{key}.{n}")))
    }

    pub(super) fn pick(&mut self, key: &str, i: usize) -> Result<(), String> {
        let mut next = self.values.clone();
        next.0.insert(key.into(), i as i64);
        self.notice.clear();
        self.tune(next)
    }

    pub(super) fn career(&self) -> String {
        if self.practice || self.friends.is_some() {
            return "Unranked flight    ·    Career unchanged".into();
        }
        let deck = self.rt.guest.backend().deck;
        let index = usize::from(deck.artifact.min(7));
        let rank = attunement(self.rt.guest.backend().log.experience[index]);
        let relic = ARTIFACT_NAMES[index];
        let unlock = if deck.cleared != 0 {
            "Pressure unlocked"
        } else {
            "Clear Caldera to unlock Pressure"
        };
        format!(
            "{} renown    ·    {relic} {rank}    ·    {unlock}",
            deck.balance
        )
    }

    pub(super) fn dialog(&mut self, ui: &mut Ui, field: Rect) -> Result<bool, String> {
        let s = self.status();
        if s.phase == CHOICE {
            return self.draft(ui, field);
        }
        let playing = s.phase == PLAY;
        let footer = self.flight_report(ui, field, false);
        let row = |i| cell(footer, i, 3);
        let action = if playing {
            "Resume"
        } else if self.friends.is_some() {
            "Return to lobby"
        } else {
            "Try again"
        };
        let go = ui.button(id("arena-go", 0), row(2), action, ButtonKind::Primary, true)
            || (ui.interactive && ui.input.key(Key::Enter));
        if self.friends.is_none() || playing {
            if ui.button(
                id("arena-hangar", 0),
                row(1),
                if playing { "End run" } else { "Change fighter" },
                ButtonKind::Secondary,
                true,
            ) {
                if let Some(mut room) = self.friends.take() {
                    room.restore(self);
                }
                self.reset()?;
                self.paused = true;
                return Ok(false);
            }
        }
        let back = ui.button(
            id("arena-leave", 0),
            row(0),
            if self.practice {
                "Return to range"
            } else {
                "Back to Arcade"
            },
            ButtonKind::Secondary,
            true,
        );
        if go {
            if let Some(room) = &mut self.friends {
                if playing {
                    room.pause(false);
                } else if let Some(mut room) = self.friends.take() {
                    room.restore(self);
                    self.reset()?;
                    self.paused = true;
                }
                return Ok(false);
            }
            if !playing {
                self.reset()?;
            }
            self.paused = false;
            ui.audio.play(if playing { Sfx::Back } else { Sfx::Launch });
        }
        Ok(back)
    }
}
