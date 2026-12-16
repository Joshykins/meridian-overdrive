//! Small, repeatable silhouettes. Coordinates are local to a 40-unit seal.
//! Keep the outline legible at rest, with movement showing how the effect fires.
use super::*;
use std::f32::consts::PI;

struct Pen<'a, 'b> {
    ui: &'a mut Ui<'b>,
    center: Vec2,
    scale: f32,
    tint: u32,
}

impl Pen<'_, '_> {
    fn at(&self, x: f32, y: f32) -> Vec2 {
        self.center + Vec2::new(x, y) * self.scale
    }
    fn path(&mut self, points: &[(f32, f32)]) {
        for pair in points.windows(2) {
            let [(x, y), (u, v)] = pair else {
                unreachable!()
            };
            self.ui.stroke(
                self.at(*x, *y),
                self.at(*u, *v),
                2.7 * self.scale,
                rgb(WHITE, 1.),
            );
        }
    }
    fn arc(&mut self, r: f32, a: f32, span: f32) {
        self.ui.arc(
            self.center,
            r * self.scale,
            a,
            a + span,
            2.3 * self.scale,
            rgb(self.tint, 1.),
        );
    }
    fn light(&mut self, x: f32, y: f32, r: f32) {
        let p = self.at(x, y);
        self.ui.dot(p, r * self.scale * 2.3, rgb(self.tint, 0.27));
        self.ui.dot(p, r * self.scale, rgb(WHITE, 1.));
    }
    fn rays(&mut self, n: usize, from: f32, to: f32, a: f32, span: f32) {
        for i in 0..n {
            let d = Vec2::from_angle(a + span * i as f32 / n as f32);
            self.ui.stroke(
                self.center + d * (from * self.scale),
                self.center + d * (to * self.scale),
                2.5 * self.scale,
                rgb(self.tint, 1.),
            );
            self.light(d.x * to, d.y * to, 1.45);
        }
    }
    fn cross(&mut self, x: f32, y: f32, r: f32) {
        for d in [Vec2::X, Vec2::Y] {
            let p = self.at(x, y);
            self.ui.stroke(
                p - d * r * self.scale,
                p + d * r * self.scale,
                r * 0.61 * self.scale,
                rgb(WHITE, 1.),
            );
        }
    }
    fn bolt(&mut self, x: f32, y: f32, r: f32) {
        self.path(&[
            (x + r * 0.38, y - r),
            (x - 0.41 * r, y + 0.04 * r),
            (x + 0.38 * r, y - 0.04 * r),
            (x - r * 0.38, y + r),
        ]);
    }
}

