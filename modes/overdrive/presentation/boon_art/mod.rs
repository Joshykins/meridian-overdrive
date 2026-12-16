//! The model identifies the giver, the seal identifies the boon and the
//! surrounding particles describe the rarity. Each animates independently.
mod sigil;
use super::*;
use std::f32::consts::{PI, TAU};

pub(super) struct Offer<'a> {
    pub slot: usize,
    pub model: &'a str,
    pub id: u8,
    pub rarity: u8,
    pub glow: f32,
    pub selection: f32,
}

impl Offer<'_> {
    pub fn draw(&self, ui: &mut Ui, r: Rect) {
        let [tone, _] = colors(self.id);
        let pulse = (PI * self.selection).sin().max(0.);
        let time = ui.time * mc_render::tune!("overdrive.boon_motion", 0.8).clamp(0., 2.)
            + self.id as f32 * 0.071;
        let c = Vec2::new(r.x + r.w * 0.398, r.y + 75.);
        let seal = Vec2::new(r.right() - r.w.min(370.) * 0.164, r.y + 79.);
        ui.gradient_v(r, rgb(0x050f24, 0.18), rgb(0x060e1c, 0.72));
        for i in (1..=5).rev() {
            ui.dot(c, 21. + i as f32 * 15., rgb(tone, 0.09 + 0.02 * self.glow));
        }
        // Square studio slots have much less headroom on upright units.
        // Leave clearance above the feet for the rarity ribbon, even on hover.
        let max_side = match self.id {
            17..=20 => mc_render::tune!("overdrive.censor_size", 164.0),
            33..=36 => mc_render::tune!("overdrive.glaive_size", 132.0),
            9..=16 | 25..=32 => 186.0,
            _ => 208.0,
        };
        let side =
            (r.w * 0.69).min(max_side.clamp(100., 220.)) * (1. + 0.035 * self.glow + 0.045 * pulse);
        let yaw = -0.62 + 0.25 * (time * 0.91).sin() - 0.3 * pulse;
        // The slot is square, with transparent sky and ground above and below.
        for i in 0..6 {
            let a = i as f32 * TAU / 6. + time * 0.44;
            ui.arc(c, 61. + 5. * pulse, a, a + 0.78, 1.5, rgb(tone, 0.42));
        }
        self.particles(ui, r, c, time, BOON_COLORS[usize::from(self.rarity)]);
        ui.unit_showcase(
            self.slot,
            self.model,
            Rect::new(c.x - side * 0.5, c.y - 5. - side * 0.5, side, side),
            yaw,
        );
        let radius = (r.w * 0.112).min(35.) * (1. + 0.13 * pulse);
        ui.dot(seal, radius + 5., rgb(0x050e20, 0.88));
        ui.dot(seal, radius, rgb(tone, 0.14));
        ui.arc(seal, radius + 1., 0., TAU, 1.25, rgb(tone, 0.87));
        let count = 1 + self.rarity;
        for j in 0..count {
            let a = time + TAU * f32::from(j) / f32::from(count);
            ui.arc(seal, radius + 4., a, a + 0.85, 2.4, rgb(tone, 0.9));
        }
        sigil::draw(
            ui,
            seal,
            radius * 0.79,
            self.id,
            tone,
            time + self.selection,
        );
        if self.selection > 0. {
            let t = self.selection;
            ui.arc(c, 18. + 150. * t, 0., TAU, 3., rgb(WHITE, 1. - t));
            for j in 0..32 {
                let dir = Vec2::from_angle(j as f32 * TAU / 32.);
                let length = 26. + (1. - (1. - t).powi(3)) * (42. + (j * 37 % 79) as f32);
                ui.stroke(
                    c + dir * length,
                    c + dir * (length + pulse * 20.),
                    2.4,
                    rgb(tone, pulse),
                );
            }
        }
    }

    fn particles(&self, ui: &mut Ui, r: Rect, c: Vec2, time: f32, color: u32) {
        match self.rarity {
            0 => {
                // Common. Fine dust on a slow, horizontal current.
                for i in 0..19 {
                    let x = (time * 0.08 + i as f32 * 0.618).fract();
                    let p = Vec2::new(
                        r.x + x * r.w,
                        r.y + ((i * 37) % 130) as f32 + 8. * (time + x * 7.).sin(),
                    );
                    ui.dot(p, 1. + x, rgb(color, 0.65));
                }
            }
            1 => {
                // Rare. Slanted showers with bright heads.
                for i in 0..16 {
                    let f = (time * 0.58 + i as f32 * 0.36).fract();
                    let p = Vec2::new(
                        r.x + r.w * ((i as f32 * 0.618 + f * 0.29).fract()),
                        r.y + r.h * f,
                    );
                    ui.stroke(p - Vec2::new(21., 32.), p, 1.6, rgb(color, 0.55));
                    ui.dot(p, 2.1, rgb(WHITE, 0.95));
                }
            }
            2 => {
                // Epic. A double orbit of suspended crystal shards.
                for i in 0..14 {
                    let a = i as f32 * TAU / 14. + time * if i % 2 == 0 { 0.68 } else { -0.47 };
                    let p = c + Vec2::new(112. * a.cos(), 58. * a.sin());
                    let u = Vec2::from_angle(a + time) * 8.;
                    let v = u.perp() * 0.42;
                    ui.triangle(p - u, p - v, p + u, rgb(color, 0.93));
                    ui.triangle(p - u, p + v, p + u, rgb(WHITE, 0.78));
                }
            }
            _ => {
                // Heroic. Solar corona with embers curling upward.
                for i in 0..36 {
                    let d = Vec2::from_angle(TAU * i as f32 / 36. + time * 0.2);
                    let h = 95. + 21. * (time * 4. + i as f32 * 2.4).sin();
                    ui.triangle(
                        c + d * 47. - d.perp() * 4.,
                        c + d * 47. + d.perp() * 4.,
                        c + d * h,
                        rgb(color, 0.7),
                    );
                    let f = (time * 0.54 + i as f32 * 0.37).fract();
                    let p = Vec2::new(
                        r.x + (i as f32 * 0.618).fract() * r.w + 12. * (f * 6.).sin(),
                        r.bottom() - f * r.h,
                    );
                    ui.dot(p, 2. + f, rgb(0xffdc81, 1. - f));
                }
            }
        }
    }
}

