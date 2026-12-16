//! Overdrive uses the Skirmish layout for solo flights and private rooms.
use super::*;
use crate::ui::{
    emblem::{self, Art},
    ink,
};

pub(super) fn frame(ui: &mut Ui, title: &str, caption: &str) -> (Rect, Rect) {
    lineup::named_header(ui, title, caption, 1.0);
    let panels = lineup::panels(ui);
    for side in [panels.0, panels.1] {
        ui.fill_cut(
            Rect::new(side.x - 20.0, side.y - 18.0, side.w + 40.0, side.h + 36.0),
            9.0,
            ink(0.29),
        );
    }
    panels
}

pub(super) fn seat(ui: &mut Ui, row: Rect, i: usize, name: &str, name_w: f32, occupied: bool) {
    let hover = row.contains(ui.cursor) && ui.interactive;
    let lit = ui.ease(id("pilot-hover", i), if hover { 1.0 } else { 0.0 }, 12.0);
    lineup::seat_surface(ui, row, lit, false, false, false);
    let live = if occupied { 1.0 } else { 0.32 };
    let color = crate::setup::TEAM_COLORS[units::PILOT_COLORS[i] as usize];
    let swatch = Rect::new(row.x + 10.0, row.mid_y() - 11.0, 22.0, 22.0);
    lineup::seat_swatch(ui, row, swatch, color, live, 0.15);
    ui.label_centred(
        swatch.x + 11.0,
        row.mid_y(),
        pen::CAPTION.tone(if occupied {
            palette::INK
        } else {
            palette::TEXT
        }),
        &(i + 1).to_string(),
    );
    ui.label_fit_left(
        row.x + 46.0,
        row.mid_y(),
        name_w,
        if occupied {
            pen::VALUE_TEXT
        } else {
            pen::BODY_DIM
        },
        name,
    );
}

