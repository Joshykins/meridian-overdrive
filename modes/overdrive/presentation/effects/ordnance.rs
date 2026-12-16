//! Native battle effects on the flight plane. The guest supplies the endpoints
//! and lifetime. Reprojecting a paused frame cannot restart a discharge.
use super::*;
use mc_view::scene::*;

fn fixed(p: Vec3) -> FxVec3 {
    FxVec3::new(Fx::from_f32(p.x), Fx::from_f32(p.y), Fx::from_f32(p.z))
}

fn round(finisher: bool) -> SalvoRound {
    SalvoRound {
        index: if finisher { 6 } else { 0 },
        of: 7,
        finisher,
    }
}

impl FlightFx {
    fn direction(self, s: &Sprite) -> Vec3 {
        let (sin, cos) = (self.yaw + f32::from(s.angle) * TAU / 65536.).sin_cos();
        Vec3::new(cos, -sin, 0.)
    }

    pub(super) fn casimir_wave(self, frame: &mut RenderFrame, s: &Sprite, centre: Vec3) {
        let radius = f32::from(s.radius.min(1500));
        let width = tune!("overdrive.surge_width", 1.).clamp(0.5, 2.);
        let glow = tune!("overdrive.casimir_glow", 1.).clamp(0., 2.);
        // The quad includes the light ahead of the rim on the inward leg.
        let extent = radius + 86. * width;
        frame.projectiles.push(
            ProjectileInstance {
                pos: centre.to_array(),
                prev_pos: centre.to_array(),
                size: extent * self.scale,
                aim: [extent, radius, width, glow],
                ..ProjectileInstance::default()
            }
            .pulse_ring(
                if s.shield == 0 { 1. } else { -1. },
                [0.025, 0.24, 1.0],
                [0.54, 0.85, 1.0],
            ),
        );
    }

    pub(super) fn blade(self, frame: &mut RenderFrame, s: &Sprite, head: Vec3) {
        let size = tune!("overdrive.blade_size", 1.).clamp(0.5, 1.75);
        let cast = s.kind == RECALL_FX;
        let spin = if s.kind == SEEKER {
            3.
        } else if !cast {
            1.
        } else if s.shield == 0 {
            2.
        } else {
            -2.
        };
        frame.projectiles.push(
            ProjectileInstance {
                prev_pos: (head - self.direction(s) * self.scale * 17.).to_array(),
                pos: head.to_array(),
                size: self.scale * size * if cast { 16. } else { 10. },
                ..ProjectileInstance::default()
            }
            .spinning_disc(
                spin,
                19.,
                [1., 0.012, 0.055],
                if s.kind == SEEKER {
                    [1., 1.35 / 3.8, 1.8 / 3.8]
                } else {
                    [1., 0.43, 0.5]
                },
            ),
        );
    }

    pub(super) fn skyfall(self, frame: &mut RenderFrame, s: &Sprite, head: Vec3) {
        // The guest supplies the tangent through the previous point on the lob.
        frame.projectiles.push(ProjectileInstance {
            prev_pos: (head - self.direction(s) * self.scale * 26.).to_array(),
            pos: head.to_array(),
            color: PROJECTILE_TRAIL,
            size: self.scale * 6.,
            look: [0., self.scale * 1.65],
            ..ProjectileInstance::default()
        });
    }

    pub(super) fn antimatter(self, frame: &mut RenderFrame, s: &Sprite, head: Vec3) {
        let heavy = s.shield != 0;
        let look = if heavy {
            PLASMA_LOOK_BOLIDE
        } else {
            PLASMA_LOOK_STREAK
        };
        let size = tune!("overdrive.antimatter_size", 1.).clamp(0.5, 2.);
        // Missile look selects both passes (opaque black heart, additive rim)
        // and the renderer's persistent crackle, wake and travelling light.
        frame.projectiles.push(ProjectileInstance {
            prev_pos: (head - self.direction(s) * (34. * self.scale)).to_array(),
            pos: head.to_array(),
            color: PROJECTILE_MISSILE,
            // Negative requests a short arena cap. Native RTS wakes stay unchanged.
            wake: -tune!("overdrive.antimatter_wake", 0.13).clamp(0.06, 0.3)
                * if heavy { 1.4 } else { 1. },
            size: self.scale * size * if heavy { 8.5 } else { 6.5 },
            look: [1. + 2. * look as f32, 0.],
            ..ProjectileInstance::default()
        });
    }

