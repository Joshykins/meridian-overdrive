fn sheet(ui: ~Ui, w: f32, h: f32) -> Rect {
    let r = Rect::new(
        (ui.size.x - w).max(24.) / 2.,
        (ui.size.y - h).max(24.) / 2.,
        w.min(ui.size.x - 24.),
        h.min(ui.size.y - 24.),
    );
    ui.fill(Rect::new(0., 0., ui.size.x, ui.size.y), rgb(0x020811, 0.72));
    ui.fill_cut(r, 14., rgb(DARK, 0.98));
    ui.hline(r.x + 14., r.y, r.w - 28., rgb(BLUE, 0.8));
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
fn paths(h: PilotLog, c: usize) -> String {
    let mut next = h;
    next.install(c);
    let mut links = List::new();
    for k in 0..171 {
        if next.eligible(k) && !h.eligible(k) {
            links.push(CARDS[k].name);
        }
    }
    if links.is_empty() {
        for k in 0..171 {
            if !next.has(k) && CARDS[k].groups.iter().any(|g| g.contains(@(c as u8))) {
                links.push(CARDS[k].name);
            }
        }
    }
    links.join("  ·  ")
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
                self.objects.iter().filter(|g|g.kind<=16).count(),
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
        let r = sheet(ui, 1100., 520.);
        ui.label(r.x, r.y + 18., pen::TITLE, REWARDS[kind as usize]);
        ui.label_right(r.right(), r.y + 18., pen::VALUE.tone(GOLD), @format("{} Credits", h.credits));
        let cards = Rect::new(r.x, r.y + 65., r.w, r.h - 135.);
        for j in 0..3 {
            let a = cards.grid(3, 1, j, 12.);
            let c = h.offers[j];
            let mut ok = true;
            let mut label = "Take".to_owned();
            if kind == 17 {
                let n = [13, 10, 18][j];
                let cost = PRICES[j];
                ui.label(a.x + 14., a.y + 38., pen::ITEM, REWARDS[n]);
                ok = h.shop & (2 << j) == 0 && h.credits >= cost;
                label = if h.shop & (2 << j) != 0 { "Sold".into() } else { format("Buy   ·   {cost}") };
            } else if c < 0 {
                continue;
            } else if kind == 11 {
                prose(ui, a.inset(16.), FITS[h.craft as usize][c as usize], WHITE);
            } else {
                let k = c as usize;
                let card = @CARDS[k];
                let tint = PAINT[card.owners[0]];
                let x = a.x + 13.;
                let w = a.w - 26.;
                ui.fill_cut(a, 12., rgb(tint, if a.contains(ui.cursor) { 0.18 } else { 0.08 }));
                ui.label_fit_left(
                    x,
                    a.y + 24.,
                    w,
                    pen::OVERLINE.tone(tint),
                    @format("{}   /   {}", SPONSORS[card.owners[0]], slot(k)),
                );
                ui.label_fit_left(x, a.y + 58., w, pen::ITEM, card.name);
                prose(ui, Rect::new(x, a.y + 85., w, 108.), card.text, WHITE);
                let mut note = if h.has(k) {
                    let v = h.level(k);
                    format("{}   ·   Level {}", GRADES[(v >> 4) as usize], v & 15)
                } else {
                    let links = paths(h, k);
                    if links.is_empty() {
                        card.gate.into()
                    } else {
                        format("Paths   {links}")
                    }
                };
                if let Some(old) = h.replaceable(k).filter(|@v| v != k) {
                    let mut after = h;
                    after.install(k);
                    let lost = (0..171)
                        .filter(|@v| h.eligible(v) && !after.eligible(v) && v != k)
                        .map(|v| CARDS[v].name)
                        .collect::<List<_>>();
                    note = if lost.is_empty() {
                        format("Lose   {}", CARDS[old].text)
                    } else {
                        format("Closes   {}", lost.join(", "))
                    };
                    label = format("Swap out {}", CARDS[old].name);
                }
                prose(ui, Rect::new(x, a.y + 192., w, (a.h - 248.).max(21.)), @note, tint);
                if kind == 10 {
                    label = format("Level {}   →   {}", h.level(k) & 15, (h.level(k) & 15) + 1);
                }
                if kind == 16 {
                    label = format("Promote to {}", GRADES[(h.level(k) >> 4) as usize + 1]);
                }
            }
            if button(ui, 80 + j, Rect::new(a.x + 8., a.bottom() - 51., a.w - 16., 43.), @label, ok) {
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
            r.bottom() - 22.,
            r.w - 246.,
            pen::BODY_DIM,
            "Hold Tab to inspect the sponsor trees",
        );
    }
    update inspect(ui: ~Ui) {
        let h = self.pilots[self.local];
        let r = sheet(ui, 1150., 730.);
        ui.label(r.x, r.y + 20., pen::TITLE, "Flight log");
        let cores = (0..4)
            .map(|n| h.core(n).map_or(["Attack", "Special", "Dash", "Drone"][n], |c| CARDS[c].name))
            .collect::<List<_>>();
        let mods = (0..3)
            .filter(|@n| h.fitted(n))
            .map(|n| FITS[h.craft as usize][n as usize])
            .collect::<List<_>>();
        ui.label_fit_left(
            r.x,
            r.y + 46.,
            r.w,
            pen::CAPTION_TEXT,
            @format("{}     /     {}", cores.join("   ·   "), mods.join("    ")),
        );
        ui.label_right(
            r.right(),
            r.y + 20.,
            pen::VALUE.tone(GOLD),
            @format("{} Credits     +{} Salvage", h.credits, h.earned),
        );
        let tabs = Rect::new(r.x, r.y + 65., r.w, 40.);
        for k in 0..9 {
            if button(ui, 100 + k, tabs.grid(9, 1, k, 4.), SPONSORS[k], true) {
                self.tree = k;
                self.detail = k * 15;
            }
        }
        let s = self.tree;
        let grid = Rect::new(r.x, r.y + 126., r.w * 0.63, r.h - 140.);
        for (n, k) in (0..171).filter(|@k| CARDS[k].owners.contains(@s)).enumerate() {
            let a = grid.grid(3, 8, n, 5.);
            let tint = if h.has(k) {
                GOLD
            } else if h.eligible(k) {
                BLUE
            } else {
                0x7691a6
            };
            ui.fill_cut(a, 6., rgb(tint, 0.09));
            ui.label_fit(a.x + a.w / 2., a.mid_y(), a.w - 10., pen::BODY.tone(tint), CARDS[k].name);
            if a.contains(ui.cursor) || ui.interact(id("read-card", k), a, true).clicked {
                self.detail = k;
            }
        }
        let c = self.detail;
        let card = @CARDS[c];
        let x = grid.right() + 22.;
        let w = r.right() - x;
        ui.label_fit_left(x, grid.y + 25., w, pen::ITEM.tone(GOLD), card.name);
        let level = h.level(c);
        ui.label_fit_left(
            x,
            grid.y + 54.,
            w,
            pen::CAPTION_ACCENT,
            @format("{}   /   {}   L{}", slot(c), GRADES[(level >> 4) as usize], level & 15),
        );
        prose(ui, Rect::new(x, grid.y + 86., w, 120.), card.text, WHITE);
        prose(ui, Rect::new(x, grid.y + 218., w, 128.), card.gate, BLUE);
        prose(
            ui,
            Rect::new(x, grid.y + 350., w, 100.),
            "Gold   ·   installed\nBlue   ·   eligible\nGrey   ·   locked",
            GOLD,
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
