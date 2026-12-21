// Branches are the exact gates flown past. Unrevealed stops show distance
// only, so the plot doesn't give away future missions or sponsor rolls.
fn route_plot(ui: ~Ui, area: Rect, b: Brief) {
    ui.fill_cut(area, 11., rgb(0x061220, 0.96));
    foil(ui, area.inset(5.), BLUE, 0.032);
    let col = area.w / 30.;
    let dy = ((area.h - 42.) * 0.32).clamp(9., 32.);
    let node = |i: usize, j: usize| Vec2::new(
        area.x + (i as f32 + 0.5) * col,
        area.mid_y() + 14. + (j as f32 - 1.) * dy,
    );
    for r in 0..5 {
        let left = area.x + r as f32 * col * 6.;
        let here = r == b.region as usize;
        if here {
            ui.gradient_v(Rect::new(left, area.y, 6. * col, area.h),
                rgb(BLUE, 0.15), rgb(BLUE, 0.015));
        }
        ui.hline(left + 7., area.y, 6. * col - 14., rgb(if here { BLUE } else { 0x375671 }, 0.92));
        ui.label_fit(left + col * 3., area.y + 17., col * 6. - 8.,
            pen::VALUE.tone(if here { BLUE } else { 0x8aa6bd }), REGIONS[r]);
    }
    let lane = |i: usize| if b.trail[i] == 0 { 1 } else { (b.trail[i] - 1) as usize };
    for i in 1..30 {
        let from = node(i - 1, lane(i - 1));
        if b.branches[i] == 0 {
            let end = node(i, 1);
            ui.stroke(from.lerp(end, 0.16), from.lerp(end, 0.77), 1., rgb(0x52728c, 0.67));
        } else {
            for j in 0..3 {
                if b.branches[i] & (1 << j) == 0 { continue; }
                let flown = b.trail[i] == j as u8 + 1;
                ui.stroke(from, node(i, j), if flown { 3. } else { 1.3 },
                    if flown { rgb(BLUE, 1.) } else { rgb(0x628ca7, 0.60) });
            }
        }
    }
    for i in 0..30 {
        for j in 0..3 {
            if (b.branches[i] == 0 && j != 1)
                || (b.branches[i] != 0 && b.branches[i] & (1 << j) == 0) { continue; }
            let q = node(i, j);
            let flew = b.trail[i] == j as u8 + 1;
            let now = i == b.room as usize && flew;
            let shade = if now { GOLD } else if flew { BLUE } else { 0x5a748c };
            if now {
                ui.dot(q, 12., rgb(GOLD, 0.17));
                ring(ui, q, 9., GOLD, 1.);
            }
            if i % 6 == 5 {
                ui.diamond(q, 7., rgb(shade, 1.));
                ui.diamond(q, 3., rgb(DARK, 1.));
            } else {
                ui.dot(q, if flew { 5. } else { 3.4 }, rgb(shade, 1.));
                if !flew { ui.dot(q, 1.7, rgb(DARK, 1.)); }
            }
        }
    }
}
extend Deck {
    update summary(ui: ~Ui, r: Rect, h: PilotLog) {
        let b = self.map;
        let left = BOSS_ROOMS[b.region as usize] - b.room;
        let until = if left == 0 {
            format("Flagship   /   {}", BOSSES[b.region as usize])
        } else {
            format("{} to flagship", left)
        };
        ui.label_fit_left(r.x, r.y + 20., r.w * 0.71, pen::ITEM.tone(WHITE),
            @format("{}    /    Room {} of 30     ·     {}     ·     {}",
                REGIONS[b.region as usize], b.room + 1, MISSIONS[b.mission as usize], until));
        ui.label_right(r.right(), r.y + 20., pen::VALUE.tone(GOLD),
            @format("Pressure   {} / {}", b.pressure, MAX_PRESSURE));
        let graph = Rect::new(r.x, r.y + 44., r.w, r.h * 0.26);
        route_plot(ui, graph, b);
        ui.label_fit_left(r.x, graph.bottom() + 17., r.w, pen::CAPTION_TEXT,
            "Gold   /   Current room       Cyan   /   Flown route       Hollow   /   Other choices and future stops       Diamond   /   Flagship");
        let y = graph.bottom() + 49.;
        let w = r.w * 0.39;
        let height = r.bottom() - y;
        ui.label(r.x, y, pen::OVERLINE.tone(BLUE), "AIRFRAME");
        ui.label_right(r.x + w, y, pen::VALUE, NAMES[h.craft as usize]);
        let dash = 54 * (100 - h.stat(LIGHT_FRAME, 15, 3)) / 100;
        let recharge = 100 + h.stat(DEEP_CELL, 12, 4);
        let cycle = h.special_windup() + h.volley_ticks() + (h.recovery() + recharge - 1) / recharge;
        let stats = [
            ("Hull", format("{:.1} / {:.1}", h.hp as f32 * 0.01, h.max as f32 * 0.01)),
            ("Base damage", format("{}%", 100 + 2 * h.rank[0])),
            ("Damage resistance", format("{}%", h.stat(HULL_PLATING, 12, 3))),
            ("Flight speed", format("{:.1} / s", 300. + 3. * h.stat(TAILWIND, 15, 3) as f32)),
            ("Dash recovery", format("{:.2} s", dash as f32 / RATE as f32)),
            ("Special cycle", format("{:.2} s", cycle as f32 / RATE as f32)),
            ("Clear repair", format("{:.1}%", h.rank[3] as f32 * 0.5)),
            ("Rerolls left", format("{}", h.rerolls)),
            ("Salvage earned", format("+{}", h.earned)),
        ];
        let table = Rect::new(r.x, y + 19., w, height - 21.);
        for (j, (name, amount)) in stats.iter().enumerate() {
            let row = table.grid(1, stats.len(), j, 1.);
            if j % 2 == 0 { ui.gradient_h(row, rgb(BLUE, 0.076), rgb(BLUE, 0.012)); }
            ui.label_fit_left(row.x + 8., row.mid_y(), w * 0.59, pen::BODY_TEXT, name);
            ui.label_right(row.right() - 7., row.mid_y(), pen::VALUE.tone(WHITE), amount);
        }
        let x = r.x + w + 34.;
        let rw = r.right() - x;
        let mut rows = List::new();
        for n in 0..3 {
            if h.fitted(n) {
                rows.push((171 + n as usize, FITS[h.craft as usize][n as usize].to_owned(), "Weapon mod".to_owned()));
            }
        }
        for k in 0..171 {
            if !h.has(k) { continue; }
            let note = if tunable(k) {
                let (label, amount) = effect_value(k, h.boost(k));
                format("{label}    {amount}")
            } else {
                CARDS[k].text.to_owned()
            };
            rows.push((k, CARDS[k].name.to_owned(), note));
        }
        ui.label(x, y, pen::OVERLINE.tone(BLUE), "ACTIVE BENEFITS");
        let per = ((height - 20.) / 46.).clamp(3., 8.) as usize;
        let last = rows.len().saturating_sub(1) / per;
        self.benefit_page = self.benefit_page.min(last);
        if last > 0 {
            let step = ui.stepper(id("benefits", 0), Rect::new(r.right() - 148., y - 15., 148., 31.),
                @format("{} / {}", self.benefit_page + 1, last + 1), rgb(BLUE, 1.), true);
            self.benefit_page = (self.benefit_page as i32 + step).clamp(0, last as i32) as usize;
        }
        if rows.is_empty() {
            ui.label_fit_left(x, y + 42., rw, pen::BODY_DIM, "Collect a boon or weapon mod to see its effect here.");
        }
        let list_area = Rect::new(x, y + 20., rw, height - 21.);
        for (n, (k, name, note)) in rows.iter().skip(self.benefit_page * per).take(per).enumerate() {
            let row = list_area.grid(1, per, n, 3.);
            let boon = *k < 171;
            let c = if boon { PAINT[CARDS[*k].owners[0]] } else { GOLD };
            ui.gradient_h(row, rgb(c, 0.11), rgb(c, 0.018));
            ui.vline(x, row.y + 4., row.h - 8., rgb(c, 0.90));
            ui.label_fit_left(x + 12., row.mid_y() - 9., rw - 20., pen::VALUE.tone(c), name);
            ui.label_fit_left(x + 12., row.mid_y() + 10., rw - 20., pen::BODY_TEXT, note);
            if boon && ui.interact(id("benefit", *k), row, true).clicked {
                self.tree = CARDS[*k].owners[0];
                self.detail = *k;
                self.overview = false;
            }
        }
    }
}
