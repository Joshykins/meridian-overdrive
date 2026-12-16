//! Practice-only controls. Saved experiments never affect the campaign.
use super::*;

fn preset_file() -> Result<std::path::PathBuf, String> {
    Ok(crate::settings::config_dir()
        .ok_or("Settings unavailable")?
        .join("overdrive.ron"))
}

pub(super) fn load_preset(rt: &Runtime) -> Result<Option<OptionValues>, String> {
    let path = preset_file()?;
    if !path.exists() {
        return Ok(None);
    }
    let text = std::fs::read_to_string(path).map_err(|e| e.to_string())?;
    let mut v: OptionValues = ron::from_str(&text).map_err(|e| e.to_string())?;
    // Migrate older studio saves without reintroducing run length or difficulty.
    for key in ["route", "waves", "seconds", "missions"] {
        v.0.remove(key);
    }
    rt.def
        .options
        .resolve(&v)
        .map(Some)
        .map_err(|e| e.to_string())
}

fn save_preset(values: &OptionValues) -> Result<(), String> {
    let path = preset_file()?;
    let text = ron::ser::to_string_pretty(values, ron::ser::PrettyConfig::default())
        .map_err(|e| e.to_string())?;
    std::fs::create_dir_all(path.parent().unwrap()).map_err(|e| e.to_string())?;
    std::fs::write(&path, text).map_err(|e| e.to_string())
}

