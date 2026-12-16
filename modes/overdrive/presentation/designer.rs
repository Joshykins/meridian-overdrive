use super::*;
use mc_mode::design::{Aim, Metric, Page, When};
impl Studio {
    pub(super) fn chapter_name(&self) -> Option<&str> {
        self.rt
            .def
            .design
            .as_deref()?
            .chapters
            .get(self.rt.chapter())
            .map(|c| c.name.as_str())
    }
    pub(super) fn bindings(&self, input: &Input, auto: bool) -> i64 {
        let Some(d) = self.rt.def.design.as_deref() else {
            return controls(input, auto);
        };
        let c = &d.controller;
        let mut bits = if c.aim == Aim::Automatic || (auto && c.aim != Aim::Forward) {
            AUTO
        } else {
            0
        };
        for (key, bit) in c.keys.iter().zip([
            UP, LEFT, DOWN, RIGHT, PRIMARY, SPECIAL, DASH, FOCUS, WAKE, ENTER_GATE,
        ]) {
            let Some(code) = key_code(*key) else {
                if input.pressed
                    || (input.down && bit & (PRIMARY | UP | LEFT | DOWN | RIGHT | FOCUS) != 0)
                {
                    bits |= bit;
                }
                continue;
            };
            if input.tapped.contains(&code)
                || (bit & (PRIMARY | UP | LEFT | DOWN | RIGHT | FOCUS) != 0
                    && input.held.contains(&code))
            {
                bits |= bit;
            }
        }
        if c.auto_fire {
            bits |= PRIMARY;
        }
        if !c.special {
            bits &= !SPECIAL;
        }
        if !c.evade {
            bits &= !DASH;
        }
        bits
    }

    pub(super) fn widgets(&mut self, _ui: &mut Ui, page: Page) {
        let Some(d) = self.rt.def.design.as_deref() else {
            return;
        };
        let b = self.rt.guest.backend();
        let s = b.status;
        let value = |metric| match metric {
            Metric::Always => 1,
            Metric::Score => s.score,
            Metric::Kills => b.progress.kills,
            Metric::Hull => s.hp[0].into(),
            Metric::Seconds => b.log.ticks / HZ,
            Metric::NearMisses => s.grazes,
            Metric::Renown => b.progress.renown,
            Metric::Counter => b.vars.get("local.counter").copied().unwrap_or_default() as u32,
            Metric::Mission => {
                if d.chapters.is_empty() {
                    s.wave
                } else {
                    self.rt.chapter() as u32 + 1
                }
            }
            Metric::BossHealth => s.boss_hp,
        };
        let enabled = page == Page::Game && self.friends.as_ref().is_none_or(|r| r.host());
        if let Some(action) = query::<Option<String>>(Draw::Widgets(
            page,
            Metric::ALL.iter().copied().map(value).collect(),
            enabled,
        )) {
            if let Some(index) = d
                .rules
                .iter()
                .position(|r| r.event == When::Button && r.name == action)
            {
                if let Some(room) = self.friends.as_mut() {
                    room.choice = 4 + index as u8;
                } else {
                    self.rt.event(DESIGN_BUTTON, "", index as i64);
                }
            }
        }
    }

    pub(super) fn branch(&mut self, ui: &mut Ui, field: Rect) -> Result<bool, String> {
        let chapter = self
            .rt
            .def
            .design
            .as_ref()
            .and_then(|d| d.chapters.get(self.rt.chapter()))
            .ok_or("Unknown mission")?;
        let r = deck::panel(ui, field, 540., 290., false);
        ui.section(r.x, r.y + 16., r.w, "Choose the next mission");
        let mut choice = None;
        for (i, name) in chapter
            .exits
            .iter()
            .enumerate()
            .filter(|(_, s)| !s.is_empty())
        {
            let active = self.friends.as_ref().is_none_or(|room| room.host());
            if ui.button(
                id("studio-path", i),
                Rect::new(r.x, r.y + 48. + i as f32 * 60., r.w, 48.),
                name,
                ButtonKind::Primary,
                active,
            ) {
                choice = Some(i + 1);
            }
        }
        if let Some(n) = choice {
            if let Some(room) = self.friends.as_mut() {
                room.choice = n as u8;
            } else {
                self.rt.event(inbox::CLICK, "", n as i64);
                self.rt.step(&[AUTO; 4], (600, 200))?;
            }
        }
        Ok(ui.interactive && ui.input.key(Key::Escape))
    }
}

pub(super) fn key_code(key: mc_mode::game::Key) -> Option<KeyCode> {
    use mc_mode::game::Key::*;
    Some(match key {
        W => KeyCode::KeyW,
        A => KeyCode::KeyA,
        S => KeyCode::KeyS,
        D => KeyCode::KeyD,
        Q => KeyCode::KeyQ,
        E => KeyCode::KeyE,
        F => KeyCode::KeyF,
        Up => KeyCode::ArrowUp,
        Left => KeyCode::ArrowLeft,
        Down => KeyCode::ArrowDown,
        Right => KeyCode::ArrowRight,
        Space => KeyCode::Space,
        Shift => KeyCode::ShiftLeft,
        Control => KeyCode::ControlLeft,
        Z => KeyCode::KeyZ,
        X => KeyCode::KeyX,
        C => KeyCode::KeyC,
        R => KeyCode::KeyR,
        Enter => KeyCode::Enter,
        Mouse => return None,
    })
}