impl Studio {
    pub(super) fn flight_plan(
        &mut self,
        ui: &mut Ui,
        left: Rect,
        charts: Option<&mut previews::Previews>,
    ) -> Result<(), String> {
        if let Some(d) = self.rt.def.design.as_deref() {
            let layout = lineup::match_layout(ui, left);
            let r = layout.chart;
            if let Some(charts) = charts {
                charts.draw(ui, self.chart.as_deref(), &self.rt.title, r, 1.);
            }
            let info = layout.details;
            ui.section(info.x, info.y + 12., info.w, "Game plan");
            let label = d.chapters.first().map_or_else(
                || "Four districts · Five guardians".into(),
                |c| format!("{} missions · {}", d.chapters.len(), c.name),
            );
            ui.label_fit_left(info.x, info.y + 38., info.w, pen::VALUE_TEXT, &label);
            return Ok(());
        }
        let layout = lineup::match_layout(ui, left);
        let d = layout.details;
        let beside = layout.beside;
        let mut area = layout.chart;
        let height = if beside { 64.0 } else { 46.0 };
        ui.fill(
            Rect::new(d.x, d.y + 2.0, 3.0, height - 4.0),
            rgb(palette::ACCENT, 0.94),
        );
        ui.label(d.x + 12.0, d.y + 13.0, pen::ITEM_ACCENT, "Skyline");
        ui.label(
            d.x + 12.0,
            d.y + 34.0,
            pen::MICRO_DIM,
            "4 × 16 km   ·   Solo   ·   Online co-op",
        );
        if beside {
            ui.label(
                d.x + 12.0,
                d.y + 53.0,
                pen::MICRO_DIM,
                "Four biomes   ·   Five bosses",
            );
            ui.section(d.x, d.y + 91.0, d.w, "Flight plan");
            let step = ((d.h - 168.0) / 4.0).clamp(38.0, 76.0);
            for (i, lane) in LANES.iter().enumerate() {
                let row = Rect::new(d.x, d.y + 112.0 + i as f32 * step, d.w, step - 6.0);
                let selected = self.briefing == i;
                if ui.tile(id("lane", i), row, selected, true).clicked {
                    self.briefing = i;
                    ui.audio.play(Sfx::Tick);
                }
                let n = i as u8 + 1;
                ui.label(
                    row.x + 12.0,
                    row.mid_y(),
                    if selected {
                        pen::VALUE_ACCENT
                    } else {
                        pen::VALUE_TEXT
                    },
                    &format!("{n:02}"),
                );
                ui.label_fit_left(
                    row.x + 45.0,
                    row.mid_y(),
                    row.w - 146.0,
                    pen::VALUE_TEXT,
                    &self.word("mission", n),
                );
                ui.label_right(row.right() - 12.0, row.mid_y(), pen::NOTE_DIM, lane);
            }
            let y = d.y + 132.0 + step * 4.0;
            ui.label(d.x, y, pen::BODY_DIM, "Final boss");
            ui.label_right(d.right(), y, pen::ITEM_ACCENT, &self.word("boss", 5));
        } else {
            area.y += 52.0;
            area.h -= 52.0;
            ui.label_right(
                d.right(),
                d.y + 13.0,
                pen::VALUE_TEXT,
                "4 missions   ·   5 bosses",
            );
        }
        let side = (area.h.min(area.w) - 16.0).min(lineup::MAX_CHART_SIDE);
        let width = if beside { side } else { area.w - 16.0 };
        let center = area.x + area.w * 0.5;
        let frame = Rect::new(center - width * 0.5, area.mid_y() - side * 0.5, width, side);
        let strip = Rect::new(center - side * 0.125, frame.y, side * 0.25, side);
        ui.fill(frame, ink(0.92));
        if let Some(charts) = charts {
            charts.draw(ui, self.chart.as_deref(), "Skyline", strip, 1.0);
        }
        lineup::chart_frame(ui, frame, [4096.0, 16384.0]);
        let mut shown = self.briefing;
        for (i, [east, north]) in SKYLINE_AIRFIELDS.into_iter().enumerate() {
            let x = strip.x + strip.w * east as f32 / 4096.0;
            let y = frame.bottom() - side * north as f32 / 16384.0;
            let left_side = i % 2 == 1;
            let from = if left_side { frame.x } else { x - 18.0 };
            let to = if left_side { x + 18.0 } else { frame.right() };
            let hit = ui.interact(
                id("airfield", i),
                Rect::new(from, y - 20.0, to - from, 40.0),
                true,
            );
            if hit.clicked {
                self.briefing = i;
                ui.audio.play(Sfx::Tick);
            }
            if hit.hovered {
                shown = i;
            }
            let selected = i == self.briefing;
            let color = if selected {
                palette::ACCENT
            } else {
                palette::TEXT
            };
            let c = rgb(color, 1.0);
            let end = if left_side {
                strip.x - 5.0
            } else {
                strip.right() + 5.0
            };
            ui.hline(
                x.min(end),
                y,
                (x - end).abs(),
                rgb(color, if selected { 0.7 } else { 0.32 }),
            );
            lineup::start_marker(
                ui,
                Vec2::new(x, y),
                i,
                Some([c[0], c[1], c[2]]),
                hit.glow,
                if selected { 1.0 } else { 0.0 },
            );
            ui.label_centred(x, y, pen::CAPTION_TEXT, &(i + 1).to_string());
            let text_x = if left_side {
                frame.x + 6.0
            } else {
                strip.right() + 12.0
            };
            let w = strip.x - frame.x - 20.0;
            let label = if beside {
                LANES[i].to_owned()
            } else {
                self.word("mission", i as u8 + 1)
            };
            ui.label_fit(text_x + w * 0.5, y, w, pen::VALUE.tone(color), &label);
        }
        self.mission_brief(ui, layout.chat, shown)
    }