pub(super) fn draw(ui: &mut Ui, center: Vec2, radius: f32, id: u8, tint: u32, time: f32) {
    let mut p = Pen {
        ui,
        center,
        scale: radius / 20.,
        tint,
    };
    let phase = time.fract();
    let wave = (time * TAU).sin();
    let turn = time * 2.;
    match id {
        // Arbalest. A traveling link, a fork, a storm and a discharge.
        1 => {
            let nodes = [(-15., 8.), (-5., -9.), (5., 6.), (15., -8.)];
            p.path(&nodes);
            for (i, (x, y)) in nodes.into_iter().enumerate() {
                p.light(x, y, if (phase * 4.) as usize == i { 4. } else { 2.4 });
            }
        }
        2 => {
            p.path(&[(0., 17.), (0., 4.), (-13., -3.), (-9., -6.), (-15., -13.)]);
            p.path(&[(0., 4.), (13., -3.), (9., -6.), (15., -13.)]);
            p.light(0., 4., 3. + wave);
        }
        3 => {
            for i in -1..=1 {
                p.bolt(
                    i as f32 * 12.,
                    (i as f32 * 2. + time * 6.).sin() * 3.,
                    if i == 0 { 15. } else { 9. },
                );
            }
        }
        4 => {
            p.bolt(1., 0., 13.);
            p.rays(6, 14., 18. + wave, turn, TAU);
        }
        // Engineer. Added plating, graze repair, healing pulse and insulation.
        5 => {
            p.cross(0., -5., 10.);
            for y in [6., 12.] {
                p.path(&[(-13., y - wave), (0., y + 5. - wave), (13., y - wave)]);
            }
        }
        6 => {
            p.cross(0., 0., 7.);
            p.arc(14., turn, 4.6);
            p.light(turn.cos() * 14., turn.sin() * 14., 3.);
        }
        7 => {
            p.cross(0., 0., 8. + wave);
            p.arc(11. + 8. * phase, 0., TAU);
            p.arc(11. + 8. * (phase + 0.5).fract(), 0., TAU);
        }
        8 => {
            p.path(&[
                (-13., -10.),
                (0., -15.),
                (13., -10.),
                (11., 5.),
                (0., 16.),
                (-11., 5.),
                (-13., -10.),
            ]);
            p.bolt(0., -1., 7. + wave);
        }
        // Testudo. Traveling shield, deflection, dome and orbital guard.
        9 => {
            for x in [-9., -2., 5.] {
                p.path(&[(x + wave, -13.), (x + 9. + wave, 0.), (x + wave, 13.)]);
            }
            p.arc(18., -0.69, 1.38);
        }
        10 => {
            p.path(&[(-15., -12.), (5., 0.), (-15., 12.)]);
            p.path(&[(11., -13.), (7., 13.)]);
            p.light(5. - 20. * phase, 12. * phase, 3.);
        }
        11 => {
            p.arc(16., PI, PI);
            p.arc(10. + wave, PI, PI);
            p.path(&[(-18., 2.), (18., 2.), (0., 14.), (-18., 2.)]);
        }
        12 => {
            p.arc(15., -turn, 5.3);
            p.light(15. * turn.cos(), -15. * turn.sin(), 4.);
            p.path(&[(-7., 0.), (0., -7.), (7., 0.), (0., 7.), (-7., 0.)]);
        }
        // Verdict. Execution reticle, impact, amplification and piercing force.
        13 => {
            p.arc(12., turn, PI);
            p.rays(4, 9., 18., 0., TAU);
            p.path(&[(-5., -4.), (0., 3. + wave), (5., -4.)]);
        }
        14 => {
            p.path(&[(-14., -12.), (0., 2.), (14., -12.)]);
            p.path(&[(0., -17. + 4. * phase), (0., 2.)]);
            p.rays(5, 7., 14. + 2. * wave, 0.25, PI);
        }
        15 => {
            p.light(-10., 0., 4.);
            for r in [6., 12., 18.] {
                p.arc(r, -1.1 - wave * 0.12, 2.2 + wave * 0.24);
            }
        }
        16 => {
            p.path(&[(-17., 0.), (15., 0.), (1., -11.), (1., 11.), (15., 0.)]);
            p.light(phase * 17. - 17., 0., 2.6);
        }
        // Censor. Split volley, rapid fire, fan and starburst.
        17 => {
            for y in [-14., 0., 14.] {
                p.path(&[(-16., 0.), (-4., 0.), (12., y)]);
                p.light(-4. + 16. * phase, y * phase, 2.4);
            }
        }
        18 => {
            for y in [-8., 0., 8.] {
                let x = 26. * (phase + y * 0.04).rem_euclid(1.) - 9.;
                p.path(&[(x - 8., y), (x, y)]);
                p.light(x, y, 2.);
            }
        }
        19 => {
            p.rays(5, 3., 16. + wave, -PI * 0.86, PI * 0.9);
            p.path(&[(-8., 6.), (0., 12.), (8., 6.)]);
        }
        20 => {
            p.rays(10, 6., 16. + wave * 2., turn, TAU);
            p.arc(4., 0., TAU);
        }
        // Witness. Fourth shot, near miss, accelerated reload and charge.
        21 => {
            for i in 0..4 {
                let x = -12. + 8. * i as f32;
                let h = if (phase * 4.) as usize == i { 15. } else { 5. };
                p.path(&[(x, 9.), (x, -h)]);
                p.light(x, -h, 2.2);
            }
        }
        22 => {
            p.light(0., 0., 4.);
            let y = 30. * phase - 15.;
            for d in [-1., 1.] {
                p.path(&[(d * 13., -13.), (d * 8., 0.), (d * 13., 13.)]);
                p.light(d * (8. + y.abs() / 3.), d * y, 2.4);
            }
        }
        23 => {
            for a in [turn, turn + PI] {
                p.arc(15., a, 2.3);
            }
            p.path(&[(0., -9.), (0., 0.), (7., 3.)]);
        }
        24 => {
            p.bolt(0., 0., 10.);
            for i in 0..8 {
                p.arc(
                    16.,
                    i as f32 * PI / 4.,
                    if i as f32 <= phase * 8. { 0.63 } else { 0.15 },
                );
            }
        }
        // Outrider. Slipstream, bursts in the wake, wind and dash recharge.
        25 => {
            for i in [-1., 1.] {
                p.path(&[(-17., i * 8.), (-5., i * 8.), (3., 0.), (15., 0.)]);
            }
            p.light(phase * 12. + 3., 0., 3.);
        }
        26 => {
            for i in 0..3 {
                let x = 12. * (i as f32 - 1.);
                p.light(x, 0., 2.);
                let d = 4. + 7. * (phase + i as f32 * 0.32).fract();
                for s in [-1., 1.] {
                    p.path(&[(x, s * d), (x - 4., s * (d + 4.))]);
                }
            }
        }
        27 => {
            for i in -1..=1 {
                let y = 8. * i as f32;
                let x = if i == 0 { 16. } else { 9. };
                p.path(&[(-15. + wave * 2., y), (x - 4., y), (x, y - 4.)]);
            }
        }
        28 => {
            p.arc(16., 0.3 + phase, 3.8);
            p.path(&[(-8., -6.), (9., -6.), (2., -13.), (9., -6.), (2., 1.)]);
            p.light(11., 8., 3.);
        }
        // Brazier. Protective nova, blast, delayed echo and dash flare.
        29 => {
            p.rays(12, 12., 16. + wave * 2., -turn, TAU);
            p.path(&[
                (-6., -5.),
                (6., -5.),
                (5., 2.),
                (0., 7.),
                (-5., 2.),
                (-6., -5.),
            ]);
        }
        30 => {
            p.rays(6, 5. + phase * 5., 17., PI / 6., TAU);
            p.light(0., 0., 4. - wave);
        }
        31 => {
            for lag in [0., 0.32] {
                let r = 5. + 13. * (phase + lag).fract();
                p.arc(r, 0., TAU);
                p.rays(4, r - 2., r, lag * PI, TAU);
            }
        }
        32 => {
            p.rays(8, 4., 12. + wave, turn, TAU);
            p.path(&[(-17., -4.), (-5., -4.), (-2., 0.), (-5., 4.), (-17., 4.)]);
        }
        // Glaive. A vortex, a breaking wave, a ripple and a frozen clock.
        33 => {
            for i in 0..3 {
                let a = turn + i as f32 * TAU / 3.;
                for j in 0..8 {
                    p.arc(5. + j as f32 * 1.65, a + j as f32 * 0.36, 0.4);
                }
            }
        }
        34 => {
            p.path(&[
                (-16., 6.),
                (-10., 6.),
                (-3., -7.),
                (5., -12.),
                (14., -8.),
                (7., -6.),
                (4., 1.),
                (10., 6.),
                (16., 6.),
            ]);
            p.light(13. - 9. * phase, -10. - 6. * wave, 2.);
        }
        35 => {
            p.arc(17., 0., PI);
            p.arc(12., 0., PI);
            p.path(&[(-13., -3.), (13., -3.)]);
            p.light(0., -14. + phase * 9., 3.);
        }
        36 => {
            p.arc(16., turn, 2.7);
            p.arc(16., turn + PI, 2.7);
            for x in [-4., 4.] {
                p.path(&[(x, -8.), (x, 8.)]);
            }
        }
        _ => {}
    }
}