/// Faction emblems retain their official ink. The surround and the seal
/// belong to the individual patron, independently of the rarity ribbon.
pub(super) fn crest(ui: &mut Ui, c: Vec2, unit: usize) {
    use crate::ui::emblem::{symbol, Art};
    let ink = rgb(PATRON_COLORS[unit], 0.95);
    let dark = rgb(0x040c1c, 0.95);
    let art = match unit / 3 {
        0 => {
            let r = Rect::new(c.x - 20., c.y - 20., 40., 40.);
            ui.fill_cut(r, 6., dark);
            ui.brackets(r, 9., ink);
            Art::Eagle
        }
        1 => {
            ui.diamond(c, 27., ink);
            ui.diamond(c, 25., dark);
            Art::Compass
        }
        _ => {
            ui.dot(c, 21., dark);
            for j in 0..3 {
                let a = j as f32 * TAU / 3.;
                ui.arc(c, 21., a, a + 1.86, 1.6, ink);
            }
            Art::Crown
        }
    };
    symbol(ui, art, Rect::new(c.x - 16., c.y - 16., 32., 32.), 1.);
}

pub(super) fn colors(id: u8) -> [u32; 2] {
    if let Some(pair) = duo_index(id) {
        let (a, b) = BOON_PAIRS[pair];
        [PATRON_COLORS[a], PATRON_COLORS[b]]
    } else {
        [PATRON_COLORS[usize::from(id.saturating_sub(1) / 4).min(8)]; 2]
    }
}

pub(super) fn seal(ui: &mut Ui, p: Vec2, id: u8, r: f32) {
    let colors = colors(id);
    ui.dot(p, r + 2., rgb(0x061325, 0.97));
    for (i, color) in colors.into_iter().enumerate() {
        let a = ui.time * 2. + i as f32 * PI;
        ui.arc(p, r, a, a + PI - 0.09, 2.5, rgb(color, 1.));
    }
    if duo_index(id).is_some() {
        for (i, color) in colors.into_iter().enumerate() {
            let offset = Vec2::new(0.26, -0.18) * r * (i as f32 * 2. - 1.);
            ui.arc(p + offset, r * 0.41, 0., TAU, r * 0.15, rgb(color, 1.));
        }
        ui.diamond(p, r * 0.16, rgb(WHITE, 1.));
    } else {
        sigil::draw(ui, p, r * 0.74, id, colors[0], ui.time);
    }
}

