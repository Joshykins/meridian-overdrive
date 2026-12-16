//! Short-lived cues use the guest's event positions and simulation tick.
//! A long frame may contain several shots or close passes.
use super::*;

#[derive(Default)]
pub(super) struct NearMiss {
    tick: u32,
    pos: Vec2,
    count: u32,
    points: u32,
}

impl NearMiss {
    pub(super) fn add(&mut self, tick: u32, event: &Sprite) {
        if tick.saturating_sub(self.tick) > 22 {
            self.count = 0;
            self.points = 0;
        }
        self.tick = tick;
        self.pos = Vec2::new(f32::from(event.x), f32::from(event.y));
        self.count = self.count.saturating_add(u32::from(event.radius));
        self.points = self
            .points
            .saturating_add(u32::from(event.radius) * u32::from(event.angle));
    }

    pub(super) fn draw(&self, ui: &mut Ui, field: Rect, pilot: Vec2, tick: u32, local: bool) {
        let age = tick.saturating_sub(self.tick);
        let lifetime =
            mc_render::tune!("overdrive.near_miss_seconds", 0.67).clamp(0.3, 1.5) * HZ as f32;
        if self.count == 0 || age as f32 >= lifetime {
            return;
        }
        let k = field.w / WIDTH as f32;
        let at = Vec2::new(field.x, field.y) + self.pos * k;
        let t = age as f32 / lifetime;
        let accent = if self.count >= 3 { GOLD } else { 0x81ffdb };
        if age < 13 {
            let f = age as f32 / 13.;
            let angle = (at - pilot).to_angle();
            let radius = (10. + f * 24.) * k;
            // Leave the bullet and the white hit point uncovered.
            for j in 0..5 {
                let d = Vec2::from_angle(angle + (j as f32 - 2.) * 0.56);
                ui.stroke(
                    at + d * radius,
                    at + d * (radius + 11. * k * (1. - f)),
                    2. * k,
                    rgb(accent, 1. - f),
                );
            }
            ui.arc(
                at,
                radius,
                angle - 1.2,
                angle + 1.2,
                1.6,
                rgb(WHITE, 1. - f),
            );
        }
        if !local {
            return;
        }
        let text = if self.count == 1 {
            format!("NEAR MISS  +{}", self.points)
        } else {
            format!("NEAR MISS  ×{}   +{}", self.count, self.points)
        };
        let w = if self.count == 1 { 132. } else { 170. };
        let side = if pilot.x > field.right() - w - 46. {
            -1.
        } else {
            1.
        };
        let x = pilot.x + side * (w * 0.5 + 34.);
        let y = (pilot.y - 19. - 23. * t).clamp(field.y + 13., field.bottom() - 13.);
        let alpha = ((1. - t) * 3.).min(1.);
        let r = Rect::new(x - w * 0.5, y - 10., w, 20.);
        ui.fill_cut(r, 5., rgb(0x061224, 0.76 * alpha));
        ui.text_fit(x, y, w - 8., type_scale::CAPTION, rgb(accent, alpha), &text);
    }
}

pub(super) fn attack(ui: &mut Ui, c: Vec2, k: f32, s: &Sprite, time: f32) {
    let f = f32::from(s.strength.min(100)) / 100.;
    let d = Vec2::from_angle(f32::from(s.angle) * TAU / 65536.);
    let tint = s.tint;
    if s.shield != 0 {
        // The heavy attack converges from two wings. Q winds up around
        // the entire craft. Preserve the center and the dash meter below.
        let special = s.radius == 2;
        let origin = if special { c } else { c + d * 20. * k };
        let span = mc_render::tune!("overdrive.charge_size", 1.0).clamp(0.5, 2.);
        let distance = if special { 23. } else { 7. };
        let count = if special { 8 } else { 4 };
        for i in 0..count {
            let a = if special {
                i as f32 * TAU / 8. + time * 5.
            } else {
                d.to_angle() + if i < 2 { 1.4 } else { -1.4 } + (i % 2) as f32 * 0.38
            };
            let dir = Vec2::from_angle(a);
            let tip = origin + dir * (distance + (1. - f) * 25. * span) * k;
            ui.stroke(tip, tip + dir * 11. * k, 2.4 * k, rgb(tint, 0.8));
            ui.dot(tip, 2.8 * k, rgb(WHITE, 0.9));
        }
        if !special {
            ui.dot(origin, k * (5. + f * 10.), rgb(tint, 0.34));
            ui.dot(origin, k * (2. + f * 4.), rgb(WHITE, 0.96));
        }
    }
    // Recharge is on the lower arc. The upper arc is the active trigger.
    let start = PI * 1.18;
    let len = PI * 0.64;
    let r = 32. * k;
    ui.arc(c, r, start, start + len, 4. * k, rgb(0x041020, 0.8));
    let end = start + len * if s.shield != 0 { f } else { 1. - f };
    if end > start {
        ui.arc(c, r, start, end, 2.5 * k, rgb(tint, 0.96));
        ui.dot(c + Vec2::from_angle(end) * r, 2.1 * k, rgb(WHITE, 1.));
    }
}

