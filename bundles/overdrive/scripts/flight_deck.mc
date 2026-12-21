// Gates remain built throughout the fight. The deck is a separate row of
// physical stands; only the local pilot's stock is presented in co-op.
extend Deck {
    update docks(f: ~RenderFrame, fx: ~Edits, book: @Blueprints, cam: @Camera,
        origin: Vec2, plane: f32, water: f32, unit: f32, time: f32) {
        let b = self.map;
        let h = self.pilots[self.local];
        let t = if self.reduced_motion { 0. } else { time };
        let open = b.phase == EXITS || (b.phase == STORE && h.shopping() && h.installing == 0);
        let market = b.phase == STORE && h.shopping();
        let at = |x: i32, y: i32| origin + Vec2::new((x - 800) as f32, (560 - y) as f32) * unit;
        // Sample slots in fixed order even when only one gate is active.
        for n in 0..6 {
            let gate = n < 3;
            let j = n % 3;
            let xy = at(GATE_X[j], if gate { GATE_Y } else { PAD_Y });
            if self.station_heights.len() == n {
                self.station_heights.push(call::<f32>(Request::Ground(xy)).max(water + 1.));
            }
        }
        let deck = self.station_heights[3..6].iter().copied().fold(water + 1., f32::max);
        if market {
            if let Some(bp) = book.unit_by_key("aster_wall") {
                // A continuous deck with paired guide lights on each seam.
                for j in 0..13 {
                    let q = at(320 + j * 80, PAD_Y).extend(deck + 0.6);
                    let yaw = 0.;
                    let r = 40. * unit;
                    fx.painted_model(f, UnitInstance {
                        unit_id: 0x0b000000 + j as u32,
                        blueprint: bp.id.0 as u32,
                        pos: q.to_array(), prev_pos: q.to_array(),
                        heading: yaw, prev_heading: yaw,
                        radius: bp.radius.to_f32(), health: 1., build: 1.,
                        ..Default::default()
                    }.with_scale(r / bp.radius.to_f32().max(0.1)),
                        Transform { scale: [1.05, 2.7, 0.12], ..Default::default() },
                        enamel(0x607e95, 0.67, 0.76));
                    for sign in [-1., 1.] {
                        let lamp = q + Vec3::new(0., sign * unit * 98., 3.);
                        disc(f, lamp, Vec3::X, 4. * unit, GOLD, 3., 0.94);
                    }
                }
            }
        }
        for n in 0..6 {
            let gate = n < 3;
            let j = n % 3;
            let pickup = !gate && !market;
            if gate && !b.gate(j) { continue; }
            if pickup && (!matches(b.phase, RECOVERY | STORE) || h.claimed != 0
                || h.calibrating() || h.installing != 0)
            {
                continue;
            }
            let sold = !gate && market && h.shop & (2 << j) != 0;
            let (key, kind) = if gate {
                let key = if b.flagship() { "aster_t2_transit_gate" }
                    else { ["aster_t1_transit_gate", "edict_t1_transit_gate", "regency_t1_transit_gate"][j] };
                (key, b.gates[j] as usize)
            } else if market {
                (["aster_t1_reclaimer", "aster_t1_air_factory", "aster_t2_aggregator"][j],
                    [13, 10, 18][j])
            } else if h.menu == 0 {
                if j != 1 { continue; }
                let key = match b.reward {
                    9 => "aster_energy_storage",
                    12 | 13 => "regency_t2_space_mender",
                    _ => "aster_materials_storage",
                };
                (key, b.reward as usize)
            } else if h.offers[j] < 0 {
                continue;
            } else if h.menu == 12 {
                (FRAMES[h.craft as usize], 11)
            } else {
                let s = CARDS[h.offers[j] as usize].owners[0];
                (PATRONS[s], s)
            };
            let Some(bp) = book.unit_by_key(key) else { continue };
            let hue = reward_color(kind);
            let mut z = if market && !gate { deck + 3. } else { self.station_heights[n] };
            let reveal = if pickup { self.arrival() } else { 1. };
            if reveal <= 0. { continue; }
            let xy = at(GATE_X[j], if gate { GATE_Y } else { PAD_Y });
            let radius = if gate { b.gate_radius() as f32 * 0.9 } else { 62. };
            let ratio = ((z - plane) / cam.distance).clamp(-0.1, 0.55);
            let base = xy.extend(plane).lerp(cam.eye(), ratio);
            if pickup {
                z += unit * (48. + 9. * (t * 2.5 + j as f32).sin());
            }
            let alpha = ((z - plane) / cam.distance).clamp(-0.1, 0.55);
            let pos = xy.extend(plane).lerp(cam.eye(), alpha);
            let scale = radius * unit * (1. - alpha) * reveal / bp.radius.to_f32().max(0.1);
            let angle = if pickup { -0.67 + t * 0.53 } else { -angles::FRAC_PI_2 };
            let dim = (gate && !open) || sold;
            let instance = UnitInstance {
                unit_id: 0x0c000000 + n as u32,
                blueprint: bp.id.0 as u32,
                owner_flags: if dim { 7 } else { [5, 2, 10][j] },
                pos: pos.to_array(), prev_pos: pos.to_array(), heading: angle, prev_heading: angle,
                radius: bp.radius.to_f32(), health: 1., build: 1., ..Default::default()
            }.with_scale(scale.max(0.05));
            let pose = if pickup {
                Transform::default().ypr(0., 17., 21. + 6. * (t * 1.9).sin())
            } else { Transform::default() };
            let paint = if dim { enamel(0x7a94a9, 0.55, 0.65) }
                else { enamel(hue, 0.47, 1.34) };
            fx.painted_model(f, instance, pose, paint);
            let k = 80 + n;
            if self.seen.len() <= k { self.seen.resize(k + 1, (-1, 0)); }
            let stamp = if gate { if open { 2 } else { 1 } }
                else { h.menu * 2000 + h.offers[j] + 2 };
            if self.seen[k].0 != stamp {
                self.seen[k] = (stamp, self.tick as i32);
                if !dim && !self.reduced_motion {
                    burst(fx, pos, hue, unit * (1. - alpha) * radius / 20., 1.1);
                }
            }
            if dim { continue; }
            let animated = 0.74 + 0.16 * (t * 4.).sin();
            ripple(f, base + Vec3::Z * 3., unit * (1. - ratio), radius * 1.13,
                if gate { -0.7 } else { 0.45 }, hue, animated);
            if pickup {
                for side in 0..3 {
                    let a = t * 1.8 + side as f32 * angles::TAU / 3.;
                    let radial = Vec2::from_angle(a).extend(0.);
                    let light = base.lerp(pos, 0.5) + radial * (unit * 65.);
                    disc(f, light, Vec3::Z.cross(radial), 5. * unit, hue, 3., 0.88);
                }
            }
        }
    }
}