/// Wind two streams around the seal, then throw off sparks as it locks in.
pub(super) fn install(ui: &mut Ui, from: Vec2, to: Vec2, id: u8, t: f32) {
    let colors = colors(id);
    let u = ((t - 0.08) / 0.68).clamp(0., 1.);
    let ease = u * u * (3. - 2. * u);
    let path = |v: f32| from.lerp(to, v) - Vec2::Y * 42. * (v * PI).sin();
    let p = path(ease);
    let normal = (to - from).normalize_or_zero().perp();
    let gain = mc_render::tune!("overdrive.pickup_glow", 1.0).clamp(0., 2.);
    for (side, color) in colors.into_iter().enumerate() {
        let mut prev = p;
        for i in 1..=22 {
            let f = i as f32 / 22.;
            let v = (ease - f * 0.42).max(0.);
            let q = path(v) + normal * (v * 17. + side as f32 * PI).sin() * 16. * (f * PI).sin();
            let a = (1. - f) * gain * (PI * u).sin().max(0.);
            ui.stroke(prev, q, 10. * (1. - f), rgb(color, 0.22 * a));
            ui.stroke(prev, q, 3. * (1. - f), rgb(color, a.min(1.)));
            if i % 4 == 0 {
                ui.dot(q, 2., rgb(WHITE, a.min(1.)));
            }
            prev = q;
        }
    }
    let burst = ((t - 0.7) / 0.3).clamp(0., 1.);
    if burst > 0. {
        for j in 0..24 {
            let d = Vec2::from_angle(j as f32 * TAU / 24.);
            let tip = p + d * (28. + burst * (36. + (j * 23 % 43) as f32));
            ui.stroke(
                tip - d * 16. * (1. - burst),
                tip,
                2.,
                rgb(colors[j % 2], 1. - burst),
            );
            ui.diamond(tip, 3. * (1. - burst), rgb(WHITE, 1. - burst));
        }
    }
    let pulse = (t * PI).sin().max(0.);
    for i in 1..=4 {
        ui.dot(
            p,
            26. + i as f32 * 10.,
            rgb(colors[i % 2], 0.09 * gain * pulse),
        );
    }
    seal(ui, p, id, 23. + 10. * pulse);
}

/// The draft pauses the simulation on contact. Use display time for the
/// expanding corona and for three sparks that split toward the new cards.
pub(super) fn open_cache(ui: &mut Ui, field: Rect, cache: &Sprite, t: f32) {
    let k = field.w / WIDTH as f32;
    let c = Vec2::new(field.x + cache.x as f32 * k, field.y + cache.y as f32 * k);
    let color = if (1..=9).contains(&cache.seat) {
        PATRON_COLORS[cache.seat as usize - 1]
    } else {
        GOLD
    };
    let gain = mc_render::tune!("overdrive.pickup_glow", 1.).clamp(0., 2.);
    let u = 1. - (1. - t).powi(3);
    let a = 1. - t;
    ui.veil(t * 0.49);
    for i in 0..3 {
        let r = k * (22. + u * (86. + i as f32 * 60.));
        ui.arc(c, r, 0., TAU, 15. * k, rgb(color, 0.14 * a * gain));
        ui.arc(c, r, 0., TAU, 2. * k, rgb(WHITE, a));
        let target = Vec2::new(
            field.x + field.w * (i as f32 + 0.5) / 3.,
            field.mid_y() - 100.,
        );
        let curve = |f: f32| c.lerp(target, f) - Vec2::Y * (PI * f).sin() * 110. * k;
        let mut p = curve(t);
        ui.diamond(p, 10. * k, rgb(WHITE, a.sqrt()));
        for j in 1..=14 {
            let f = j as f32 / 14.;
            let q = curve((t - f * 0.28).max(0.));
            ui.stroke(p, q, 6. * k * (1. - f), rgb(color, a.sqrt() * (1. - f)));
            p = q;
        }
    }
    for i in 0..42 {
        let d = Vec2::from_angle(i as f32 * 2.4 + u * 0.58);
        let p = c + d * k * (20. + u * (46. + (i * 29 % 127) as f32));
        ui.stroke(p, p + d * k * 29. * a, 2.3 * k, rgb(color, a));
        ui.diamond(p, 4.5 * k * a, rgb(WHITE, a));
    }
    ui.dot(c, 88. * k * a, rgb(color, a * 0.36 * gain));
    ui.dot(c, 31. * k * a, rgb(WHITE, a));
    if (1..=9).contains(&cache.seat) && t < 0.58 {
        crest(ui, c, cache.seat as usize - 1);
    }
}