pub(super) fn muzzle(ui: &mut Ui, c: Vec2, d: Vec2, radius: f32, weapon: u8, alpha: f32) {
    let tint = WEAPON_TINT[usize::from(weapon)];
    let nose = c + d * radius * (1.18 - 0.32 * alpha);
    let side = d.perp() * radius;
    let tip = nose + d * radius * (0.6 + alpha);
    match weapon {
        0 => {
            for sign in [-1., 1.] {
                let contact = nose + side * sign * 0.46;
                ui.triangle(contact, nose, tip, rgb(tint, 0.38 * alpha));
                ui.stroke(contact, tip, 1.8, rgb(WHITE, alpha));
            }
        }
        1 => {
            let r = radius * (0.23 + alpha * 0.36);
            ui.dot(nose, r, rgb(0x010716, alpha));
            ui.arc(nose, r, 0., TAU, 2.6, rgb(tint, alpha));
            for sign in [-1., 1.] {
                ui.stroke(
                    nose + side * sign * 0.56,
                    nose + side * sign * 1.2 * alpha,
                    1.8,
                    rgb(WHITE, alpha),
                );
            }
        }
        _ => {
            let a = d.to_angle() - 1.1;
            ui.arc(c, radius * (2.1 - alpha), a, a + 2.2, 3., rgb(tint, alpha));
        }
    }
}

// Recover around the reticle, keeping the white collision point unobscured.
// The segmented magazine, closing lens and twin vanes follow the same ticks
// as the HUD even if a faster cycle is picked mid-run.
pub(super) fn rearm(ui: &mut Ui, c: Vec2, k: f32, s: &Sprite) {
    let f = f32::from(s.strength.min(100)) * 0.01;
    let d = Vec2::from_angle(f32::from(s.angle) * TAU / 65536.);
    let span = mc_render::tune!("overdrive.charge_size", 1.).clamp(0.5, 2.);
    let start = PI * 1.16;
    let len = PI * 0.68;
    let r = 39. * k;
    ui.arc(c, r, start, start + len, 5. * k, rgb(0x041020, 0.86));
    let n = if s.tint == ARC_BLUE { MAGAZINE } else { 1 };
    for i in 0..n {
        let a = f32::from(i) / f32::from(n);
        let b = ((f32::from(i) + 0.86) / f32::from(n)).min(f);
        if a < b {
            ui.arc(
                c,
                r,
                start + a * len,
                start + if n == 1 { f } else { b } * len,
                3. * k,
                rgb(s.tint, 1.),
            );
        }
    }
    ui.dot(
        c + Vec2::from_angle(start + f * len) * r,
        2.4 * k,
        rgb(WHITE, 1.),
    );
    if s.tint == ANTIMATTER {
        let lens = c + d * k * 19.;
        let radius = (4. + 21. * (1. - f * f) * span) * k;
        ui.dot(lens, k * (2. + 5. * f), rgb(0x010919, 0.9));
        for i in 0..3 {
            let a = f * 3.2 + i as f32 * TAU / 3.;
            ui.arc(lens, radius, a, a + 1.45, 2. * k, rgb(s.tint, 0.94));
            ui.dot(
                lens + Vec2::from_angle(a) * radius,
                1.55 * k,
                rgb(WHITE, 1.),
            );
        }
    } else {
        for sign in [-1., 1.] {
            let side = d.perp() * sign;
            let p = c + side * (17. + 13. * (1. - f) * span) * k;
            let travel = if s.tint == ARC_BLUE {
                d * (9. * f - 5.)
            } else {
                side * 6.
            };
            ui.stroke(
                p - d * 8. * k,
                p + (travel + d * 5.) * k,
                2.4 * k,
                rgb(s.tint, 0.83),
            );
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn groups_only_consecutive_near_misses_and_keeps_the_awarded_score() {
        let mut a = NearMiss::default();
        let mut event = Sprite {
            radius: 2,
            angle: 25,
            ..Default::default()
        };
        a.add(100, &event);
        event.radius = 1;
        event.angle = 125;
        a.add(115, &event);
        assert_eq!((a.count, a.points), (3, 175));
        a.add(150, &event);
        assert_eq!((a.count, a.points), (1, 125));
    }
}
