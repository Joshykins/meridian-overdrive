fn sheet(ui: ~Ui, w: f32, h: f32) -> Rect {
    slide_sheet(ui, w, h, 0.)
}
fn slide_sheet(ui: ~Ui, w: f32, h: f32, rise: f32) -> Rect {
    let r = Rect::new(
        (ui.size.x - w).max(24.) / 2.,
        (ui.size.y - h).max(24.) / 2. + 22. * rise,
        w.min(ui.size.x - 24.),
        h.min(ui.size.y - 24.),
    );
    let full = Rect::new(0., 0., ui.size.x, ui.size.y);
    ui.fill(full, rgb(0x020811, 0.84 - 0.44 * rise));
    foil(ui, full, BLUE, 0.027);
    ui.fill_cut(r, 18., rgb(0x477396, 0.86));
    ui.fill_cut(r.inset(1.5), 17., rgb(0x06111e, 1.));
    ui.bevel(r, 18., 0.42);
    ui.gradient_v(r.inset(7.), rgb(0x224260, 0.34), rgb(0x040914, 0.41));
    foil(ui, r.inset(11.), BLUE, 0.014);
    for i in 0..(r.w / 47.) as i32 {
        ui.vline(r.x + 18. + i as f32 * 47., r.y + 14., r.h - 28., rgb(BLUE, 0.028));
    }
    for i in 0..(r.h / 47.) as i32 {
        ui.hline(r.x + 14., r.y + 18. + i as f32 * 47., r.w - 28., rgb(BLUE, 0.028));
    }
    for i in 0..3 {
        let p = Vec2::new(r.x + 28. + i as f32 * 13., r.y + 4.);
        ui.stroke(p, p + Vec2::new(-6., 7.), 5., rgb(BLUE, 0.85 - i as f32 * 0.19));
    }
    ui.hline(r.x + 63., r.y + 7., r.w * 0.3, rgb(BLUE, 0.6));
    ui.hline(r.right() - r.w * 0.3 - 21., r.bottom() - 7., r.w * 0.3, rgb(BLUE, 0.6));
    r.inset(22.)
}
fn button(ui: ~Ui, n: usize, r: Rect, label: @str, on: bool) -> bool {
    ui.button(
        id("sortie", n),
        r,
        label,
        if n == 21 || n == 43 { ButtonKind::Primary } else { ButtonKind::Secondary },
        on,
    )
}
fn prose(ui: ~Ui, r: Rect, s: @str, color: u32) {
    // Wrap using the heavier face, then let the host advance each run.
    // The value returned by label is the exact x coordinate after the text.
    for (j, line) in ui.wrap(type_scale::VALUE, s, r.w).iter().take((r.h / 21.) as usize).enumerate() {
        let mut x = r.x;
        let mut plain = String::new();
        let y = r.y + 10. + 21. * j as f32;
        for word in line.split_inclusive(' ') {
            let key = word.trim().trim_matches(|c: char| !c.is_alphabetic()).to_ascii_lowercase();
            if matches(key.as_str(),
                "barrier" | "exposed" | "static" | "burn" | "burning" | "fuse" | "fuses"
                | "mark" | "marked" | "cut" | "line" | "cadence" | "redline" | "ground"
                | "rod" | "shard" | "shards" | "gravity" | "well" | "wells" | "patch"
                | "patches" | "crit" | "crits" | "critical" | "attack" | "special"
                | "dash" | "drone" | "drone's" | "drag" | "field" | "close" | "pass"
            ) {
                if !plain.is_empty() {
                    x = ui.label(x, y, pen::BODY.tone(color), @plain);
                    plain.clear();
                }
                x = ui.label(x, y, pen::VALUE.tone(GOLD), word);
            } else {
                plain.push_str(word);
            }
        }
        if !plain.is_empty() { ui.label(x, y, pen::BODY.tone(color), @plain); }
    }
}
fn slot(c: usize) -> literal {
    if c >= 135 {
        "Duo"
    } else {
        match c % 15 {
            0 => "Attack",
            1 => "Special",
            2 => "Dash",
            3 => "Drone",
            4..=7 => "Passive",
            14 => "Legendary",
            _ => "Support",
        }
    }
}
extend Deck {
    // Reuse the panel's last dimensions for a short closing frame. No hidden
    // buttons or old choices remain interactive during the collapse.
    update panel(ui: ~Ui, key: i32, w: f32, h: f32) -> Rect {
        if self.panel_id != key {
            self.panel_id = key;
            self.panel_time = ui.time;
            self.panel_size = Vec2::new(w, h);
        }
        let t = if self.reduced_motion { 1. } else { ((ui.time - self.panel_time) * 5.).clamp(0., 1.) };
        let rise = (1. - t).powi(3);
        let r = slide_sheet(ui, w, h, rise);
        if t < 1. {
            let x = r.x + r.w * t;
            ui.hline(r.x, r.y - 14., x - r.x, rgb(BLUE, 1. - t));
            ui.diamond(Vec2::new(x, r.y - 14.), 4., rgb(WHITE, 1. - t));
        }
        r
    }
    update close_panel(ui: ~Ui) {
        if self.panel_id > 0 {
            self.panel_time = ui.time;
            self.panel_id = -1;
        }
        if self.panel_id == -1 {
            let t = ((ui.time - self.panel_time) / 0.16).clamp(0., 1.);
            if t == 1. || self.reduced_motion {
                self.panel_id = 0;
                return;
            }
            let d = self.panel_size.min(ui.size - Vec2::splat(24.))
                * Vec2::new(1. - t * t, (1. - t).powi(3));
            let q = (ui.size - d) * 0.5;
            let r = Rect::new(q.x, q.y, d.x, d.y);
            ui.fill_cut(r, (d.y * 0.4).min(18.), rgb(DARK, 0.66 * (1. - t)));
            for y in [r.y, r.bottom()] {
                ui.hline(r.x, y, r.w, rgb(BLUE, (1. - t) * 0.75));
            }
        }
    }
    update preferences(ui: ~Ui) {
        let r = self.panel(ui, 6, 574., 398.);
        ui.label(r.x, r.y + 23., pen::TITLE, "Flight settings");
        ui.label(r.x, r.y + 62., pen::BODY_DIM, if self.net.is_some() {
            "Online play continues while this menu is open."
        } else {
            "Applies to all flights this session."
        });
        let area = Rect::new(r.x, r.y + 84., r.w, r.h - 151.);
        for n in 0..3 {
            let row = area.grid(1, 3, n, 10.);
            ui.hline(row.x, row.y - 4., row.w, rgb(BLUE, 0.21));
            ui.label(row.x, row.mid_y(), pen::ITEM, ["Combat volume", "Music", "Interface motion"][n]);
            let value = match n {
                0 => format("{}%", (self.fx_gain * 100.).round() as i32),
                1 => if self.music_off { "Off".into() } else { "On".into() },
                _ => if self.reduced_motion { "Reduced".into() } else { "Full".into() },
            };
            let step = ui.stepper(
                id("flight-controls", n),
                Rect::new(row.right() - 214., row.y, 214., row.h),
                @value,
                rgb(BLUE, 1.),
                true,
            );
            if step != 0 {
                match n {
                    0 => {
                        self.fx_gain = ((self.fx_gain * 10.).round() + step as f32).clamp(0., 10.) * 0.1;
                        ui.audio.cue("od_ready", self.fx_gain * 0.8, 0., 1.);
                    }
                    1 => self.music_off = !self.music_off,
                    _ => self.reduced_motion = !self.reduced_motion,
                }
            }
        }
        if button(ui, 94, Rect::new(r.x, r.bottom() - 48., r.w, 48.), "Back", true) {
            self.settings = false;
        }
    }

    update hangar(ui: ~Ui, out: ~Output) -> Result<(), String> {
        let r = self.panel(ui, 1, 1190., 802.);
        let wide = r.w * 0.53;
        let left = Rect::new(r.x, r.y + 88., wide - 28., r.h - 245.);
        let right = Rect::new(r.x + wide, left.y, r.w - wide, left.h);
        let hue = FLAME[self.selected];
        banner(ui, Rect::new(r.x, r.y, r.w, 70.), self.selected * 3);
        ui.label(r.x + 16., r.y + 21., pen::TITLE, "OVERDRIVE");
        ui.label(r.x + 220., r.y + 21., pen::OVERLINE.tone(hue), "FLIGHT DECK");
        wallet(ui, Rect::new(r.right() - 191., r.y, 191., 38.), 14, @format("{} Salvage", self.career.salvage));
        let fleet = self.career.fleet;
        ui.label(
            r.x + 16.,
            r.y + 51.,
            pen::BODY_DIM,
            if fleet == 0 {
                "Practice with any fighter. Your first unlock is free."
            } else {
                "Select an aircraft   ·   Permanent upgrades apply to your fleet."
            },
        );
        for j in 0..3 {
            let area = left.grid(1, 3, j, 10.);
            let hot = self.selected == j;
            let c = FLAME[j];
            let port = Rect::new(area.x + 3., area.y + 3., area.w * 0.34, area.h - 6.);
            ui.fill_cut(area, 12., rgb(if hot { c } else { 0x37526a }, if hot { 0.75 } else { 0.78 }));
            ui.fill_cut(area.inset(2.), 11., rgb(0x08172a, 1.));
            engraving(ui, port.inset(4.), j * 3, hot);
            ui.gradient_h(area.inset(7.), rgb(c, if hot { 0.25 } else { 0.074 }), rgb(c, 0.));
            let d = port.w.min(port.h * 1.18);
            let bay = Rect::new(port.x + (port.w - d) * 0.5, port.mid_y() - d * 0.5, d, d);
            ui.unit_showcase(j, FRAMES[j], bay,
                -0.7 + if self.reduced_motion { 0. } else { 0.34 * (ui.time * 0.58 + j as f32).sin() });
            ui.bevel(area, 12., if hot { 0.8 } else { 0.25 });
            if hot { ui.brackets(area, 14., rgb(c, 1.)); }
            if ui.interact(id("airframe", j), port, true).clicked { self.selected = j; }
            let x = area.x + area.w * 0.37;
            let w = area.right() - x - 12.;
            ui.label(x, area.y + area.h * 0.2, pen::ITEM.tone(if hot { c } else { WHITE }), NAMES[j]);
            ui.label_right(area.right() - 16., area.y + area.h * 0.2, pen::OVERLINE.tone(c),
                ["ARC", "EDICT", "REGENCY"][j]);
            ui.label_fit_left(x, area.y + area.h * 0.41, w, pen::BODY_TEXT, KITS[j]);
            let owned = self.career.unlocked(j);
            let priced = hot && !owned && fleet != 0;
            let btn = Rect::new(x, area.bottom() - area.h * 0.42, w, area.h * 0.34);
            if priced {
                wallet(ui, Rect::new(btn.right() - 76., btn.y, 76., btn.h), 14, @format("{}", self.career.price(j)));
            }
            if button(
                ui,
                j,
                Rect::new(btn.x, btn.y, if priced { w - 81. } else { w }, btn.h),
                if owned {
                    if hot { "Equipped" } else { "Select" }
                } else if !hot {
                    "Inspect"
                } else if fleet == 0 {
                    "Unlock free"
                } else {
                    "Unlock"
                },
                !hot || owned || self.career.salvage >= self.career.price(j),
            ) {
                if hot && !owned {
                    self.profile(j as i64 + 1, 0)?;
                }
                self.selected = j;
            }
            if ui.input.key([Key::Digit1, Key::Digit2, Key::Digit3][j]) {
                self.selected = j;
            }
        }
        for j in 0..6 {
            let area = right.grid(1, 6, j, 5.);
            let n = self.career.ranks[j];
            ui.gradient_h(area, rgb(hue, 0.056), rgb(hue, 0.));
            let stride = area.w * 0.57 / LIMITS[j] as f32;
            for level in 0..LIMITS[j] {
                ui.hline(area.x + stride * level as f32, area.bottom() - 5., stride - 3.,
                    rgb(if level < n { hue } else { 0x385068 }, 0.95));
            }
            let cost = self.career.price(3 + j);
            ui.label_fit_left(
                area.x,
                area.y + area.h * 0.28,
                area.w * 0.65,
                pen::ITEM,
                @format("{}   {}/{}", UPGRADES[j], n, LIMITS[j]),
            );
            if j == 4 {
                wallet(ui, Rect::new(area.x, area.y + area.h * 0.68 - 13., 127., 26.), 9, PERKS[j]);
            } else {
                ui.label_fit_left(area.x, area.y + area.h * 0.68, area.w * 0.65, pen::BODY_DIM, PERKS[j]);
            }
            let btn = Rect::new(area.x + area.w * 0.68, area.y + 6., area.w * 0.32, area.h - 12.);
            if cost > 0 {
                let d = (btn.h - 6.).min(33.);
                wallet(ui, Rect::new(btn.right() - 77., btn.mid_y() - d * 0.5, 77., d), 14, @format("{cost}"));
            }
            if button(
                ui,
                6 + j,
                Rect::new(btn.x, btn.y, if cost == 0 { btn.w } else { btn.w - 82. }, btn.h),
                if cost == 0 { "Max" } else { "+" },
                cost > 0 && self.career.salvage >= cost,
            ) {
                self.profile(4 + j as i64, 0)?;
            }
            ui.hline(area.x, area.bottom(), area.w, rgb(BLUE, 0.14));
        }
        let rail = Rect::new(r.x, r.bottom() - 143., r.w, 62.);
        ui.fill_cut(rail, 9., rgb(0x101f31, 0.98));
        foil(ui, rail.inset(5.), GOLD, 0.062);
        let step = ui.stepper(id("pressure", 0),
            Rect::new(rail.x + 8., rail.y + 9., 215., 44.),
            @format("Pressure   {}/{}", self.pressure, MAX_PRESSURE), rgb(GOLD, 1.), true);
        self.pressure = (self.pressure + step).clamp(0, MAX_PRESSURE);
        let p = self.pressure;
        ui.label_fit_left(rail.x + 242., rail.y + 20., rail.w - 260., pen::VALUE.tone(GOLD),
            @format("Enemy hull  +{}%      Fire rate  +{}%      Damage  +{}%", 20 * p, 12 * p, 10 * p));
        ui.label_fit_left(rail.x + 242., rail.y + 43., rail.w - 260., pen::BODY_TEXT,
            "Raise pressure for larger formations and denser volleys. The host sets it for the squad.");
        let bar = Rect::new(r.x, r.bottom() - 46., r.w, 46.);
        let owned = self.career.unlocked(self.selected);
        if button(ui, 18, bar.grid(4, 1, 0, 10.), "Back", true) || ui.input.key(Key::Escape) {
            out.exit = true;
        }
        if button(ui, 19, bar.grid(4, 1, 1, 10.), "Practice", true) {
            self.solo(true, true)?;
        }
        if button(ui, 20, bar.grid(4, 1, 2, 10.), "Online co-op", owned && !self.preview) {
            self.connect();
        }
        if button(ui, 21, bar.grid(4, 1, 3, 10.), "Launch", owned) || ui.input.key(Key::Enter) {
            self.solo(!owned, !owned)?;
        }
        ui.label_fit_left(r.x, r.bottom() - 65., r.w, pen::CAPTION_WARN, @self.notice);
        Ok(())
    }
    update generator(ui: ~Ui) -> Result<(), String> {
        let w = ui.size.x - 32.;
        let y = ui.size.y - 70.;
        ui.fill(Rect::new(0., y - 32., ui.size.x, 102.), rgb(DARK, 0.98));
        ui.label(
            18.,
            y - 12.,
            pen::CAPTION_ACCENT,
            @format(
                "PREVIEW    /    Seed {}    ·    {} placements    ·    E to fly    ·    No saves",
                self.seed,
                self.objects.iter().filter(|g| g.kind <= 16).count(),
            ),
        );
        let bar = Rect::new(16., y, w, 44.);
        for (k, name) in [
            NAMES[self.selected],
            MISSIONS[self.mission as usize],
            REGIONS[self.map.region as usize],
            @format("Threat {}%", self.threat),
            @format("Pace {}%", self.pace),
            "Reroll",
            "Fly  ·  E",
        ]
        .iter()
        .enumerate()
        {
            if button(ui, 60 + k, bar.grid(7, 1, k, 6.), name, true) {
                match k {
                    0 => self.selected = (self.selected + 1) % 3,
                    1 => self.mission = (self.mission + 1) % 10,
                    2 => self.room = (self.map.region + 1) % 5 * 6,
                    3 => self.threat = if self.threat >= 175 { 50 } else { self.threat + 25 },
                    4 => self.pace = if self.pace >= 175 { 50 } else { self.pace + 25 },
                    5 => self.reroll(),
                    _ => {
                        self.keys |= USE;
                        return Ok(());
                    }
                }
                self.solo(true, true)?;
                self.transition = false;
            }
        }
        Ok(())
    }
    update menu(ui: ~Ui, h: PilotLog) {
        let kind = h.menu - 1;
        let title = REWARDS[kind as usize];
        let r = self.panel(ui, 10 + kind, 1180., 683.);
        let color = reward_color(kind as usize);
        let short = r.h < 520.;
        let top = if short { 58. } else { 93. };
        if kind < 9 {
            let s = kind as usize;
            banner(ui, Rect::new(r.x, r.y, r.w, top), s);
            let center = Vec2::new(r.x + top * 0.5 + 10., r.y + top * 0.47);
            for i in 0..3 {
                let a = ui.time * 0.33 + angles::TAU * i as f32 / 3.;
                ui.arc(center, top * 0.43, a, a + 1.72, 1.7, rgb(color, 0.73));
            }
            ui.unit_showcase(
                0,
                PATRONS[s],
                Rect::new(r.x, r.y - 15., top + 20., top + 20.),
                -0.64 + 0.20 * (ui.time * 0.9).sin(),
            );
            ui.label(
                r.x + top + 32.,
                r.y + top * 0.26,
                pen::OVERLINE.tone(color),
                @format("{}   /   {}", ["ARC", "Edict", "Regency"][s / 3], DOCTRINES[s]),
            );
        }
        let x = if kind < 9 { r.x + top + 32. } else { r.x };
        ui.label(x, r.y + top * 0.66, pen::TITLE, title);
        ui.label_right(
            r.right(),
            r.y + top * 0.28,
            pen::OVERLINE.tone(GOLD),
            match kind {
                10 => "CALIBRATE",
                11 => "REFIT",
                16 => "PROMOTE",
                17 => "MARKET",
                _ => "CHOOSE ONE",
            },
        );
        let money_y = r.y + top * 0.70;
        ui.label_right(r.right() - 158., money_y, pen::BODY_TEXT, NAMES[h.craft as usize]);
        wallet(ui, Rect::new(r.right() - 145., money_y - 14., 145., 28.), 9, @format("{} Credits", h.credits));
        let cards = Rect::new(r.x, r.y + top + 10., r.w, r.h - top - 69.);
        for j in 0..3 {
            let mut a = cards.grid(3, 1, j, 16.);
            if !self.reduced_motion {
                let delay = 0.034 * j as f32;
                let t = ((ui.time - self.panel_time - delay) * 5.).clamp(0., 1.);
                a.y += 19. * (1. - t).powi(3);
            }
            self.offer_card(ui, h, j, a, false);
            if h.calibrating() && h.offers[j] >= 0
                && (ui.input.key([Key::Digit1, Key::Digit2, Key::Digit3][j])
                    || ui.interact(id("fit-kit", j), a, true).clicked)
            {
                self.action = j as i64 + 1;
            }
        }
        let hint = if kind == 10 {
            "Select a card or press 1, 2 or 3 to calibrate it."
        } else if kind == 17 {
            "Fly to a stand and press E to inspect. Press E again to buy."
        } else {
            "Fly to your choice and press E to confirm. Hold Tab for the flight log."
        };
        let reroll = (kind < 9 || kind == 18) && h.rerolls > 0;
        ui.label_fit_left(r.x, r.bottom() - 24., r.w - if reroll { 192. } else { 0. }, pen::BODY_DIM, hint);
        if reroll {
            ui.label_right(r.right(), r.bottom() - 24., pen::BUTTON.tone(GOLD), @format("R    /    Reroll  ·  {}", h.rerolls));
        }
    }
    update offer_preview(ui: ~Ui, h: PilotLog, j: usize) {
        let height = (ui.size.y - 176.).clamp(336., 475.);
        let w = (ui.size.x * 0.30).clamp(282., 376.);
        let id = (h.menu, j, h.offers[j]);
        if self.preview_key != id || ui.time - self.preview_last > ui.dt + 0.025 {
            self.preview_key = id;
            self.preview_start = ui.time;
        }
        self.preview_last = ui.time;
        let progress = ((ui.time - self.preview_start) * 5.).clamp(0., 1.);
        let slide = if self.reduced_motion { 0. } else { 48. * (1. - progress).powi(3) };
        let x = if j == 2 { 12. - slide } else { ui.size.x - 12. - w + slide };
        self.offer_card(ui, h, j, Rect::new(x, (ui.size.y - height) * 0.5, w, height), true);
    }
    query offer_card(ui: ~Ui, h: PilotLog, j: usize, a: Rect, nearby: bool) {
        let kind = h.menu - 1;
        let c = h.offers[j];
        if c < 0 && kind != 17 {
            return;
        }
        let color = reward_color(kind as usize);
        let index = if nearby { 3 } else { 1 + j };
        let hot = nearby || a.contains(ui.cursor);
        let x = a.x + 18.;
        let w = a.w - 36.;
        let mut ok = true;
        let mut label = "Install".to_owned();
        let mut tint = color;
        ui.fill_cut(a, 12., rgb(if hot { 0x142942 } else { 0x0c1928 }, 1.));
        ui.bevel(a, 12., 0.56);
        foil(ui, a.inset(6.), color, 0.024);
        if kind == 17 {
            let n = [13, 10, 18][j];
            let cost = PRICES[j];
            ui.unit_showcase(
                index,
                ["aster_t1_engineer", "aster_t3_sniper", "regency_t2_gravity_bomber"][j],
                Rect::new(x + w * 0.5 - a.h * 0.20, a.y + 12., a.h * 0.40, a.h * 0.40),
                ui.time * 0.22,
            );
            ui.label_fit_left(x, a.mid_y() + 14., w, pen::ITEM, REWARDS[n]);
            prose(
                ui,
                Rect::new(x, a.mid_y() + 40., w, 64.),
                [
                    "Recover 35 hull.",
                    "Level up one installed boon.",
                    "Choose a boon from any sponsor.",
                ][j],
                WHITE,
            );
            ok = h.shop & (2 << j) == 0 && h.credits >= cost;
            wallet(ui, Rect::new(x, a.bottom() - 103., w, 32.), 9, @format("{} Credits", cost));
            label = if h.shop & (2 << j) != 0 {
                "Sold".into()
            } else if ok {
                "Buy".into()
            } else {
                "Insufficient Credits".into()
            };
        } else if kind == 11 {
            ui.unit_showcase(
                index,
                FRAMES[h.craft as usize],
                Rect::new(x + w * 0.5 - a.h * 0.20, a.y + 12., a.h * 0.40, a.h * 0.40),
                ui.time * 0.22 + j as f32 * 2.,
            );
            prose(
                ui,
                Rect::new(x, a.mid_y() + 12., w, 100.),
                FITS[h.craft as usize][c as usize],
                WHITE,
            );
        } else {
            let k = c as usize;
            let card = @CARDS[k];
            let [s, t] = card.owners;
            tint = PAINT[s];
            let grade = (h.level(k) >> 4) as usize;
            let art = (a.h - 300.).clamp(48., 166.);
            insignia(ui, Rect::new(a.x + 1., a.y + 2., a.w - 2., art), k, hot, index);
            let y = a.y + art + 24.;
            let giver = if s == t {
                SPONSORS[s].to_owned()
            } else {
                format("{} + {}", SPONSORS[s], SPONSORS[t])
            };
            ui.label_fit_left(
                x,
                y,
                w - 82.,
                pen::CAPTION.tone(tint),
                @format("{giver}   /   {}", slot(k)),
            );
            ui.label_right(a.right() - 18., y, pen::CAPTION.tone(INK[grade]), GRADES[grade]);
            let edge = a.y + art + 2.;
            ui.hline(a.x + 2., edge, a.w - 4., rgb(tint, 0.38));
            for rank in 0..=grade {
                ui.diamond(
                    Vec2::new(a.right() - 22. - rank as f32 * 13., edge),
                    5.,
                    rgb(INK[grade], 1.),
                );
            }
            ui.gradient_h(Rect::new(x - 8., y + 17., w + 16., 40.), rgb(tint, 0.069), rgb(tint, 0.));

            ui.label_fit_left(x, y + 36., w, pen::TITLE, card.name);
            let line = a.bottom() - 128.;
            if kind == 10 || kind == 16 {
                let bounds = Rect::new(x - 5., line, w + 10., 62.);
                upgrade(ui, bounds, h, k, kind == 16);
                label = if kind == 10 { "Level up".into() } else { "Promote".into() };
                let base = format("Base  /  {}", card.text);
                prose(ui, Rect::new(x, y + 65., w, line - y - 65.), @base, WHITE);
            } else {
                let (note, detail) = route_note(h, k);
                let show = !detail.is_empty() && line > y + 125.;
                let end = if show { line } else { a.bottom() - 64. };
                prose(ui, Rect::new(x, y + 65., w, end - y - 65.), card.text, WHITE);
                if show {
                    ui.hline(x, line, w, rgb(tint, 0.27));
                    ui.label(
                        x,
                        line + 16.,
                        pen::CAPTION.tone(tint),
                        @note,
                    );
                    ui.label_fit_left(x, line + 38., w, pen::BODY_TEXT, @detail);
                }
            }
        }
        ui.hline(a.x + 11., a.y, a.w - 22., rgb(tint, 0.9));
        for side in [a.x + 1., a.right() - 1.] {
            ui.vline(side, a.y + 10., a.h - 21., rgb(tint, if hot { 0.82 } else { 0.19 }));
        }
        if hot {
            ui.brackets(a, 18., rgb(tint, 1.));
        }
        if !nearby && kind == 10 {
            label = format("{}   /   {label}", j + 1);
        } else if !nearby {
            label = format("{}   /   {label}", ["Left", "Centre", "Right"][j]);
        } else if ok {
            label = format("E   /   {label}");
        }
        let btn = Rect::new(x - 2., a.bottom() - 56., w + 4., 42.);
        ui.fill_cut(
            btn,
            6.,
            rgb(
                tint,
                if !ok {
                    0.05
                } else if hot {
                    1.
                } else {
                    0.16
                },
            ),
        );
        ui.bevel(btn, 6., 0.52);
        if hot {
            foil(ui, btn.inset(4.), DARK, 0.23);
        }
        if kind == 10 || kind == 16 {
            reward_seal(ui, Vec2::new(btn.x + 24., btn.mid_y()), 14., kind as usize, if hot { DARK } else { IMPROVED });
        }
        ui.label_fit(
            btn.x + btn.w * 0.5,
            btn.mid_y(),
            btn.w - 12.,
            pen::BUTTON.tone(if !ok {
                0x7a8b97
            } else if hot {
                DARK
            } else {
                tint
            }),
            @label,
        );
    }
    update inspect(ui: ~Ui) {
        let h = self.pilots[self.local];
        let r = self.panel(ui, 2, 1220., 800.);
        let s = self.tree;
        let own = (0..171).filter(|@k| h.has(k)).count();
        banner(ui, Rect::new(r.x, r.y, r.w, 46.), s);
        crest(ui, s, Vec2::new(r.x + 25., r.y + 21.), 43., 1.);
        ui.label(r.x + 59., r.y + 21., pen::TITLE, "Flight log");
        let tabs = Rect::new(r.x + 215., r.y + 2., (r.w - 535.).clamp(240., 342.), 38.);
        for n in 0..2 {
            let rect = tabs.grid(2, 1, n, 7.);
            let active = self.overview == (n == 0);
            ui.fill_cut(rect, 7., rgb(BLUE, if active { 0.22 } else { 0.054 }));
            ui.label_fit(rect.x + rect.w * 0.5, rect.mid_y(), rect.w - 8.,
                pen::VALUE.tone(if active { BLUE } else { WHITE }), ["Stats & route", "Boon collection"][n]);
            if ui.interact(id("flight-log", n), rect, true).clicked
                || ui.input.key([Key::Digit1, Key::Digit2][n])
            {
                self.overview = n == 0;
            }
        }
        ui.label_right(r.right() - 157., r.y + 21., pen::OVERLINE.tone(GOLD), @format("{own} INSTALLED"));
        wallet(ui, Rect::new(r.right() - 142., r.y + 4., 142., 33.), 9, @format("{} Credits", h.credits));
        if self.overview {
            self.summary(ui, Rect::new(r.x, r.y + 57., r.w, r.h - 57.), h);
            return;
        }
        let slots = Rect::new(r.x, r.y + 52., r.w, 48.);
        for n in 0..4 {
            let rect = slots.grid(4, 1, n, 8.);
            let core = h.core(n);
            let tint = core.map_or(0x7792a7, |k| PAINT[k / 15]);
            ui.fill_cut(rect, 6., rgb(0x091424, 0.95));
            ui.gradient_h(
                rect.inset(2.),
                rgb(tint, if core.is_some() { 0.16 } else { 0.056 }),
                rgb(tint, 0.01),
            );
            ui.bevel(rect, 6., 0.48);
            if let Some(c) = core {
                boon_art::sigil::draw(
                    ui,
                    Vec2::new(rect.right() - 27., rect.mid_y()),
                    18.,
                    icon(c),
                    tint,
                    ui.time,
                );
            }
            ui.vline(rect.x + 2., rect.y + 5., rect.h - 10., rgb(tint, 0.85));
            ui.label(
                rect.x + 12.,
                rect.y + 13.,
                pen::MICRO.tone(tint),
                ["ATTACK", "SPECIAL", "DASH", "DRONE"][n],
            );
            ui.label_fit_left(
                rect.x + 12.,
                rect.y + 33.,
                rect.w - 53.,
                pen::VALUE,
                core.map_or("Empty", |k| CARDS[k].name),
            );
            if let Some(c) = core {
                if ui.interact(id("inspect-slot", n), rect, true).clicked {
                    self.tree = c / 15;
                    self.detail = c;
                }
            }
        }
        let tabs = Rect::new(r.x, r.y + 117., r.w, 38.);
        for k in 0..9 {
            let rect = tabs.grid(9, 1, k, 4.);
            let hot = rect.contains(ui.cursor);
            let active = k == s;
            ui.fill_cut(rect, 6., rgb(0x081323, 0.87));
            ui.hline(rect.x + 6., rect.y, rect.w - 12., rgb(PAINT[k], 0.48));
            if active || hot {
                ui.fill_cut(rect, 5., rgb(PAINT[k], if active { 0.23 } else { 0.11 }));
                ui.hline(rect.x, rect.bottom() - 1., rect.w, rgb(PAINT[k], 1.));
            }
            if active {
                foil(ui, rect.inset(4.), PAINT[k], 0.14);
            }
            ui.label_fit(
                rect.x + rect.w * 0.5,
                rect.mid_y(),
                rect.w - 8.,
                pen::BUTTON.tone(if active || hot { PAINT[k] } else { 0xb1c6d5 }),
                SPONSORS[k],
            );
            if ui.interact(id("inspect-patron", k), rect, true).clicked {
                self.tree = k;
                self.detail = k * 15;
            }
        }
        let grid = Rect::new(r.x, r.y + 176., r.w * 0.625, r.h - 213.);
        let unit = grid.h / 11.;
        for (j, (section, start, count, cols)) in [
            ("Core slots", 0, 4, 4),
            ("Passives", 4, 4, 4),
            ("Supports", 8, 6, 3),
            ("Legendary", 14, 1, 1),
            ("Duos", 15, 8, 4),
        ]
        .into_iter()
        .enumerate()
        {
            let y = grid.y + [0., 1.8, 3.6, 6.4, 8.2][j] * unit;
            ui.label(grid.x, y + unit * 0.25, pen::CAPTION.tone(PAINT[s]), section);
            ui.hline(grid.x + 110., y + unit * 0.25, grid.w - 110., rgb(PAINT[s], 0.20));
            let rows = if count > cols { 2 } else { 1 };
            let boxarea = Rect::new(grid.x, y + 0.59 * unit, grid.w, unit * rows as f32);
            for (n, c) in
                (0..171).filter(|@k| CARDS[k].owners.contains(@s)).skip(start).take(count).enumerate()
            {
                let a = boxarea.grid(cols, rows, n, 5.);
                let owned = h.has(c);
                let ready = h.eligible(c);
                let tint = if owned {
                    GOLD
                } else if ready {
                    PAINT[s]
                } else {
                    0x91a7bb
                };
                let hot = a.contains(ui.cursor) || self.detail == c;
                let edge = if owned { GOLD } else { PAINT[s] };
                ui.fill_cut(a, 7., rgb(0x071421, 0.97));
                ui.gradient_h(
                    a.inset(2.),
                    rgb(
                        tint,
                        if hot {
                            0.19
                        } else if owned {
                            0.15
                        } else if ready {
                            0.09
                        } else {
                            0.031
                        },
                    ),
                    rgb(tint, 0.009),
                );
                ui.bevel(a, 7., if hot { 0.68 } else { 0.27 });
                if hot {
                    ui.brackets(a, 10., rgb(edge, 1.));
                }
                if j == 3 {
                    foil(ui, a.inset(3.), GOLD, 0.12);
                }
                let center = Vec2::new(a.x + 19., a.mid_y());
                if owned {
                    ui.diamond(center, 8., rgb(GOLD, 1.));
                    ui.diamond(center, 3., rgb(DARK, 1.));
                    ui.hline(a.x + 9., a.bottom() - 2., a.w - 18., rgb(GOLD, 0.93));
                } else if ready {
                    ring(ui, center, 5.6, tint, 0.98);
                    ui.dot(center, 2., rgb(tint, 0.73));
                } else {
                    ui.arc(center - Vec2::Y, 4., angles::PI, angles::TAU, 1.6, rgb(tint, 0.78));
                    ui.fill_cut(Rect::new(center.x - 6., center.y - 1., 12., 8.), 2., rgb(tint, 0.84));
                    ui.dot(center + Vec2::Y * 2., 1.6, rgb(DARK, 0.99));
                }
                if ready {
                    ui.vline(a.x + 1., a.y + 4., a.h - 8., rgb(tint, 1.));
                }
                if j == 4 {
                    let [a0, b0] = CARDS[c].owners;
                    let partner = if s == a0 { b0 } else { a0 };
                    ui.vline(a.right() - 5., a.y + 9., a.h - 18., rgb(PAINT[partner], 0.85));
                }
                ui.label_fit_left(
                    a.x + 35.,
                    a.mid_y(),
                    a.w - 45.,
                    pen::BODY.tone(if hot { WHITE } else { tint }),
                    CARDS[c].name,
                );
                if a.contains(ui.cursor) || ui.interact(id("read-card", c), a, true).clicked {
                    self.detail = c;
                }
            }
        }
        let k = self.detail;
        let card = @CARDS[k];
        let x = grid.right() + 26.;
        let w = r.right() - x;
        let tint = PAINT[s];
        let level = h.level(k);
        let art = (grid.h * 0.31).min(158.);
        let detail = Rect::new(x - 10., grid.y - 4., w + 17., grid.h + 6.);
        ui.fill_cut(detail, 11., rgb(0x071424, 0.96));
        ui.bevel(detail, 11., 0.52);
        ui.gradient_v(detail.inset(5.), rgb(tint, 0.061), rgb(tint, 0.));
        insignia(ui, Rect::new(x, grid.y, w, art), k, true, 0);
        let y = grid.y + art + 26.;
        let [a, b] = card.owners;
        let owner =
            if a == b { SPONSORS[a].into() } else { format("{}  +  {}", SPONSORS[a], SPONSORS[b]) };
        ui.label_fit_left(x, y, w, pen::OVERLINE.tone(tint), @format("{owner}   /   {}", slot(k)));
        ui.label_fit_left(x, y + 37., w, pen::TITLE, card.name);
        let state = if h.has(k) {
            format("Installed    ·    {}    /    Level {}", GRADES[(level >> 4) as usize], level & 15)
        } else if let Some(c) = h.occupant(k) {
            format("{} slot filled   ·   {}", slot(k), CARDS[c].name)
        } else if h.eligible(k) {
            "Available now   /   Can appear in offers".into()
        } else {
            "Locked   /   Prerequisites needed".into()
        };
        ui.label_fit_left(x, y + 72., w, pen::VALUE.tone(if h.has(k) { GOLD } else { tint }), @state);
        if !h.has(k) && !h.eligible(k) && h.occupant(k).is_none() {
            // List only the unsatisfied groups. Every group needs one card.
            let missing = card.groups.iter().filter(|g| {
                g[0] != 255 && g.iter().all(|@v| v == 255 || !h.has(v as usize))
            }).map(|g| {
                g.iter().filter(|v| **v != 255).map(|v| CARDS[*v as usize].name)
                    .collect::<List<_>>().join(" or ")
            }).collect::<List<_>>().join("   +   ");
            prose(ui, Rect::new(x, y + 91., w, 84.), @missing, GOLD);
        } else if h.has(k) && tunable(k) && h.boost(k) > 0 {
            let (name, value) = effect_value(k, h.boost(k));
            ui.label_fit_left(x, y + 96., w, pen::VALUE.tone(IMPROVED), @format("{name}    {value}"));
            prose(ui, Rect::new(x, y + 111., w, 63.), @format("Base  /  {}", card.text), WHITE);
        } else {
            prose(ui, Rect::new(x, y + 98., w, 84.), card.text, WHITE);
        }
        let end = grid.bottom() - y;
        if end > 187. {
            ui.hline(x, y + 175., w, rgb(tint, 0.22));
            if !h.has(k) && !h.eligible(k) && h.occupant(k).is_none() {
                ui.label(x, y + 196., pen::CAPTION.tone(GOLD), "Effect");
                prose(ui, Rect::new(x, y + 218., w, (end - 218.).max(0.)), card.text, WHITE);
            } else if !card.gate.is_empty() {
                ui.label(x, y + 196., pen::CAPTION.tone(GOLD), "Requires");
                prose(ui, Rect::new(x, y + 218., w, (end - 218.).max(0.)), card.gate, WHITE);
            } else {
                let goals = (0..171)
                    .filter(|@c| !h.has(c) && CARDS[c].groups.iter().any(|g| g.contains(@(k as u8))))
                    .map(|c| CARDS[c].name)
                    .collect::<List<_>>();
                if !goals.is_empty() {
                    ui.label(x, y + 196., pen::CAPTION.tone(GOLD), "Contributes to");
                    prose(
                        ui,
                        Rect::new(x, y + 218., w, (end - 218.).max(0.)),
                        @goals.join("   ·   "),
                        WHITE,
                    );
                }
            }
        }
        ui.label(
            r.x,
            r.bottom() - 10.,
            pen::CAPTION_DIM,
            "Gold   /   Installed          Ring   /   Eligible          Padlock   /   Requires more boons",
        );
        let mods = (0..3)
            .filter(|@n| h.fitted(n))
            .map(|n| FITS[h.craft as usize][n as usize].split('·').next().unwrap().trim())
            .collect::<List<_>>();
        ui.label_fit_left(
            x,
            r.bottom() - 10.,
            w,
            pen::CAPTION_TEXT,
            @format("{}     {}", NAMES[h.craft as usize], mods.join("  ·  ")),
        );
    }
    update report(ui: ~Ui) -> Result<(), String> {
        let done = matches(self.map.phase, VICTORY | DEFEAT);
        if self.settings && !done {
            self.preferences(ui);
            return Ok(());
        }
        let r = self.panel(ui, if done { 4 } else { 3 }, 604., if done { 290. } else { 394. });
        let h = self.pilots[self.local];
        ui.label(
            r.x,
            r.y + 22.,
            pen::TITLE,
            if self.map.phase == VICTORY {
                "Skyline secured"
            } else if done {
                "Squad down"
            } else if self.net.is_some() {
                "Flight menu · live"
            } else {
                "Paused"
            },
        );
        ui.label(r.x, r.y + 77., pen::ITEM, @format("Room {}", self.map.room + 1));
        wallet(ui, Rect::new(r.x + 115., r.y + 60., 159., 34.), 9, @format("{} Credits", h.credits));
        wallet(ui, Rect::new(r.x + 285., r.y + 60., r.w - 285., 34.), 14, @format(
            "+{} Salvage   /   {}", h.earned, if self.practice { "Practice" } else { "Banked" }
        ));
        if !done && button(ui, 93, Rect::new(r.x, r.y + 187., r.w, 48.), "Settings", true) {
            self.settings = true;
        }
        if !done && button(ui, 91, Rect::new(r.x, r.y + 120., r.w, 48.), "Resume", true) {
            self.paused = false;
        }
        if button(
            ui,
            92,
            Rect::new(r.x, r.bottom() - 62., r.w, 48.),
            if self.editor { "Edit encounter" } else { "Return to hangar" },
            true,
        ) {
            self.back();
            if self.editor {
                self.solo(true, true)?;
            }
        }
        Ok(())
    }
}
