fn sheet(ui: ~Ui, w: f32, h: f32) -> Rect {
    let r = Rect::new(
        (ui.size.x - w).max(24.) / 2.,
        (ui.size.y - h).max(24.) / 2.,
        w.min(ui.size.x - 24.),
        h.min(ui.size.y - 24.),
    );
    let full = Rect::new(0., 0., ui.size.x, ui.size.y);
    ui.fill(full, rgb(0x020811, 0.84));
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
    for (j, line) in ui.wrap(type_scale::BODY, s, r.w).iter().take((r.h / 21.) as usize).enumerate() {
        ui.label(r.x, r.y + 10. + 21. * j as f32, pen::BODY.tone(color), line);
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
    update hangar(ui: ~Ui, out: ~Output) -> Result<(), String> {
        let r = sheet(ui, 1120., 740.);
        let wide = r.w * 0.52;
        let left = Rect::new(r.x, r.y + 78., wide - 28., r.h - 165.);
        let right = Rect::new(r.x + wide, left.y, r.w - wide, left.h);
        ui.label(r.x, r.y + 19., pen::TITLE, "OVERDRIVE   /   02");
        ui.label_right(
            r.right(),
            r.y + 19.,
            pen::VALUE.tone(GOLD),
            @format("{}  SALVAGE", self.career.salvage),
        );
        let fleet = self.career.fleet;
        ui.label(
            r.x,
            r.y + 52.,
            pen::BODY_DIM,
            if fleet == 0 {
                "Practice with any fighter. Your first unlock is free."
            } else {
                "Flight deck    /    Permanent upgrades carry across your fleet."
            },
        );
        for j in 0..3 {
            let area = left.grid(1, 3, j, 10.);
            let hot = self.selected == j;
            ui.fill_cut(area, 9., rgb(if hot { 0x19445b } else { 0x0e2539 }, 0.96));
            ui.unit_showcase(
                j,
                FRAMES[j],
                Rect::new(area.x, area.y, area.w * 0.36, area.h),
                ui.time * 0.28,
            );
            let x = area.x + area.w * 0.37;
            let w = area.right() - x - 12.;
            ui.label(x, area.y + area.h * 0.2, pen::ITEM.tone(if hot { BLUE } else { WHITE }), NAMES[j]);
            ui.label_fit_left(x, area.y + area.h * 0.41, w, pen::BODY_TEXT, KITS[j]);
            let owned = self.career.unlocked(j);
            if button(
                ui,
                j,
                Rect::new(x, area.bottom() - area.h * 0.42, w, area.h * 0.34),
                if owned {
                    "Select"
                } else if !hot {
                    "Inspect"
                } else if fleet == 0 {
                    "Unlock free"
                } else {
                    "Unlock  ·  60"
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
            let cost = self.career.price(3 + j);
            ui.label_fit_left(
                area.x,
                area.y + area.h * 0.28,
                area.w * 0.65,
                pen::ITEM,
                @format("{}   {}/{}", UPGRADES[j], n, LIMITS[j]),
            );
            ui.label_fit_left(area.x, area.y + area.h * 0.68, area.w * 0.65, pen::BODY_DIM, PERKS[j]);
            if button(
                ui,
                6 + j,
                Rect::new(area.x + area.w * 0.68, area.y + 6., area.w * 0.32, area.h - 12.),
                @if cost == 0 { "Max".into() } else { format("+   {cost}") },
                cost > 0 && self.career.salvage >= cost,
            ) {
                self.profile(4 + j as i64, 0)?;
            }
            ui.hline(area.x, area.bottom(), area.w, rgb(BLUE, 0.14));
        }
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
                    2 => self.room = [0, 8, 15, 23][(self.map.region as usize + 1) % 4],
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
        let r = sheet(ui, 1180., 683.);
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
                17 => "DOCK",
                _ => "CHOOSE ONE",
            },
        );
        ui.label_right(
            r.right(),
            r.y + top * 0.64,
            pen::BODY_TEXT,
            @format("{}   ·   {} Credits", NAMES[h.craft as usize], h.credits),
        );
        let cards = Rect::new(r.x, r.y + top + 10., r.w, r.h - top - 69.);
        for j in 0..3 {
            let c = h.offers[j];
            if c < 0 && kind != 17 {
                continue;
            }
            let a = cards.grid(3, 1, j, 16.);
            let hot = a.contains(ui.cursor);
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
                    j,
                    ["aster_t1_engineer", "aster_t3_sniper", "regency_t2_gravity_bomber"][j],
                    Rect::new(x, a.y + 12., w, a.h * 0.45),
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
                label = if h.shop & (2 << j) != 0 { "Sold".into() } else { format("Buy   ·   {cost}") };
            } else if kind == 11 {
                ui.unit_showcase(
                    j,
                    FRAMES[h.craft as usize],
                    Rect::new(x, a.y + 12., w, a.h * 0.45),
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
                let art = (a.h - 268.).clamp(54., 166.);
                insignia(ui, Rect::new(a.x + 1., a.y + 2., a.w - 2., art), k, hot);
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
                prose(ui, Rect::new(x, y + 65., w, 84.), card.text, WHITE);
                let (mut note, mut detail) = route_note(h, k);
                if let Some(old) = h.replaceable(k).filter(|@v| v != k) {
                    if note != "Closes" {
                        note = "Replaces".into();
                        detail = CARDS[old].name.into();
                    }
                    label = format("Swap out {}", CARDS[old].name);
                }
                if kind == 10 || kind == 16 {
                    note = "Installed".into();
                    detail = format("{}    ·    Level {}", GRADES[grade], h.level(k) & 15);
                    label = if kind == 10 {
                        format("Level {}   →   {}", h.level(k) & 15, (h.level(k) & 15) + 1)
                    } else {
                        format("Promote to {}", GRADES[grade + 1])
                    };
                }
                let line = a.bottom() - 124.;
                if !detail.is_empty() && line > y + 104. {
                    ui.hline(x, line, w, rgb(tint, 0.27));
                    ui.label(
                        x,
                        line + 16.,
                        pen::CAPTION.tone(if note == "Closes" { GOLD } else { tint }),
                        @note,
                    );
                    ui.label_fit_left(x, line + 38., w, pen::BODY_TEXT, @detail);
                }
            }
            ui.hline(a.x + 11., a.y, a.w - 22., rgb(tint, 0.9));
            for side in [a.x + 1., a.right() - 1.] {
                ui.vline(side, a.y + 10., a.h - 21., rgb(tint, if hot { 0.82 } else { 0.19 }));
            }
            if hot {
                ui.brackets(a, 18., rgb(tint, 1.));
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
            if ui.interact(id("take-boon", j), a, ok).clicked && ok {
                self.action = j as i64 + 1;
            }
        }
        if kind == 17 || ((kind < 9 || kind == 18) && h.rerolls > 0) {
            if button(
                ui,
                83,
                Rect::new(r.right() - 230., r.bottom() - 44., 230., 44.),
                @if kind == 17 { "Leave shop".into() } else { format("Reroll   ·   {}", h.rerolls) },
                true,
            ) {
                self.action = 4;
            }
        }
        ui.label_fit_left(
            r.x,
            r.bottom() - 24.,
            r.w - 240.,
            pen::BODY_DIM,
            "Hold Tab   /   Flight log and unlock paths",
        );
    }
    update inspect(ui: ~Ui) {
        let h = self.pilots[self.local];
        let r = sheet(ui, 1220., 800.);
        let s = self.tree;
        let own = (0..171).filter(|@k| h.has(k)).count();
        banner(ui, Rect::new(r.x, r.y, r.w, 46.), s);
        crest(ui, s, Vec2::new(r.x + 25., r.y + 21.), 43., 1.);
        ui.label(r.x + 59., r.y + 21., pen::TITLE, "Flight log");
        ui.label(r.x + 217., r.y + 21., pen::OVERLINE.tone(PAINT[s]), "BOON COLLECTION");
        ui.label_right(
            r.right(),
            r.y + 19.,
            pen::OVERLINE.tone(GOLD),
            @format("{own} INSTALLED    /    {} CREDITS", h.credits),
        );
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
        insignia(ui, Rect::new(x, grid.y, w, art), k, true);
        let y = grid.y + art + 26.;
        let [a, b] = card.owners;
        let owner =
            if a == b { SPONSORS[a].into() } else { format("{}  +  {}", SPONSORS[a], SPONSORS[b]) };
        ui.label_fit_left(x, y, w, pen::OVERLINE.tone(tint), @format("{owner}   /   {}", slot(k)));
        ui.label_fit_left(x, y + 37., w, pen::TITLE, card.name);
        let state = if h.has(k) {
            format("Installed    ·    {}    /    Level {}", GRADES[(level >> 4) as usize], level & 15)
        } else if h.eligible(k) {
            "Eligible for offers".into()
        } else {
            "Locked".into()
        };
        ui.label(x, y + 72., pen::VALUE.tone(if h.has(k) { GOLD } else { tint }), @state);
        prose(ui, Rect::new(x, y + 98., w, 84.), card.text, WHITE);
        let end = grid.bottom() - y;
        if end > 187. {
            ui.hline(x, y + 175., w, rgb(tint, 0.22));
            if !card.gate.is_empty() {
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
        let r = sheet(ui, 600., 340.);
        let done = matches(self.map.phase, VICTORY | DEFEAT);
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
        ui.label(
            r.x,
            r.y + 78.,
            pen::ITEM,
            @format(
                "Room {}     /     {} Salvage {}",
                self.map.room + 1,
                h.earned,
                if self.practice { "· practice" } else { "banked" },
            ),
        );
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
