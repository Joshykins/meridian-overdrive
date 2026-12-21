// Project everything along the camera ray. A wave of radius 184 covers
// the same points as the simulation, even on the high escarpments.
struct FlightPlane [copy] {
    origin: Vec3,
    unit: f32,
    time: f32,
    tick: u32,
    calm: bool,
}
fn foe(kind: i32) -> bool {
    matches(kind, 0..=14 | 50..=55 | 57..=59 | 66)
}
fn major_impact(kind: i32) -> bool {
    matches(kind, 33 | 48 | 49 | 62 | 64 | 65)
}
fn in_air(kind: i32, region: i32) -> bool {
    matches(kind, 6 | 9 | 10 | 17 | 18 | 54 | 55 | 66) || (kind == 11 && region != 3)
}
fn direction(angle: i32) -> Vec3 {
    Vec2::from_angle(-(angle as f32) * angles::TAU / 65536.).extend(0.)
}
fn burst(fx: ~Edits, center: Vec3, tint: u32, scale: f32, amount: f32) {
    if fx.effects.len() >= 128 { return; }
    let key = match tint {
        0xff5245 | 0xff415b | 0xff635f | 0xff5039 | 0xff5577 | 0xff9653 | RED => "impact",
        0xff9257 | GOLD | 0xffdc59 | 0xffd05f | 0xffa445 | 0xffcf7e | 0xff8354 => "gold",
        0x5defd0 | 0x49ffb2 | 0x64ff9d | 0x93ffdd => "wake",
        0xff3874 => "plasma",
        _ => match PAINT.iter().position(|@c| c == tint) {
            Some(i) => ["guard", "arc", "flame", "fuse", "focus", "blade", "well", "drift", "swarm"][i],
            None => "rail",
        },
    };
    fx.effect(key, center.to_array(), scale.clamp(0.03, 12.), amount);
}
extend FlightPlane {
    consume at(x: i32, y: i32) -> Vec3 {
        self.origin + Vec3::new((x - 800) as f32, (560 - y) as f32, 0.) * self.unit
    }
    consume beam(f: ~RenderFrame, a: Vec3, b: Vec3, width: f32, laser: bool, strength: f32) {
        if a.distance_squared(b) < 0.01 { return; }
        // The laser shader raises the remaining lifetime to 2.5. Pass its
        // inverse here so the warning retains a readable line at low gains.
        let life = if laser { strength.powf(0.4) } else { strength };
        f.projectiles.push(ProjectileInstance {
            prev_pos: a.to_array(), pos: b.to_array(),
            color: PROJECTILE_FADE_BEAM | if laser { 1 } else { 3 },
            size: width * self.unit, wake: self.time - (1. - life) * 0.34,
            plasma: 0.34, aim: [0., 0., 0., width.min(1.)],
            ..Default::default()
        });
    }
    consume field(f: ~RenderFrame, v: Glyph) {
        let q = self.at(v.x, v.y);
        let r = v.r as f32;
        let tint = v.tint;
        let t = if self.calm { 0. } else { self.time };
        let d = direction(v.angle);
        match v.kind {
            19..=22 | 56 => ordnance(f, q, d, self.unit, v),
            23 => {
                let end = self.at(v.r, v.aux);
                if tint == 0xff635f {
                    // Reserve the broken sight line for ordinary volleys.
                    let delta = end - q;
                    let steps = ((delta.length() / self.unit / 48.) as i32).clamp(1, 25);
                    for j in 0..steps {
                        let k = (j as f32 + (t * 4.).fract()) / steps as f32;
                        self.beam(f, q + delta * k, q + delta * (k + 0.42 / steps as f32).min(1.),
                            2.4, true, 0.48);
                    }
                    disc(f, q, (end - q).normalize_or_zero(), self.unit * 7., tint, 3., 0.78);
                } else {
                    self.beam(f, q, end, 3., false, 0.83);
                    disc(f, end, (end - q).normalize_or_zero(), self.unit * 9., tint, 3., 1.);
                }
            }
            25 => disc(f, q, Vec3::Y, self.unit * 12., tint, 2., 0.95),
            26 | 27 | 28 | 29 | 60 => {
                let hot = v.kind == 29;
                let count = if hot { 6 } else { 9 };
                ripple(f, q, self.unit, r, if v.kind == 26 { -0.51 } else { 0.57 }, tint, 0.86);
                let span = if hot { (v.aux as f32 / 40.).min(1.) } else { 0.6 };
                for j in 0..count {
                    let a = t * if hot { 3. } else { 1.1 } + angles::TAU * j as f32 / count as f32;
                    let path = Vec2::from_angle(a).extend(0.);
                    let drift = if hot { span } else { span + 0.2 * (j as f32 * 2. + t * 4.).sin() };
                    let pos = q + path * (r * self.unit * drift);
                    disc(f, pos, if v.kind == 27 { Vec3::Y } else { Vec3::Z.cross(path) },
                        self.unit * if hot { 6. } else { 10. }, tint, 3., 0.72);
                }
                if hot {
                    ripple(f, q, self.unit, r * span, -0.36, tint, 0.8);
                }
            }
            LANCE_LOCK => {
                let end = self.at(v.r, v.aux);
                let charge = 1. - v.id as f32 / LANCE_TICKS as f32;
                let focus = charge * charge;
                let axis = (end - q).normalize_or_zero();
                disc(f, q, axis, self.unit * (12. + 19. * focus), tint, 3., 0.85 + focus);
                if !self.calm {
                    ripple(f, q, self.unit, 51. - charge * 37., -0.48, tint, 0.9);
                }
            }
            45 => {
                let fade = (v.id as f32 / 9.).min(1.);
                let end = self.at(v.r, v.aux);
                let tail = end.lerp(q, fade);
                for sign in [-1., 1.] {
                    let flank = Vec3::Z.cross(d) * (sign * self.unit * 14.);
                    let fin = end + flank;
                    self.beam(f, tail + flank * 0.35, fin, 2.7 * fade, false, fade);
                    for k in 0..5 {
                        disc(f, fin.lerp(tail + flank * 0.35, k as f32 / 5.),
                            d, self.unit * (8. - k as f32), tint, 3., fade * 0.67);
                    }
                }
            }
            46 => {
                let special = v.aux >= 3;
                let fade = v.id as f32 / if special { 8. } else { 5. };
                let tint = if v.r == 125 { GOLD } else { tint };
                if v.aux == 4 {
                    ripple(f, q, self.unit, 196. * (1. - 0.83 * fade), 0.84, tint, 1.45 * fade);
                } else {
                    let tip = q + d * (self.unit * 28.);
                    disc(f, tip, d, self.unit * (7. + r * 0.095) * fade, tint, 3., 1.1);
                    if special || v.r == 125 {
                        ripple(f, tip, self.unit, 88. - fade * 60., 0.54, tint, fade);
                    }
                }
            }
            61 => ripple(f, q, self.unit, r, 1.22, tint, 1.5),
            _ => {}
        }
    }
    consume release(f: ~RenderFrame, fx: ~Edits, v: Glyph, sent: u32) {
        let p = self.at(v.x, v.y);
        let t = self.tick.saturating_sub(v.id as u32);
        let fade = 1. - t as f32 / flash_ticks(v.kind) as f32;
        let fresh = v.id as u32 > sent;
        let calm = if self.calm { 0.58 } else { 1. };
        match v.kind {
            48 => {
                // The entire strip hits at once. Split the edge light off
                // the core, then let the shock fronts roll out and decay.
                let a = self.at(v.x, NORTH);
                let b = self.at(v.x, SOUTH);
                let r = v.r as f32;
                self.beam(f, a, b, 1.85 * r, true, 0.72 * fade);
                for side in [-1., 1.] {
                    let spread = if self.calm { 1. } else { 1. + (1. - fade) * 0.65 };
                    let edge = Vec3::X * (self.unit * side * r);
                    self.beam(f, a + edge * spread, b + edge * spread, 7., true, 0.78 * fade);
                    if !self.calm {
                        // A connected arc fractures inside each rail. Keep its
                        // bends tied to this strike as the channel collapses.
                        let seed = v.x as f32 * 0.21 + side * 3.7;
                        let mut prev = a + edge;
                        for j in 1..=32 {
                            let bend = 0.61 + 0.37 * (seed + j as f32 * 2.47).sin();
                            let next = a.lerp(b, j as f32 / 32.) + edge * (bend * fade);
                            self.beam(f, prev, next, 6., true, 0.91 * fade);
                            prev = next;
                        }
                    }
                }
                if fresh {
                    for j in 0..8 {
                        let y = NORTH + (2 * j + 1) * (SOUTH - NORTH) / 16;
                        let x = v.x + (j % 2 * 2 - 1) * v.r / 2;
                        burst(fx, self.at(x, y), v.tint, self.unit * 3.4, calm);
                    }
                }
            }
            62 => {
                let end = self.at(v.r, v.aux);
                self.beam(f, p, end, 2. * LANCE_RADIUS as f32, true, fade);
                self.beam(f, p, end, 10., true, fade);
                for q in [p, end] {
                    let flare = Vec3::X * (self.unit * 48. * fade);
                    self.beam(f, q - flare, q + flare, 8., true, fade);
                    if fresh { burst(fx, q, v.tint, self.unit * 2.6, calm); }
                }
                let radius = if self.calm { 33. } else { 22. + 64. * (1. - fade) };
                ripple(f, end, self.unit, radius, 0.68, v.tint, 1.45 * fade);
            }
            49 | 64 => {
                let r = v.r as f32;
                ripple(f, p, self.unit, r, 0.8, v.tint, 1.6 * fade);
                if fresh { burst(fx, p, v.tint, r * self.unit / 25., calm * 1.7); }
            }
            _ if fresh => {
                let tint = if v.kind == 46 && v.r == 125 { GOLD } else { v.tint };
                let r = match v.kind {
                    33 => 71.,
                    45 => 35.,
                    46 => if v.aux >= 3 || v.r == 125 { 48. } else { 21. },
                    47 => 16.,
                    65 => 128.,
                    _ => v.r as f32,
                };
                let center = if v.kind == 46 && v.aux != 4 {
                    p + direction(v.angle) * self.unit * 27.
                } else { p };
                burst(fx, center, tint, r * self.unit / 25., calm);
            }
            _ => {}
        }
    }
}
fn flash_ticks(kind: i32) -> u32 {
    match kind { 48 => 13, 62 => 11, _ => 7 }
}
extend Deck {
    update collect_flashes() {
        if self.seen.len() < 72 { self.seen.resize(72, (-1, 0)); }
        // Preserve landed shots across coalesced simulation steps. Draw their
        // short afterglows even when the release was between display frames.
        let now = self.tick;
        let sent = self.drawn_tick;
        self.flashes.retain(|v| now.wrapping_sub(v.id as u32) < flash_ticks(v.kind)
            && (v.id as u32 > sent || matches(v.kind, 48 | 49 | 62 | 64)));
        for @v in @self.objects {
            if foe(v.kind) || v.kind == 17 {
                let j = v.id as usize + if v.kind == 17 { 64 } else { 0 };
                if j >= self.seen.len() { self.seen.resize(j + 1, (-1, 0)); }
                if self.seen[j].0 != v.kind {
                    self.seen[j] = (v.kind, self.tick as i32);
                }
            }
            if v.kind == 33 && (v.id as usize) < self.seen.len() {
                self.seen[v.id as usize].0 = -1;
            }
            // A port's native turret stays on the ship as a burnt mount,
            // so play its own explosion where a normal wreck would fall.
            let port = v.kind == 33 && v.aux == 12;
            let cap = if major_impact(v.kind) { 256 } else { 192 };
            if self.flashes.len() < cap && (port || matches(v.kind, 24 | 47..=49 | 62 | 64)
                || (v.kind == 45 && v.id == 14)
                || (v.kind == 46 && v.id == if v.aux >= 3 { 8 } else { 5 }))
            {
                self.flashes.push(Glyph { id: self.tick as i32, ..v });
            }
        }
    }
}