impl Studio {
    pub(super) fn editor(&mut self, ui: &mut Ui, panel: Rect) -> Result<(bool, bool), String> {
        ui.fill(panel, rgb(0x0e1929, 1.0));
        ui.vline(panel.x, 0.0, panel.h, rgb(ICE, 0.2));
        let x = panel.x + 22.0;
        let w = panel.w - 44.0;
        let rows = self.rt.def.options.options.len() as f32;
        let dy = ((panel.h - 54.0) / (11.25 + rows)).min(49.0);
        let row = |i: f32| Rect::new(x, 28.0 + dy * i, w, dy - 7.0);
        ui.text(
            x,
            row(0.0).mid_y(),
            type_scale::OVERLINE,
            rgb(ICE, 1.0),
            "OVERDRIVE STUDIO",
        );
        ui.text_fit_left(
            x,
            row(0.85).mid_y(),
            w,
            type_scale::BODY,
            rgb(DIM, 1.0),
            "Practice   /   Invulnerable   /   No career saves",
        );
        ui.section(x, row(1.96).mid_y(), w, "Practice settings");
        for i in 0..self.rt.def.options.options.len() {
            let o = &self.rt.def.options.options[i];
            let value = self.values.0[&o.key];
            let r = row(3.0 + i as f32);
            ui.text_fit_left(
                x,
                r.mid_y(),
                r.w * 0.47,
                type_scale::BODY,
                rgb(WHITE, 1.0),
                &self.rt.strings.say(&o.label),
            );
            let split = 0.48;
            let control = Rect::new(x + r.w * split, r.y, r.w * (1.0 - split), r.h);
            let step = ui.stepper(
                id("arena-option", i),
                control,
                &options::value_words(&self.rt.strings, o, value),
                rgb(ICE, 1.0),
                true,
            );
            if step != 0 {
                let mut next = self.values.clone();
                next.0.insert(
                    o.key.clone(),
                    options::stepped(&o.kind, value, step, ui.input.shift),
                );
                self.tune(next)?;
            }
        }
        // Keep the transport and file controls below a variable-length schema.
        let row = |i: f32| row(2.0 + rows + i);
        let cells = |i: f32, b: usize, n: usize| {
            let r = row(i);
            let width = (w + 6.0) / n as f32;
            Rect::new(x + width * b as f32, r.y, width - 6.0, r.h)
        };
        let phase = self.status().phase;
        let playing = phase == PLAY;
        if ui.button(
            id("arena-hold", 0),
            cells(1.25, 0, 3),
            if self.paused { "Resume" } else { "Pause" },
            ButtonKind::Secondary,
            playing,
        ) {
            self.paused = !self.paused;
        }
        if ui.button(
            id("arena-slow", 0),
            cells(1.25, 1, 3),
            if self.slow { "0.25x" } else { "1x" },
            ButtonKind::Secondary,
            true,
        ) {
            self.slow = !self.slow;
        }
        let step = ui.button(
            id("arena-step", 0),
            cells(1.25, 2, 3),
            "Step",
            ButtonKind::Secondary,
            playing && self.paused,
        );
        if ui.button(
            id("arena-restart", 0),
            cells(2.25, 0, 4),
            "Restart",
            ButtonKind::Secondary,
            true,
        ) {
            self.reset()?;
        }
        for i in 0..3 {
            if ui.button(
                id("arena-base", i),
                cells(2.25, i + 1, 4),
                &format!("Base {}", i + 1),
                ButtonKind::Secondary,
                true,
            ) {
                self.reset()?;
                self.rt.event(inbox::SIGNAL, "base", i as i64 + 1);
                self.paused = false;
            }
        }
        for (i, boss) in [1, 4, 2, 3, 5].into_iter().enumerate() {
            if ui.button(
                id("arena-boss", i),
                cells(3.25, i, 5),
                &format!("B{}", i + 1),
                if self.status().boss == boss {
                    ButtonKind::Primary
                } else {
                    ButtonKind::Secondary
                },
                true,
            ) {
                self.reset()?;
                self.rt.event(inbox::SIGNAL, "boss", boss.into());
                self.paused = false;
            }
        }
        let sprites = &self.rt.guest.backend().sprites;
        let count = sprites.iter().filter(|s| s.kind == ORB).count();
        let stats = format!(
            "{count} shots    /    Tick {}    /    {}k fuel",
            self.rt.tick,
            self.rt.fuel / 1000
        );
        ui.text_fit_left(
            x,
            row(4.4).mid_y(),
            w,
            type_scale::CAPTION,
            rgb(ICE, 1.0),
            &stats,
        );
        ui.text_fit_left(
            x,
            row(5.1).mid_y(),
            w,
            type_scale::NOTE,
            rgb(DIM, 1.0),
            "Route uses the current range terrain",
        );
        if ui.button(
            id("arena-save", 0),
            cells(6.0, 0, 2),
            "Save preset",
            ButtonKind::Primary,
            true,
        ) {
            self.notice = match save_preset(&self.values) {
                Ok(()) => "Practice settings saved".into(),
                Err(e) => format!("Save failed   /   {e}"),
            };
        }
        if ui.button(
            id("arena-load", 0),
            cells(6.0, 1, 2),
            "Load preset",
            ButtonKind::Secondary,
            true,
        ) {
            self.notice = match load_preset(&self.rt) {
                Ok(Some(v)) => {
                    self.tune(v)?;
                    "Reloaded saved preset".into()
                }
                Ok(None) => "No saved preset yet".into(),
                Err(e) => format!("Reload failed   /   {e}"),
            };
        }
        ui.text_fit_left(
            x,
            row(7.1).mid_y(),
            w,
            type_scale::NOTE,
            rgb(GOLD, 1.0),
            &self.notice,
        );
        if ui.button(
            id("arena-update", 0),
            cells(8.25, 0, 2),
            "Reload game",
            ButtonKind::Secondary,
            true,
        ) {
            // Replace only a fully checked and initialised instance. A broken
            // external build leaves the current practice run usable.
            self.notice = match Runtime::load("overdrive", true, FIELDS).and_then(|mut rt| {
                rt.restart(&self.values, 1, true)?;
                Ok(rt)
            }) {
                Ok(rt) => {
                    self.values = rt
                        .def
                        .options
                        .resolve(&self.values)
                        .map_err(|e| e.to_string())?;
                    self.rt = rt;
                    self.selection = None;
                    self.pending = 0;
                    self.elapsed = 0.0;
                    "Bundle reloaded   /   Practice restarted".into()
                }
                Err(e) => format!("Reload failed   /   {e}"),
            };
        }
        let exit = ui.button(
            id("arena-exit", 0),
            cells(8.25, 1, 2),
            "Return to range",
            ButtonKind::Secondary,
            true,
        );
        Ok((exit, step))
    }
}
