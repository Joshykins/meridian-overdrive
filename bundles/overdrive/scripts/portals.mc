import root::{paint,protocol};
fn reward_color(k: usize) -> u32 {
    if k < 9 {
        PAINT[k]
    } else {
        [
            0xffce54, 0x67afff, 0xff8354, 0xfd779b, 0x64ff9d, 0xffb15a, 0xe57fff, 0xf3ff83, 0x45ffec,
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
fn portal(ui: ~Ui, q: Vec2, r: f32, k: usize, active: bool, offset: f32) {
    let c = reward_color(k);
    let t = ui.time + offset;
    let light = if active { 1. } else { 0.72 };
    for j in (1..=8).rev() {
        ui.dot(q, r * (1. + 0.071 * j as f32), rgb(c, light * 0.045));
    }
    // Short streaks converge at the rim, then accelerate into the tunnel.
    for j in 0..34 {
        let n = j as f32;
        let f = (n * 0.618 + t * 0.61).fract();
        let d = Vec2::from_angle(n * 2.39996 + t * 0.23);
        let head = q + d * r * (1.15 + 0.62 * (1. - f).powi(2));
        let tail = head + d * r * (0.035 + 0.16 * f);
        ui.stroke(
            head,
            tail,
            1.4,
            rgb(if j % 4 == 0 { WHITE } else { c }, (f * angles::PI).sin() * light),
        );
    }
    ui.dot(q, r * 1.10, rgb(0x040819, if active { 0.48 } else { 0.98 }));
    for j in 0..6 {
        let a = j as f32 * angles::TAU / 6. + 0.12 * (t * 0.75).sin();
        ui.arc(q, r * 1.05, a + 0.08, a + 0.96, r * 0.23, rgb(0x152d46, 1.));
        ui.arc(q, r * 1.15, a + 0.11, a + 0.94, 1.6, rgb(c, light));
        ui.arc(q, r * 1.05, a + 0.23, a + 0.82, 2.6, rgb(c, light * 0.52));
        let p = q + Vec2::from_angle(a) * r * 1.06;
        ui.diamond(p, 4.5, rgb(c, 1.));
        ui.diamond(p, 2., rgb(WHITE, 1.));
    }
    for i in 0..7 {
        let f = (t * 0.39 + i as f32 / 7.).fract();
        let radius = r * (0.22 + 0.7 * f * f);
        ring(ui, q, radius, c, 0.42 * f);
        for j in 0..3 {
            let a = t * 1.3 + j as f32 * angles::TAU / 3. + f * 3.4;
            ui.arc(q, radius, a, a + 1.26, 1. + f * 6., rgb(c, light * f * 0.57));
        }
    }
    for j in 0..48 {
        let n = j as f32;
        let f = (n * 0.417 + t * (0.38 + 0.09 * (j % 4) as f32)).fract();
        let a = n * 2.39996 + t * 0.6;
        let p = q + Vec2::from_angle(a) * r * (0.25 + f * f * 0.65);
        let tail = q + Vec2::from_angle(a - 0.17) * r * (0.23 + f * f * 0.52);
        ui.stroke(p, tail, 1.3, rgb(if j % 3 == 0 { WHITE } else { c }, light * f));
    }
    for n in 0..5 {
        ui.arc(q, r * 0.91, 0., angles::TAU, 3. + n as f32 * 4., rgb(c, 0.15 * light));
    }
    ring(ui, q, r * 0.91, WHITE, 0.94);
    ui.dot(q, r * 0.5, rgb(0x051023, if active { 0.35 } else { 0.91 }));
    if !active {
        reward_seal(ui, q, r * 0.4, k, c);
    }
}
extend Deck {
    query exits(ui: ~Ui) {
        let b = self.map;
        let h = self.pilots[self.local];
        let z = self.zoom;
        let size = ui.size;
        let party = self.pilots.iter().filter(|p| p.offline == 0).count();
        for j in 0..3 {
            let q = self.point(GATE_X[j], GATE_Y, size);
            let k = b.gates[j] as usize;
            let c = reward_color(k);
            let enter = (GATE_X[j] - h.x).pow(2) + (GATE_Y - h.y).pow(2) <= GATE_RANGE * GATE_RANGE;
            let votes =
                self.pilots.iter().filter(|p| p.offline == 0 && p.selection == j as i32 + 1).count();
            let r = GATE_RANGE as f32 * z;
            portal(ui, q, r, k, enter, j as f32 * 0.8);
            let w = (374. * z).min(228.);
            let a = Rect::new(q.x - w * 0.5, q.y + r * 1.32, w, if party > 1 { 74. } else { 54. });
            let crossing =
                self.pilots.iter().any(|p| p.offline == 0 && a.contains(self.point(p.x, p.y, size)));
            ui.fill_cut(a, 9., rgb(0x041123, if crossing { 0.57 } else { 0.97 }));
            ui.gradient_v(a.inset(3.), rgb(c, if enter { 0.28 } else { 0.10 }), rgb(c, 0.));
            ui.hline(a.x + 10., a.y, a.w - 20., rgb(c, 1.));
            if enter {
                ui.brackets(a, 10., rgb(c, 1.));
            }
            let title = if enter { format("E   /   {}", REWARDS[k]) } else { REWARDS[k].into() };
            ui.label_fit(q.x, a.y + 17., w - 10., pen::ITEM.tone(c), @title);
            ui.label_fit(
                q.x,
                a.y + 39.,
                w - 10.,
                pen::CAPTION_TEXT,
                if b.room == 28 {
                    ["West", "Centre", "East"][j]
                } else {
                    MISSIONS[b.routes[j] as usize]
                },
            );
            if party > 1 {
                ui.label_fit(
                    q.x,
                    a.y + 60.,
                    w - 10.,
                    pen::CAPTION.tone(c),
                    @format("{votes} / {party} ready"),
                );
            }
        }
        // Keep the location of every arriving pilot visible above the vortex.
        for (i, p) in self.pilots.iter().enumerate() {
            if p.offline != 0
                || !GATE_X.iter().any(|x| (*x - p.x).abs() <= 136 && (GATE_Y - p.y).abs() <= 138)
            {
                continue;
            }
            let at = self.point(p.x, p.y, size);
            let d = Vec2::from_angle(p.face as f32 * angles::TAU / 65536.);
            for side in [-1., 1.] {
                let tri = [at + d * 14., at - d * 9. + d.perp() * side * 9., at - d * 4.];
                ui.polyline(@tri, 4., rgb(DARK, 0.92), true);
                ui.triangle(tri[0], tri[1], tri[2], rgb(if i == self.local { WHITE } else { BLUE }, 1.));
            }
        }
        let p = self.point(800, 560, size);
        let line = if b.phase == STORE {
            "E   /   Market"
        } else if party > 1 {
            "Gather at one portal   ·   E to confirm"
        } else {
            "Fly to a portal   ·   E to confirm"
        };
        let y = if b.phase == STORE { p.y } else { size.y - 110. };
        ui.fill_cut(Rect::new(p.x - 184., y - 18., 368., 36.), 8., rgb(DARK, 0.9));
        ui.label_centred(p.x, y, pen::ITEM, line);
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