    fn mission_brief(&self, ui: &mut Ui, r: Rect, i: usize) -> Result<(), String> {
        ui.section(r.x, r.y + 10.0, r.w, "Mission briefing");
        let n = i as u8 + 1;
        let objective = [
            "Choose an objective and sponsor",
            "Choose a sponsor or a supply route",
            "Chart three routes before Whiteout",
            "Break the four phases of Oblivion",
        ][i];
        let defenses = [
            "2 towers and 1 hangar",
            "Eclipse ambush, then 3 towers and 2 hangars",
            "4 towers and 3 hangars",
            "Arena   ·   No reinforcements for your squad",
        ][i];
        let body = Rect::new(r.x, r.y + 32.0, r.w, r.h - 32.0);
        ui.fill(body, ink(0.42));
        ui.frame(body, rgb(palette::LINE, 0.13));
        let x = body.x + 16.0;
        let w = if r.w < 440.0 {
            body.w - 32.0
        } else {
            body.w * 0.59 - 16.0
        };
        let y = body.mid_y();
        ui.label_fit_left(
            x,
            y - 37.0,
            w,
            pen::ITEM_TEXT,
            &format!("{n:02}    {}    /    {}", self.word("mission", n), LANES[i]),
        );
        ui.label_fit_left(x, y - 8.0, w, pen::BODY_TEXT, objective);
        ui.label_fit_left(x, y + 14.0, w, pen::BODY_DIM, defenses);
        ui.label_fit_left(
            x,
            y + 38.0,
            w,
            pen::VALUE_ACCENT,
            &format!("Guardian    {}", self.word("boss", [1, 2, 3, 5][i])),
        );
        if r.w >= 440.0 {
            let scene = self
                .rt
                .guest
                .backend()
                .scene
                .as_ref()
                .ok_or("Missing mission models")?;
            let key = [
                &scene.encounters[0][7],
                &scene.encounters[1][5],
                &scene.models[4],
                &scene.support[2],
            ][i];
            let size = (r.w * 0.37).min(body.h * 1.52);
            let clip = ui.clip_begin(body.inset(1.0));
            ui.unit_showcase(
                3,
                key,
                Rect::new(
                    body.x + body.w * 0.79 - size * 0.5,
                    y - size * 0.5,
                    size,
                    size,
                ),
                -2.48 + 0.15 * (ui.time * 0.55).sin(),
            );
            ui.clip_end(clip);
        }
        Ok(())
    }
    pub(super) fn model(&self, i: usize) -> Result<&str, String> {
        let scene = self
            .rt
            .guest
            .backend()
            .scene
            .as_ref()
            .ok_or("Missing fighter models")?;
        Ok([&scene.models[0], &scene.hulls[0], &scene.hulls[1]][i])
    }

    fn pilot(&self, ui: &mut Ui, r: Rect) {
        let fighter = self.option("airframe");
        let row = Rect::new(r.x, r.y + 28.0, r.w, 50.0);
        let craft = r.x + r.w * 0.42;
        let weapon = r.x + r.w * 0.65;
        let hull = r.right() - 76.0;
        for (x, label) in [
            (r.x + 46.0, "Pilot"),
            (craft, "Fighter"),
            (weapon, "Weapon"),
            (hull, "Hull"),
        ] {
            ui.label(x, r.y + 10.0, pen::MICRO_DIM, label);
        }
        seat(ui, row, 0, &self.callsign, craft - r.x - 60.0, true);
        ui.label(
            craft,
            row.mid_y(),
            pen::VALUE_ACCENT,
            &self.word("airframe", fighter),
        );
        ui.label(
            weapon,
            row.mid_y(),
            pen::VALUE_TEXT,
            &self.word("weapon", fighter),
        );
        ui.label(
            hull,
            row.mid_y(),
            pen::VALUE_TEXT,
            &self.status().hp[0].to_string(),
        );
    }

    fn flight_controls(&self, ui: &mut Ui, r: Rect) {
        ui.section(r.x, r.y + 11.0, r.w, "Flight controls");
        let step = ((r.h - 34.0) / 2.0).min(52.0);
        let controls = self
            .rt
            .def
            .design
            .as_ref()
            .map(|d| d.controller.clone())
            .unwrap_or_default();
        let k = controls
            .keys
            .map(|b| mc_mode::design::Key::LABELS[b as usize]);
        for (i, (action, key)) in [
            ("Move · Focus", format!("{} · {}", k[..4].join(""), k[7])),
            (
                "Light attack",
                if controls.auto_fire { "Auto" } else { k[4] }.to_string(),
            ),
            (
                "Special · Dash",
                format!(
                    "{} · {}",
                    if controls.special { k[5] } else { "—" },
                    if controls.evade { k[6] } else { "—" }
                ),
            ),
            ("Wake · Exit", format!("{} · {}", k[8], k[9])),
        ]
        .into_iter()
        .enumerate()
        {
            let col = deck::cell(r, i % 2, 2);
            let y = r.y + 30.0 + (i / 2) as f32 * step;
            let line = Rect::new(col.x, y, col.w, step - 5.0);
            ui.fill(line, ink(0.46));
            ui.label_fit_left(
                line.x + 10.0,
                line.mid_y(),
                line.w * 0.54,
                pen::BODY_DIM,
                action,
            );
            ui.label_fit_left(
                line.x + line.w * 0.6,
                line.mid_y(),
                line.w * 0.37,
                pen::VALUE_TEXT,
                &key,
            );
        }
    }