    pub(super) fn lens(self, frame: &mut RenderFrame, s: &Sprite, pos: Vec3, heavy: bool) {
        let Some(blueprint) = self.reprisal else {
            return;
        };
        let d = self.direction(s);
        frame.events.push(SimEvent::ShotFired {
            pos: fixed(pos + d * 17. * self.scale),
            vel: fixed(d * 34. * self.scale),
            travel: FxVec3::ZERO,
            color: WeaponColor::Blue,
            owner: 0,
            blueprint,
            weapon: 0,
            gun: 0,
            round: round(heavy),
        });
    }

    pub(super) fn casimir_hit(self, frame: &mut RenderFrame, s: &Sprite, pos: FxVec3) -> bool {
        let Some(blueprint) = self.reprisal else {
            return false;
        };
        let heavy = s.shield == HEAVY_HIT_FX;
        frame.events.push(SimEvent::Impact {
            pos,
            target_motion: FxVec3::ZERO,
            splash: Fx::from_f32(self.scale * if heavy { 48. } else { 12. }),
            color: WeaponColor::Blue,
            after: Fx::ZERO,
            on_unit: true,
            on_shield: false,

            blueprint,
            weapon: 0,
            round: round(heavy),
            shards: 1,
        });
        true
    }

    pub(super) fn arc(self, frame: &mut RenderFrame, s: &Sprite, origin: Vec3, budget: &mut usize) {
        let length = f32::from(s.radius.min(1500));
        if length < 1. {
            return;
        }
        let dir = self.direction(s);
        let side = Vec3::Z.cross(dir);
        let finisher = s.shield == 2;
        let n = ((length / 21.).ceil() as usize)
            .clamp(1, 64)
            .min((*budget).max(1));
        *budget = budget.saturating_sub(n);
        let width = tune!("overdrive.arc_width", 1.32).clamp(0.45, 2.)
            * self.scale
            * if finisher { 5.4 } else { 2.9 };
        let age = 1. - f32::from(s.strength.min(100)) * 0.01;
        let seed = f32::from(s.angle) * 0.037 + (self.time * 60. - age * 6.).round() * 1.83;
        // Electric-bore strokes have soft end caps and fade in the HDR pass.
        let mut stroke = |a: Vec3, b: Vec3, weight: f32| {
            frame.projectiles.push(ProjectileInstance {
                prev_pos: a.to_array(),
                pos: b.to_array(),
                color: PROJECTILE_FADE_BEAM | 3,
                size: width * weight,
                wake: self.time - age * 0.1,
                plasma: 0.1,
                aim: [0., 0., 0., weight],
                ..ProjectileInstance::default()
            });
        };
        let mut start = origin;
        for i in 1..=n {
            let t = i as f32 / n as f32;
            let noise = (i as f32 * 17.79 + seed).sin() + 0.51 * (i as f32 * 5.123 - seed).sin();
            let bend = if i == n {
                0.
            } else {
                noise * (t * std::f32::consts::PI).sin() * 6.5
            };
            let end = origin + (dir * (length * t) + side * bend) * self.scale;
            stroke(start, end, if s.shield == 0 { 0.62 } else { 1. });
            if i % 7 == 3 && i + 2 < n && *budget >= 2 {
                let elbow = end + (dir * 14. + side * (noise * 15.)) * self.scale;
                stroke(end, elbow, 0.48);
                stroke(
                    elbow,
                    elbow + (dir * 22. - side * (noise * 5.)) * self.scale,
                    0.32,
                );
                *budget -= 2;
            }
            start = end;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn antimatter_uses_native_streak_bolide_and_casimir_impact() {
        let mut frame = RenderFrame::default();
        let flight = FlightFx {
            reprisal: Some(BlueprintId(14)),
            steps: 1,
            scale: 0.25,
            ..Default::default()
        };
        let light = Sprite {
            kind: BOLT,
            tint: ANTIMATTER,
            ..Sprite::default()
        };
        let heavy = Sprite { shield: 1, ..light };
        let hit = Sprite {
            kind: BURST,
            shield: HEAVY_HIT_FX,
            radius: 26,
            ..light
        };
        let sprites = [light, heavy, hit];
        populate(&mut frame, &sprites, |_| Vec3::X, flight);
        for (p, look) in frame
            .projectiles
            .iter()
            .zip([PLASMA_LOOK_STREAK, PLASMA_LOOK_BOLIDE])
        {
            assert_eq!(p.color, PROJECTILE_MISSILE);
            assert_eq!(p.look[0], 1. + 2. * look as f32);
            assert_eq!(p.pos, Vec3::X.to_array());
        }
        assert_eq!(frame.projectiles.len(), 2);
        assert!(
            matches!(frame.events.as_slice(), [SimEvent::Impact { round, .. }] if round.finisher)
        );
        populate(
            &mut frame,
            &sprites,
            |_| Vec3::X,
            FlightFx { steps: 0, ..flight },
        );
        assert!(frame.events.is_empty());
    }

    #[test]
    fn casimir_tracks_the_damage_radius_even_when_paused() {
        let mut frame = RenderFrame::default();
        for (shield, direction) in [(0, 1.), (1, -1.)] {
            let wave = Sprite {
                kind: SURGE_FX,
                tint: ANTIMATTER,
                radius: 420,
                shield,
                ..Sprite::default()
            };
            for steps in [1, 0] {
                let flight = FlightFx {
                    steps,
                    scale: 0.25,
                    ..Default::default()
                };
                populate(&mut frame, &[wave], |_| Vec3::Y, flight);
                assert_eq!(frame.projectiles.len(), 1);
                let rim = frame.projectiles[0];
                assert_eq!(rim.pos, Vec3::Y.to_array());
                assert_eq!(rim.aim[1], 420.);
                assert!(rim.aim[0] > rim.aim[1]);
                assert_eq!(rim.size, rim.aim[0] * flight.scale);
                assert_eq!(rim.look[1], direction);
                assert!(frame.events.is_empty());
            }
        }
    }

    #[test]
    fn arcs_stay_on_target_and_crown_reverses_on_recall() {
        let mut frame = RenderFrame::default();
        let flight = FlightFx {
            time: 4.,
            scale: 0.25,
            ..Default::default()
        };
        let beam = Sprite {
            kind: ARC,
            strength: 50,
            radius: 400,
            angle: 16384,
            ..Sprite::default()
        };
        let blade = Sprite {
            kind: RECALL_FX,
            ..Sprite::default()
        };
        populate(
            &mut frame,
            &[beam, blade, Sprite { shield: 1, ..blade }],
            |_| Vec3::ZERO,
            flight,
        );
        let n = frame.projectiles.len();
        assert!(n > 4);
        let last = frame.projectiles[n - 3];
        assert_eq!(last.color, PROJECTILE_FADE_BEAM | 3);
        assert!(Vec3::from(last.pos).distance(Vec3::NEG_Y * 100.) < 0.001);
        assert!((last.wake - 3.95).abs() < 0.001);
        assert_eq!(frame.projectiles[n - 2].look[1], 2.);
        assert_eq!(frame.projectiles[n - 1].look[1], -2.);
    }
}
