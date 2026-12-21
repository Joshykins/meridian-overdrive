import root::{paint,protocol};
fn reward_color(k: usize) -> u32 {
    if k < 9 {
        PAINT[k]
    } else {
        [
            0xffd05f, 0x67afff, 0xff8354, 0xfd779b, 0x64ff9d, 0x5defd0, 0xe57fff, 0xf3ff83, 0x45ffec,
            0xb2a0ff, 0xff4f64,
        ][k - 9]
    }
}
fn reward_seal(ui: ~Ui, q: Vec2, r: f32, k: usize, tint: u32) {
    if k < 9 {
        boon_art::sigil::draw(ui, q, r, icon(k * 15), tint, ui.time);
        return;
    }
    let c = rgb(tint, 1.);
    let x = Vec2::X * r;
    let y = Vec2::Y * r;
    let w = r * 0.17;
    match k {
        9 => {
            ring(ui, q, r * 0.87, tint, 1.);
            ui.arc(q, r * 0.46, 0.8, 5.48, w, c);
            ui.stroke(q - y * 0.68, q + y * 0.68, w * 0.54, c);
        }
        10 | 16 => {
            for n in 0..if k == 10 { 2 } else { 3 } {
                let p = q + y * (0.04 + 0.55 * n as f32 - if k == 10 { 0.35 } else { 0.58 });
                ui.polyline(
                    @[p - x * 0.72 + y * 0.24, p - y * 0.24, p + x * 0.72 + y * 0.24],
                    w,
                    c,
                    false,
                );
            }
        }
        11 => {
            for i in [-1., 1.] {
                let p = q + x * 0.32 * i;
                ui.polyline(
                    @[
                        p - x * 0.19 + y * 0.63,
                        p - x * 0.19 - y * 0.39,
                        p - y * 0.85,
                        p + x * 0.19 - y * 0.39,
                        p + x * 0.19 + y * 0.63,
                    ],
                    w,
                    c,
                    true,
                );
            }
        }
        12 => {
            ui.polyline(
                @[
                    q - y * 0.83,
                    q + x * 0.72 - y * 0.52,
                    q + x * 0.55 + y * 0.45,
                    q + y * 0.87,
                    q - x * 0.55 + y * 0.45,
                    q - x * 0.72 - y * 0.52,
                ],
                w,
                c,
                true,
            );
            ui.stroke(q - y * 0.48, q + y * 0.51, w, c);
        }
        13 => {
            ui.stroke(q - x * 0.8, q + x * 0.8, w * 2.5, c);
            ui.stroke(q - y * 0.8, q + y * 0.8, w * 2.5, c);
        }
        14 => {
            for i in 0..3 {
                let d = Vec2::from_angle(angles::TAU * i as f32 / 3. - angles::FRAC_PI_2) * r;
                ui.polyline(
                    @[
                        q + d,
                        q + d.perp() * 0.33 + d * 0.51,
                        q + d * 0.22,
                        q - d.perp() * 0.33 + d * 0.51,
                    ],
                    w,
                    c,
                    true,
                );
            }
        }
        17 => {
            ui.polyline(
                @[
                    q - x * 0.65 - y * 0.39,
                    q - x * 0.65 + y * 0.65,
                    q + x * 0.65 + y * 0.65,
                    q + x * 0.65 - y * 0.39,
                ],
                w,
                c,
                false,
            );
            ui.arc(q - y * 0.25, r * 0.48, angles::PI, angles::TAU, w, c);
        }
        _ => {
            for j in 0..if k == 19 { 5 } else { 4 } {
                let d = Vec2::from_angle(
                    angles::TAU * j as f32 / if k == 19 { 5. } else { 4. } - angles::FRAC_PI_2,
                ) * r;
                ui.triangle(q + d, q + d.perp() * 0.34, q - d.perp() * 0.34, c);
            }
            ui.diamond(q, r * 0.23, rgb(WHITE, 1.));
        }
    }
}
// Keep the centre transparent for the real gate, vendor or sponsor model.
fn pad(ui: ~Ui, q: Vec2, r: f32, tint: u32, hot: bool, t: f32) {
    let a = if hot { 1. } else { 0.72 };
    for j in 0..6 {
        let angle = j as f32 * angles::TAU / 6.;
        ui.arc(q, r, angle + 0.05, angle + 0.98, 5., rgb(DARK, 0.85));
        ui.arc(q, r, angle + 0.05, angle + 0.98, 2., rgb(tint, a));
        let d = Vec2::from_angle(angle);
        ui.diamond(q + d * r, 3., rgb(WHITE, a));
        if hot {
            let center = q + d * (r + 5. + 4. * (t * 5.).sin());
            ui.triangle(center, center + d * 7. - d.perp() * 4.,
                center + d * 7. + d.perp() * 4., rgb(tint, 0.95));
        }
    }
    for j in 0..3 {
        let start = j as f32 * angles::TAU / 3. + t * 1.7;
        ui.arc(q, r * 0.90, start, start + 0.64, 2., rgb(tint, a));
    }
}
extend Deck {
    query stations(ui: ~Ui) {
        let h = self.pilots[self.local];
        let z = self.zoom;
        let t = if self.reduced_motion { 0. } else { ui.time };
        if h.installing > 0 {
            let q = self.point(h.x, h.y, ui.size);
            let f = 1. - h.installing as f32 / INSTALL_TIME as f32;
            let k = self.installed;
            let s = self.install_kind;
            let c = reward_color(s);
            let r = if self.reduced_motion { 53. } else { 34. + 100. * f };
            ring(ui, q, r, c, 1. - f);
            if k >= 0 {
                boon_art::sigil::draw(ui, q - Vec2::Y * 65., 26., icon(k as usize), c, t);
                ui.label_centred(q.x, q.y + 50., pen::ITEM.tone(c), CARDS[k as usize].name);
            } else {
                reward_seal(ui, q - Vec2::Y * 56., 20., s, c);
            }
            for j in 0..14 {
                let dir = Vec2::from_angle(j as f32 * 2.4 + t * 1.2);
                let a = q + dir * r * (1. - f);
                ui.stroke(a, a + dir * (5. + f * 25.), 2., rgb(c, 1. - f));
            }
            return;
        }
        if h.claimed != 0 && self.map.phase != STORE {
            return;
        }
        for j in 0..3 {
            let q = self.point(GATE_X[j], PAD_Y, ui.size);
            let hot = h.station() == Some(j);
            let sold = h.shopping() && h.shop & (2 << j) != 0;
            let mut title = String::new();
            let mut k = self.map.reward as usize;
            if h.shopping() {
                k = [13, 10, 18][j];
                title = REWARDS[k].into();
            } else if h.menu == 0 {
                if j != 1 { continue; }
                title = REWARDS[k].into();
            } else if h.offers[j] < 0 {
                continue;
            } else if h.menu == 12 {
                k = 11;
                title = FITS[h.craft as usize][h.offers[j] as usize].into();
            } else {
                let card = @CARDS[h.offers[j] as usize];
                k = card.owners[0];
                title = card.name.into();
            }
            let c = if sold { 0x8591a1 } else { reward_color(k) };
            let r = PICKUP_RADIUS as f32 * z;
            let w = (382. * z).min(218.);
            let reveal = self.arrival();
            if reveal < 1. {
                if reveal > 0. {
                    ring(ui, q, r * reveal, c, reveal);
                }
                continue;
            }
            pad(ui, q, r, c, hot && !sold, t);
            let a = Rect::new(q.x - w * 0.5, q.y + r + 11., w, 52.);
            ui.fill_cut(a, 8., rgb(DARK, 0.96));
            ui.gradient_v(a.inset(3.), rgb(c, if hot { 0.25 } else { 0.11 }), rgb(c, 0.));
            ui.hline(a.x + 10., a.y, a.w - 20., rgb(c, 1.));
            if hot { ui.brackets(a, 9., rgb(c, 1.)); }
            ui.label_fit(q.x, a.y + 15., w - 12., pen::ITEM.tone(c), @title);
            if h.shopping() && !sold {
                wallet(ui, Rect::new(a.x + 5., a.y + 26., w - 10., 24.), 9,
                    @format("{} Credits", PRICES[j]));
            } else {
                let info = if sold { "Sold" } else if hot { "E   /   Collect" } else { REWARDS[k] };
                ui.label_fit(q.x, a.y + 37., w - 10., pen::CAPTION_TEXT, info);
            }
            if h.menu == 0 || h.shopping() {
                reward_seal(ui, q - Vec2::Y * (r + 22.), 14., k, c);
            }
        }
        let y = ui.size.y - 115.;
        let mut line = if h.menu == 0 {
            "Fly to the reward   ·   E to collect".to_owned()
        } else if h.shopping() {
            "E   Buy     C   Compare     Fly to a gate to leave".to_owned()
        } else {
            "E   Install     C   Compare     Tab   Flight log".to_owned()
        };
        if h.rerolls > 0 && ((1..=9).contains(@h.menu) || h.menu == 19) {
            line = format("{line}     R   Reroll ({})", h.rerolls);
        }
        let width = (ui.size.x - 40.).min(550.);
        ui.fill_cut(Rect::new((ui.size.x - width) * 0.5, y - 16., width, 32.), 7., rgb(DARK, 0.93));
        ui.label_fit(ui.size.x * 0.5, y, width - 20., pen::ITEM, @line);
    }
    query exits(ui: ~Ui) {
        let b = self.map;
        let h = self.pilots[self.local];
        let z = self.zoom;
        let party = self.pilots.iter().filter(|p| p.offline == 0).count();
        let t = if self.reduced_motion { 0. } else { ui.time };
        for j in 0..3 {
            let q = self.point(GATE_X[j], GATE_Y, ui.size);
            let k = b.gates[j] as usize;
            let c = reward_color(k);
            let enter = (GATE_X[j] - h.x).pow(2) + (GATE_Y - h.y).pow(2) <= GATE_RANGE.pow(2);
            let r = GATE_RANGE as f32 * z;
            pad(ui, q, r, c, enter, t);
            if !self.reduced_motion && self.opened != 0 && self.tick - self.opened < 25 {
                let f = (self.tick - self.opened) as f32 / 25.;
                ring(ui, q, r * (1. + f), c, 1. - f);
            }
            let w = (382. * z).min(221.);
            let a = Rect::new(q.x - w * 0.5, q.y + r + 10., w, if party > 1 { 77. } else { 57. });
            ui.fill_cut(a, 8., rgb(DARK, 0.96));
            ui.gradient_v(a.inset(3.), rgb(c, if enter { 0.3 } else { 0.1 }), rgb(c, 0.));
            ui.hline(a.x + 10., a.y, w - 20., rgb(c, 1.));
            if enter { ui.brackets(a, 9., rgb(c, 1.)); }
            let d = (w * 0.32).min(56.);
            if k < 9 {
                sponsor_unit(ui, j, k, Rect::new(a.x + 1., a.y, d, 56.));
            } else {
                reward_seal(ui, Vec2::new(a.x + d * 0.5, a.y + 28.), d * 0.32, k, c);
            }
            let x = a.x + d + 3.;
            let width = w - d - 8.;
            ui.label_fit_left(x, a.y + 17., width, pen::ITEM.tone(c), REWARDS[k]);
            ui.label_fit_left(x, a.y + 39., width, pen::CAPTION_TEXT, if b.room == 28 {
                ["West", "Centre", "East"][j]
            } else { MISSIONS[b.routes[j] as usize] });
            if party > 1 {
                let votes = self.pilots.iter().filter(|p| p.offline == 0 && p.selection == j as i32 + 1).count();
                ui.label_fit(q.x, a.y + 64., w - 10., pen::CAPTION.tone(c),
                    @format("{votes} / {party} ready"));
            }
            if enter {
                let y = q.y - r - 25.;
                ui.fill_cut(Rect::new(q.x - 76., y - 14., 152., 28.), 6., rgb(DARK, 0.96));
                ui.label_centred(q.x, y, pen::ITEM.tone(c), "E   /   Transit");
            }
        }
        if b.phase == EXITS {
            let line = if party > 1 { "Gather at one Transit Gate   ·   E to confirm" }
                else { "Fly to a Transit Gate   ·   E to confirm" };
            ui.label_centred(ui.size.x * 0.5, ui.size.y - 115., pen::ITEM, line);
        }
    }
    query transit(ui: ~Ui) {
        // Use Meridian's existing warp tunnel, starting on the covered map swap.
        let mut fx = protocol::Sprite::default();
        fx.kind = protocol::WARP_FX;
        fx.strength = protocol::WARP_OUT + (self.tick - self.jump) as u8;
        fx.tint = reward_color(self.map.reward as usize);
        paint::warp(ui, Rect::new(0., 0., ui.size.x, ui.size.y), @[fx]);
    }
}