    pub(super) fn fighters(&mut self, ui: &mut Ui, r: Rect, enabled: bool) -> Result<(), String> {
        ui.section(
            r.x,
            r.y + 12.0,
            r.w,
            if enabled {
                "Your fighter"
            } else {
                "Your fighter   ·   Locked"
            },
        );
        let height = (r.h - 100.0).clamp(86.0, 300.0);
        let band = Rect::new(r.x, r.y + 34.0, r.w, height);
        for (i, art) in [Art::Eagle, Art::Compass, Art::Crown]
            .into_iter()
            .enumerate()
        {
            let tile = deck::cell(band, i, 3);
            let key = [KeyCode::Digit1, KeyCode::Digit2, KeyCode::Digit3][i];
            if enabled
                && ui.interactive
                && ui.mem.editing.is_none()
                && ui.input.tapped.contains(&key)
            {
                self.pick("airframe", i)?;
                ui.audio.play(Sfx::Tick);
            }
            let selected = self.option("airframe") == i as u8;
            if ui.tile(id("airframe", i), tile, selected, enabled).clicked {
                self.pick("airframe", i)?;
                ui.audio.play(Sfx::Tick);
            }
            let mid = tile.x + tile.w * 0.5;
            let size = (tile.w - 14.0).min((tile.h - 27.0) * 1.82);
            let clip = ui.clip_begin(tile.inset(3.0));
            ui.unit_showcase(
                i,
                self.model(i)?,
                Rect::new(
                    mid - size * 0.5,
                    tile.mid_y() - 12.0 - size * 0.5,
                    size,
                    size,
                ),
                -0.62 + 0.22 * (ui.time * 0.75).sin(),
            );
            ui.clip_end(clip);
            ui.key_cap(tile.x + 11.0, tile.y + 11.0, &(i + 1).to_string(), selected);
            emblem::symbol(
                ui,
                art,
                Rect::new(tile.right() - 37.0, tile.y + 8.0, 28.0, 28.0),
                0.88,
            );
            ui.label_centred(
                mid,
                tile.bottom() - 20.0,
                if selected {
                    pen::ITEM_ACCENT
                } else {
                    pen::ITEM_TEXT
                },
                &self.word("airframe", i as u8),
            );
        }
        let i = self.option("airframe");
        let y = band.bottom() + 23.0;
        ui.label_fit_left(
            r.x,
            y,
            r.w,
            pen::VALUE_TEXT,
            &format!(
                "LMB  {}    ·    Q  {}",
                self.word("weapon", i),
                self.word("special", i)
            ),
        );
        for (j, group) in ["weapon_detail", "special_detail"].into_iter().enumerate() {
            ui.label_fit_left(
                r.x,
                y + 21. + j as f32 * 18.,
                r.w,
                pen::NOTE_TEXT,
                &self.word(group, i),
            );
        }
        Ok(())
    }

    pub(super) fn hangar(
        &mut self,
        ui: &mut Ui,
        charts: Option<&mut previews::Previews>,
    ) -> Result<bool, String> {
        let (left, right) = frame(ui, &self.rt.title, "");
        self.flight_plan(ui, left, charts)?;
        self.pilot(ui, right);
        let gap = (right.h * 0.045).clamp(14.0, 40.0);
        let top = right.y + 78.0 + gap;
        let controls = (right.h * 0.21).clamp(102.0, 138.0);
        let y = right.bottom() - controls;
        self.fighters(ui, Rect::new(right.x, top, right.w, y - gap - top), true)?;
        self.flight_controls(ui, Rect::new(right.x, y, right.w, controls));
        let actions = lineup::footer(
            ui,
            "Back",
            (
                "Start Match",
                ButtonKind::Primary,
                self.rt.preview || self.rt.def.seats.min_players == 1,
            ),
            (!self.rt.preview && self.rt.def.seats.max_players > 1)
                .then_some(("Online Co-op", true)),
            &self.career(),
            palette::DIM,
            (!self.notice.is_empty()).then_some(self.notice.as_str()),
        );
        if actions.back || (ui.interactive && ui.input.key(Key::Escape)) {
            return Ok(true);
        }
        if actions.beside
            || actions.launch
            || ((self.rt.preview || self.rt.def.seats.min_players == 1)
                && ui.interactive
                && ui.input.key(Key::Enter))
        {
            if self.rt.preview {
                self.paused = false;
                return Ok(false);
            }
            match self.terrain() {
                Ok(map) if actions.beside => {
                    self.friends = Some(friends::Room::new(&self.rt, map.content_id()));
                }
                Ok(map) => {
                    self.destination = Some(map);
                    self.paused = false;
                    ui.audio.play(Sfx::Launch);
                }
                Err(e) => self.notice = format!("Cannot load map   /   {e}"),
            }
        }
        Ok(false)
    }
}
