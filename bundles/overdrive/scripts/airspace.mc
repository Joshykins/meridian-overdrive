const TYPES: [literal; 14] = [
    "t2_power",
    "t2_land_factory",
    "t2_air_factory",
    "t2_radar",
    "t2_aa",
    "t1_engineer",
    "t1_interceptor",
    "t2_hover",
    "t1_attack_boat",
    "t2_interceptor",
    "t3_strategic_bomber",
    "t4_dreadnought",
    "t2_aa",
    "t2_power",
];
const FLAGS: [literal; 5] = [
    "aster_t4_dreadnought",
    "aster_t4_frigate",
    "regency_t4_space_battlecruiser",
    "aster_t3_battleship",
    "edict_t4_space_dreadnought",
];
const TAGS: [literal; 15] = [
    "Power",
    "Factory",
    "Hangar",
    "Radar",
    "Flak",
    "Repair",
    "Patrol",
    "Cargo",
    "Escort",
    "Ace",
    "Experimental",
    "Flagship",
    "Gun",
    "Reactor",
    "Ediction",
];
fn ring(ui: ~Ui, q: Vec2, r: f32, tint: u32, a: f32) {
    ui.arc(q, r, 0., angles::TAU, 2., rgb(tint, a));
}
fn foe_model(b: Brief, kind: i32) -> String {
    let line = ["aster", "edict", "regency"][b.faction as usize];
    match kind {
        6 if b.faction != 0 => format("{line}_t1_fighter"),
        7 if b.faction == 2 => "regency_t2_mobile_reclaimer".into(),
        11 => FLAGS[b.region as usize].into(),
        12 => format("{line}_t2_point_defense"),
        14 => "edict_t4_ediction_field".into(),
        50 => format("{line}_wall"),
        51 => format("{line}_t3_point_defense"),
        52 => "aster_t2_missile_ship".into(),
        53 => format("{line}_t2_destroyer"),
        54 => "aster_t1_interceptor".into(),
        55 if b.faction == 2 => "regency_t3_assault_aircraft".into(),
        55 => format("{line}_t2_gunship"),
        57 => if b.faction == 2 { "regency_t4_strider" } else { "edict_t4_assault_walker" }.into(),
        58 => format("{line}_t3_battleship"),
        59 => if b.faction == 2 { "regency_t3_carrier" } else { "aster_t3_carrier" }.into(),
        66 => ["aster_t2_corvette", "edict_t3_corvette", "regency_t2_space_frigate"][b.faction as usize].into(),
        _ => format("{}_{}", line, TYPES[kind.min(13) as usize]),
    }
}
fn foe_label(kind: i32) -> literal {
    if kind == 66 { return "Frigate"; }
    if kind <= 14 { return TAGS[kind as usize]; }
    ["Wall", "Lance", "Corvette", "Destroyer", "Shrike", "Gunship", "Missile", "Walker",
        "Cruiser", "Carrier"][(kind - 50) as usize]
}
extend Deck {
    query aftermath(
        frame: ~RenderFrame,
        book: @Blueprints,
        cam: @Camera,
        origin: Vec2,
        unit: f32,
        plane: f32,
        water: f32,
        clearance: f32,
    ) {
        for (index, @(v, start)) in self.losses.iter().enumerate() {
            let civil = v.kind == 44;
            // Dead battery ports move with the capital hull (glyph 35).
            if !civil && v.aux == 12 { continue; }
            let key = if civil {
                CIVIC[self.map.faction as usize][v.aux as usize].to_owned()
            } else {
                foe_model(self.map, v.aux)
            };
            if civil && self.drawn_tick >= start {
                continue;
            }
            let Some(bp) = book.unit_by_key(@key)
                .or_else(|| book.unit_by_key(@format("aster_{}", TYPES[v.aux.min(13) as usize])))
            else {
                continue;
            };
            let air = !civil && in_air(v.aux, self.map.region);
            let angle = -(v.angle as f32) * angles::TAU / 65536.;
            let age = self.tick.saturating_sub(start);
            let duration = if v.aux == 11 { 48 } else { 19 };
            let t = if air { (age as f32 / duration as f32).min(1.) } else { 0. };
            let mut q = Vec2::new(v.x as f32, v.y as f32);
            if air && v.aux != 11 {
                q += Vec2::from_angle(-angle) * (t * 64.);
            }
            let q = origin + (q - Vec2::new(800., 560.)) * Vec2::new(unit, -unit);
            let ground = call::<f32>(Request::Ground(q)).max(water);
            let altitude = if air {
                let top = plane + clearance + if v.aux == 11 { 50. } else { 64. };
                top + (ground - top) * t * t
            } else {
                ground
            };
            let z = ((altitude - plane) / cam.distance).min(0.55);
            let pos = q.extend(plane).lerp(cam.eye(), z);
            let point = math::FxVec3::new(
                math::Fx::from_f32(pos.x), math::Fx::from_f32(pos.y), math::Fx::from_f32(pos.z),
            );
            if self.drawn_tick < start && frame.events.len() < 128 {
                frame.events.push(SimEvent::UnitDied {
                    pos: point,
                    blueprint: bp.id,
                    owner: if civil { 7 } else { 1 },
                    airborne: air,
                    complete: true,
                });
            }
            // Civilian debris already occupies its original city lot.
            // Keep a breached wall visibly open once its section falls.
            if civil || v.aux == 50 {
                continue;
            }
            if air && age >= duration && self.drawn_tick < start + duration && frame.events.len() < 128 {
                frame.events.push(SimEvent::AircraftCrashed { pos: point, blueprint: bp.id });
            }
            let falling = air && age < duration;
            let seconds = age as f32 / RATE as f32;
            let radius = match v.aux {
                11 => HALF_LENGTH as f32,
                12 => 34.,
                5..=7 | 9 => 30.,
                _ => v.r as f32,
            };
            let bank = if falling { t * if v.aux == 11 { 0.32 } else { 4.2 } } else { 0. };
            frame.units.push(UnitInstance {
                unit_id: 0x0d000000 + index as u32,
                blueprint: bp.id.0 as u32,
                owner_flags: if falling { 1 } else { KIND_WRECK | 1 },
                pos: pos.to_array(),
                prev_pos: pos.to_array(),
                heading: angle,
                prev_heading: angle,
                radius: bp.radius.to_f32(),
                bank: [bank, bank],
                gait: [seconds, seconds, 1.],
                health: if falling { 0.04 } else { 0.7 },
                build: 1.,
                ..Default::default()
            }.with_scale(radius * unit * (1. - z) / bp.radius.to_f32().max(0.1)));
        }
    }
    update world(
        size: Vec2,
        viewport: Vec2,
        water: f32,
        time: f32,
        book: @Blueprints,
    ) -> Result<(), String> {
        let mut frame = RenderFrame::default();
        frame.tick = self.tick;
        let coast = self.map.coast();
        let [x, y] = COORDS[coast];
        // Uniform scale for the surveyed ground, all models and the camera.
        // The Strait basin stays below sea level across the entire arena.
        let unit = UNIT_CM[coast] as f32 / 100.;
        let plane = water + 4.;
        let clearance = [
            152., 164., 192., 192., 208., 216., 168., 168., 20., 80., 16., 60., 76.,
        ][coast];
        let origin = Vec2::new(x as f32, y as f32)
            .min(size - size.min(Vec2::splat(440.)))
            .max(size.min(Vec2::splat(520.)) * 0.7);
        let at = |q: Vec2| origin + (q - Vec2::new(800., 560.)) * Vec2::new(unit, -unit);
        let mut cam = Camera::new(size, viewport);
        cam.pitch_free = Some(angles::FRAC_PI_2);
        cam.fov = 0.45;
        cam.distance = cam.projection_scale() * unit / (self.zoom * self.scale).max(0.01);
        cam.focus = at(self.focus).extend(plane);
        // The host retains the previous geometry, terrain and scenery. At
        // high refresh rates keep drawing the UI without re-sending the
        // same world or replaying the previous simulation tick's events.
        if self.drawn_tick == self.tick && self.drawn_viewport == viewport
            && self.drawn_zoom == self.zoom * self.scale
        {
            canvas::submit(Submission { camera: cam, time, frame: None });
            return Ok(());
        }
        self.drawn_viewport = viewport;
        self.drawn_zoom = self.zoom * self.scale;
        let t = if self.reduced_motion { 0. } else { time };
        let mut fx = Edits::default();
        // Keep the aiming plane above every airframe, including the gun
        // housing at the top of the tallest flagship. The extra depth also
        // keeps an approaching round visible when it crosses a wing.
        let lift = (clearance + if self.map.mission == 9 { 162. } else { 105. }) / cam.distance;
        let ratio = lift.min(0.55);
        let sky = FlightPlane {
            origin: origin.extend(plane).lerp(cam.eye(), ratio), unit: unit * (1. - ratio),
            tick: self.tick, time, calm: self.reduced_motion,
        };
        let mut edits = List::new();
        let mut scenery = List::new();
        let mut summits = List::new();
        let mut surface = 0;
        for v in @self.objects {
            if v.kind == 15 && v.r == 0 { continue; }
            let q = at(Vec2::new(v.x as f32, v.y as f32));
            if matches(v.kind, 34 | 15 | GROVE) {
                let radius = unit * v.r as f32;
                if q.min_element() < radius || (size - q).min_element() < radius {
                    continue;
                }
                // Cache the base elevations once per room. Sampling the raised
                // summit every frame would feed it back into the next edit.
                if self.pad_heights.len() == surface {
                    self.pad_heights.push(call::<f32>(Request::Ground(q)).max(water + 0.4));
                }
                let level = self.pad_heights[surface];
                surface += 1;
                if v.kind == GROVE {
                    grove(~scenery, q, level, radius, self.map.region);
                } else if v.kind == 15 && self.peaks_available {
                    // Keep the crest lower than its footprint radius. Tall,
                    // narrow peaks cast long triangular shadows across the rail.
                    let fold = (v.y as f32 * 0.017 + v.x as f32 * 0.033).sin();
                    let rise = radius * (0.14 + 0.06 * fold);
                    let height = (level + rise).min(water + clearance + 66.);
                    summits.push(canvas::Peak { center: q, radius, height });
                } else if edits.len() < 32 {
                    // Retain visible cover on hosts predating Request::Peaks.
                    let peak = v.kind == 15;
                    let half = Vec2::splat(if peak { radius * 0.52 } else { radius.min(36.) });
                    let height = level + if peak { radius * 0.14 } else { 0. };
                    edits.push(canvas::Plateau { min: q - half, max: q + half, height });
                }
                continue;
            }
            if matches(v.kind, 32 | 43) {
                // City lots stay in place for the whole room. Rebuild just
                // the building whose armour or wreck state has changed.
                let id = v.id as usize;
                if self.civic_meshes.len() <= id {
                    self.civic_meshes.resize_with(id + 1, || (-1, List::new()));
                }
                let entry = ~self.civic_meshes[id];
                if entry.0 != v.angle {
                    let level = call::<f32>(Request::Ground(q.clamp(Vec2::ZERO, size)));
                    let mut civic = RenderFrame::default();
                    city_block(~civic, book, *v, q, level.max(water + 0.5), self.map.faction as usize, unit);
                    *entry = (v.angle, civic.units);
                }
                frame.units.extend(entry.1.iter().copied());
                continue;
            }
            // Mounted batteries belong to the flagship's own rig. A shot
            // can disable a port, but no generic turret sits on top of it.
            if v.kind == 12 {
                let cooldown = (v.aux >> 16) & 255;
                if cooldown <= 18 {
                    let p = sky.at(v.x, v.y);
                    let spot = 9. + (18 - cooldown) as f32 * 0.62;
                    disc(~frame, p, direction(v.turret), sky.unit * spot, RED, 3., 1.);
                }
                continue;
            }
            if v.kind == 35 {
                let q = sky.at(v.x, v.y);
                for k in 0..3 {
                    let a = k as f32 * 2.09;
                    let d = Vec2::from_angle(a).extend(0.);
                    let hot = 0.45 + 0.29 * (a + t * 6.).sin();
                    disc(~frame, q + d * (sky.unit * 7.), d, sky.unit * 6., 0xff6611, 3., hot);
                }
                continue;
            }
            let pilot = v.kind == 17;
            if pilot && self.pilots[v.id as usize].down() {
                // The next clean flight frame starts its exhaust from rest.
                if let Some(trail) = self.air_trails.get_mut(64 + v.id as usize) { trail.0 = -1; }
                // A wreck on a roof lies on it, not inside the building.
                let ground = call::<f32>(Request::Ground(q.clamp(Vec2::ZERO, size))).max(water);
                // Blend across the edge while it drifts over one.
                let roof = self.objects.iter()
                    .filter(|o| matches(o.kind, 32 | 43)
                        || (foe(o.kind) && !in_air(o.kind, self.map.region)))
                    .map(|o| {
                        let reach = Vec2::new((o.x - v.x) as f32, (o.y - v.y) as f32).length();
                        ((o.r as f32 + 36. - reach) / 28.).clamp(0., 1.)
                    })
                    .fold(0f32, f32::max);
                let scene = Descent {
                    sky, eye: cam.eye(), at: q, plane, distance: cam.distance,
                    top: plane + clearance + 84.,
                    // The tallest works stand well above the clearance.
                    ground: ground + (plane + clearance + 54. - ground).max(0.) * roof,
                    roof: roof > 0.5,
                };
                self.wreckage(~frame, ~fx, book, *v, scene);
                continue;
            }
            let drone = v.kind == 18;
            let shard = drone && v.r == 5;
            if !pilot && !drone && !foe(v.kind) {
                sky.field(~frame, *v);
                continue;
            }
            let key = if pilot {
                FRAMES[self.pilots[v.id as usize].craft as usize].to_owned()
            } else if shard {
                "regency_t5_shard".into()
            } else if drone {
                WINGS[v.aux as usize].into()
            } else {
                foe_model(self.map, v.kind)
            };
            let Some(bp) = book.unit_by_key(@key)
                .or_else(|| book.unit_by_key(@format("aster_{}", TYPES[v.kind.min(13) as usize])))
            else { continue; };
            let air = in_air(v.kind, self.map.region);
            let height = if air {
                plane + clearance + match v.kind {
                    11 => 50.,
                    17 => 84. + (t * 3.).sin() * 2.,
                    _ => 64.,
                }
            } else {
                call::<f32>(Request::Ground(q.clamp(Vec2::ZERO, size))).max(water)
            };
            let ratio = ((height - plane) / cam.distance).min(0.55);
            let pos = q.extend(plane).lerp(cam.eye(), ratio);
            let heading = -(v.angle as f32) * angles::TAU / 65536.;
            let turret_yaw = -(v.turret as f32) * angles::TAU / 65536.;
            let bank = if pilot { self.pilots[v.id as usize].bank as f32 / 1000. } else { 0. };
            let index = v.id as usize + if pilot { 64 } else if shard { 128 } else if drone { 72 } else { 0 };
            let id = 0x0a000000 + index as u32;
            let radius = match v.kind {
                11 => HALF_LENGTH as f32,
                17 => 27.,
                50 => WALL_TILE as f32 * 0.5,
                18 => if shard { 10. } else { 17. },
                5..=7 | 9 => 30.,
                _ => v.r as f32,
            };
            let scale = radius * unit * (1. - ratio) / bp.radius.to_f32().max(0.1);
            let mut previous = pos;
            let fresh = !drone && self.seen.get(index).is_some_and(|s| s.1 as u32 > self.drawn_tick);
            if air && !drone {
                if self.air_trails.len() <= index {
                    self.air_trails.resize(index + 1, (-1, Vec2::ZERO));
                }
                let (kind, prev) = self.air_trails[index];
                if kind == v.kind && !fresh && !self.reduced_motion {
                    previous += ((prev - q) * (1. - ratio)).extend(0.);
                }
                self.air_trails[index] = (v.kind, q);
            }
            let mut hull = UnitInstance {
                unit_id: id,
                blueprint: bp.id.0 as u32,
                owner_flags: if pilot || drone {
                    [5, 2, 10, 3][if shard { v.aux } else { v.id } as usize]
                } else { 1 },
                pos: pos.to_array(),
                prev_pos: previous.to_array(),
                heading, prev_heading: heading, turret_yaw, prev_turret_yaw: turret_yaw,
                bank: [bank, bank],
                radius: bp.radius.to_f32(),
                health: if pilot || drone { 1. } else { (v.aux & 255) as f32 / 100. },
                build: 1.,
                ..Default::default()
            }.with_scale(scale);
            if matches(v.kind, 4 | 8 | 11 | 51..=53 | 57..=59 | 66) {
                hull = hull.with_mounts();
            }
            let arriving = fresh && self.map.phase != PREVIEW && !self.reduced_motion
                && (air || matches(v.kind, 5 | 7 | 8 | 11 | 52 | 53 | 57..=59) || self.map.age > 8);
            let mut paint = Paint::default();
            if arriving {
                hull = hull.with_transit(true);
                // The pulse also marks arrivals on older clients.
                let at = sky.at(v.x, v.y);
                let size = (radius * sky.unit / 20.).clamp(0.1, 2.);
                if pilot {
                    burst(~fx, at, v.tint, size, 0.67);
                } else if fx.effects.len() < 128 {
                    fx.effect("arrival", at.to_array(), size, 0.67);
                }
            }
            if pilot {
                let p = self.pilots[v.id as usize];
                engines(~frame, p, sky.at(v.x, v.y), direction(v.angle), sky.unit, v.aux > 0, t);
                if p.guard > 0 || p.dome > 0 || (p.has(RESERVE_FIELD) && p.barrier == 0) {
                    frame.shields.push(ShieldInstance {
                        unit_id: id, pos: pos.to_array(),
                        radius: unit * (1. - ratio) * if p.dome > 0 { 128. } else { 35. },
                        packed: (hull.owner_flags & 15) | (u32::from(bp.tech) << 16)
                            | (bp.shield_look << SHIELD_LOOK_SHIFT),
                        height: 0., health: 1., open: 1., prev_open: 1.,
                    });
                }
                if self.map.depart > 0 {
                    let charge = 1. - self.map.depart as f32 / DEPARTURE as f32;
                    let color = reward_color(self.map.gates[(self.map.destination - 1).clamp(0, 2) as usize] as usize);
                    ripple(~frame, sky.at(v.x, v.y), sky.unit, 90. - 63. * charge, -0.55, color, 1.);
                    paint = enamel(color, charge * 0.75, 1. + charge * 1.8);
                    if !self.reduced_motion && self.map.depart <= 5 && self.seen[68 + v.id as usize].0 != -2 {
                        self.seen[68 + v.id as usize].0 = -2;
                        hull = hull.with_transit(false);
                    }
                } else {
                    let lock = p.rail_power() == 125;
                    let tint = if lock { GOLD } else { v.tint };
                    let gain = if lock { 1.65 + 0.32 * (t * 46.).sin() }
                        else if v.aux > 0 { 1.8 } else { 1.13 };
                    paint = enamel(tint, if lock { 0.51 } else { 0.24 }, gain);
                }
            } else if drone {
                paint = enamel(v.tint, 0.66, 1.6);
            } else if v.aux & (1 << 24) != 0 {
                paint = enamel(GOLD, 0.49, 1.87);
            } else if v.aux & (1 << 12) != 0 {
                paint = enamel(0xff6412, 0.72, 1.58);
                disc(~frame, sky.at(v.x, v.y), Vec3::Y, sky.unit * 13., 0xff720b, 3., 0.83);
            } else if v.kind == 11 && self.map.stage > 1 {
                paint = enamel(if self.map.stage == 2 { GOLD } else { RED }, 0.28, 1.09);
            }
            if v.kind == 50 {
                let count = 2 * v.r / WALL_TILE;
                let axis = direction(v.angle) * (unit * (1. - ratio));
                for k in 0..count {
                    let offset = k * WALL_TILE + WALL_TILE / 2 - v.r;
                    let centre = pos + axis * offset as f32;
                    // For a native 1×1 wall, gait[2] carries model-local links.
                    // Bit k points k × 45° counterclockwise from local +X.
                    // Rotating the row keeps +X (1) and −X (16) along its length.
                    let links = wall_mask(v.aux >> 16, k, count);
                    let tile = UnitInstance {
                        unit_id: 0x0e000000 + v.id as u32 * 4 + k as u32,
                        pos: centre.to_array(), prev_pos: centre.to_array(),
                        gait: [0., 0., links as f32],
                        ..hull
                    };
                    fx.painted_model(~frame, tile, Transform::default(), paint);
                }
            } else {
                fx.painted_model(~frame, hull, Transform::default(), paint);
            }
            if !pilot && !drone && v.aux & 512 != 0 {
                frame.shields.push(ShieldInstance {
                    unit_id: id,
                    pos: pos.to_array(),
                    radius: radius * unit * (1. - ratio) * 1.32,
                    packed: 5 | (u32::from(bp.tech) << 16) | (bp.shield_look << SHIELD_LOOK_SHIFT),
                    height: bp.height.to_f32() * scale,
                    health: 1., open: 1., prev_open: 1.,
                });
            }
        }
        self.docks(~frame, ~fx, book, @cam, origin, plane, water, unit, time);
        // The host caps particle recipes at 128. Keep the most important
        // impacts first when several simulation steps land in one frame.
        for @v in @self.flashes {
            if major_impact(v.kind) { sky.release(~frame, ~fx, v, self.drawn_tick); }
        }
        // Spend up to twelve extra particle recipes on secondary sparks.
        // Every projectile and the actual release above still get drawn.
        let budget = fx.effects.len() + 12;
        for @v in @self.flashes {
            if fx.effects.len() >= budget { break; }
            if !major_impact(v.kind) { sky.release(~frame, ~fx, v, self.drawn_tick); }
        }
        fx.send();
        self.aftermath(~frame, book, @cam, origin, unit, plane, water, clearance);
        self.drawn_tick = self.tick;
        if !summits.is_empty() {
            call::<()>(Request::Peaks(summits));
        }
        call::<()>(Request::Relief(edits));
        call::<()>(Request::Scenery(scenery));
        canvas::submit(Submission { camera: cam, time, frame: Some(frame) });
        Ok(())
    }
    query hud(ui: ~Ui) {
        let size = ui.size;
        let z = self.zoom;
        let h = self.pilots[self.local];
        let at = |x, y| self.point(x, y, size);
        let lo = at(WEST, NORTH);
        let hi = at(EAST, SOUTH);
        let pilot = at(h.x, h.y);
        let t = if self.reduced_motion { 0. } else { ui.time };
        ridgelines(ui, @self.objects, lo, hi, z, pilot, t);
        perimeter(ui, lo, hi, pilot);
        self.beam_warnings(ui, lo.y, hi.y);
        for v in @self.objects {
            if v.kind == 50 { continue; }
            let q = at(v.x, v.y);
            let r = if v.kind == 17 { 26. * z } else { v.r as f32 * z };
            let col = rgb(v.tint, 0.98);
            if foe(v.kind) {
                status_fx(ui, q, r.min(48. * z), *v, t);
            }
            let dir = Vec2::from_angle(v.angle as f32 * angles::TAU / 65536.);
            match v.kind {
                12 => {
                    let hot = (v.aux >> 16) & 255 <= 18;
                    let tint = if hot { RED } else { GOLD };
                    let a = v.turret as f32 * angles::TAU / 65536.;
                    let bore = Vec2::from_angle(a);
                    let life = (v.aux & 255) as f32 * 0.01;
                    for j in 0..4 {
                        let start = j as f32 * angles::FRAC_PI_2 - 1.47;
                        let left = (life * 4. - j as f32).clamp(0., 1.);
                        ui.arc(q, r, start, start + 1.37, 4.5, rgb(DARK, 0.76));
                        if left > 0. {
                            ui.arc(q, r, start, start + 1.37 * left, 2., rgb(tint, 0.93));
                        }
                    }
                    ui.arc(q, r + 4., a - 0.43, a + 0.43, 3., rgb(tint, 1.));
                    ui.dot(q + bore * (r + 4.), 2.2, rgb(WHITE, 1.));
                    continue;
                }
                0..=11 | 13 | 14 | 51..=55 | 57..=59 | 66 => {
                    if v.kind == 11 {
                        continue;
                    }
                    let label = if v.aux & 256 != 0 { GOLD } else { WHITE };
                    let text = foe_label(v.kind);
                    let target = v.aux & 256 != 0;
                    if target && (q.x < 10. || q.y < 76. || q.x > size.x - 10. || q.y > size.y - 90.) {
                        let mid = size * 0.5;
                        let d = (q - mid).normalize_or_zero();
                        let edge = mid - Vec2::new(25., 104.);
                        let arrow = mid + d * (edge.x / d.x.abs().max(0.001)).min(edge.y / d.y.abs().max(0.001));
                        ui.dot(arrow, 11., rgb(DARK, 0.85));
                        ui.triangle(arrow + d * 9., arrow - d * 5. + d.perp() * 6.,
                            arrow - d * 5. - d.perp() * 6., rgb(GOLD, 1.));
                        continue;
                    }
                    if target || matches(v.kind, 0..=5 | 14 | 51) {
                        let a = if target {
                            q.clamp(Vec2::new(64., 126. + r), size - Vec2::new(64., 81.))
                        } else {
                            q
                        };
                        let width = (text.len() as f32 * 8.5 + 23.).max(63.);
                        ui.fill_cut(
                            Rect::new(a.x - width * 0.5, a.y - r - 34., width, 24.),
                            5.,
                            rgb(DARK, 0.87),
                        );
                        ui.label_centred(a.x, a.y - r - 22., pen::CAPTION.tone(label), text);
                        if a != q {
                            ui.diamond(a, 6., rgb(GOLD, 1.));
                        }
                    }

                    let life = (v.aux & 255) as f32 / 100.;
                    ui.stroke(q + Vec2::new(-r, -r - 6.), q + Vec2::new(r, -r - 6.), 5., rgb(DARK, 0.9));
                    ui.stroke(
                        q + Vec2::new(-r, -r - 6.),
                        q + Vec2::new(r * (2. * life - 1.), -r - 6.),
                        3.,
                        col,
                    );
                }
                32 if matches(v.aux, 1 | 8) => tower_warning(ui, q, r),
                17 => {
                    let p = self.pilots[v.id as usize];
                    if p.down() {
                        if p.rebuild == 0 && p.fall >= p.landing() && p.spare == 0
                            && self.pilots.iter().any(|o| o.hp > 0 && o.offline == 0)
                        {
                            ui.label_centred(q.x, q.y - 41., pen::ITEM.tone(GOLD),
                                if v.id as usize == self.local { "Awaiting squad" } else { "Hold E" });
                            ui.arc(q, 34., 0., angles::TAU * p.revive as f32 / 60., 4., rgb(GOLD, 1.));
                        }
                    } else {
                        if v.id as usize == self.local {
                            // Mark the pilot's hit point and two wing tips. Keep the
                            // rail's muzzle unobstructed for the timing cue.
                            for sign in [-1., 1.] {
                                let wing = q + sign * dir.perp() * (r + 6.);
                                for (width, hue) in [(4., DARK), (2., v.tint)] {
                                    ui.stroke(wing - dir * 5., wing + dir * 5., width, rgb(hue, 0.88));
                                }
                            }
                            ui.dot(q, 2.6, rgb(WHITE, 1.));
                        } else {
                            ui.label_centred(
                                q.x,
                                q.y - 33.,
                                pen::MICRO_ACCENT,
                                @format("P{}    {}%", v.id + 1, p.hp * 100 / p.max),
                            );
                        }
                    }
                }
                31 => {
                    let end = at(v.r, v.aux);
                    let mid = Vec2::new(q.x, end.y);
                    for (from, to) in [(q, mid), (mid, end)] {
                        if from.distance(to) < 1. {
                            continue;
                        }
                        ui.stroke(from, to, 4., rgb(DARK, 0.37));
                        ui.stroke(from, to, 1.4, rgb(BLUE, 0.62));
                        ui.diamond(from.lerp(to, (ui.time * 0.6).fract()), 3., rgb(BLUE, 1.));
                    }
                }
                _ => {}
            }
        }
        let b = self.map;
        if matches(b.phase, RECOVERY | EXITS | STORE) {
            if b.phase == EXITS || (b.phase == STORE && h.shopping()) {
                self.exits(ui);
            }
            if b.phase != EXITS {
                self.stations(ui);
            }
        }
        let cx = size.x * 0.5;
        let w = (size.x * 0.24).min(358.);
        let gold = reward_color(b.reward as usize);
        ui.fill_cut(Rect::new(12., 12., w, 66.), 10., rgb(DARK, 0.94));
        ui.vline(16., 22., 45., rgb(gold, 1.));
        ui.label_fit_left(
            30.,
            33.,
            w - 32.,
            pen::ITEM,
            @format(
                "{}   /   {:02}    {}",
                REGIONS[b.region as usize],
                b.room + 1,
                MISSIONS[b.mission as usize],
            ),
        );
        let currency = matches(b.reward, 9 | 14);
        if currency {
            reward_seal(ui, Vec2::new(38., 58.), 10., b.reward as usize, gold);
        }
        ui.label_fit_left(
            if currency { 55. } else { 30. },
            58.,
            w - if currency { 57. } else { 32. },
            pen::VALUE.tone(gold),
            @format("Reward    {}", REWARDS[b.reward as usize]),
        );
        let center = (size.x - 2. * w - 66.).min(560.);
        if let Some(core) = self.objects.iter().find(|v| v.kind == 11) {
            let life = core.aux & 255;
            let panel = Rect::new(cx - center * 0.5, 12., center, 65.);
            ui.fill_cut(panel, 10., rgb(DARK, 0.94));
            let live = self.objects.iter().filter(|v| v.kind == 12).count();
            for side in [-1., 1.] {
                for k in 0..2 {
                    let x = cx + side * (center * 0.5 - 25. - 18. * k as f32);
                    let active = live > k + if side > 0. { 2 } else { 0 };
                    ui.diamond(Vec2::new(x, 32.), 5., rgb(if active { GOLD } else { 0x483142 }, 1.));
                }
            }
            ui.label_fit(
                cx,
                32.,
                (center - 115.).max(60.),
                pen::OVERLINE.tone(GOLD),
                @format(
                    "{}   /   PHASE {}      {}%",
                    BOSSES[b.region as usize],
                    b.stage,
                    life,
                ),
            );
            for j in 0..3 {
                let a = Rect::new(cx - center * 0.5 + 18., 52., center - 36., 9.).grid(3, 1, j, 5.);
                ui.fill(a, rgb(0x483142, 1.));
                ui.fill(
                    Rect::new(a.x, a.y, a.w * (life as f32 * 0.03 - j as f32).clamp(0., 1.), a.h),
                    rgb(RED, 1.),
                );
            }
        } else {
            let objective = if b.phase == PREVIEW {
                "Seed preview".into()
            } else if b.phase == RECOVERY {
                if h.claimed != 0 {
                    if h.installing > 0 { "Reward secured".into() } else { "Waiting for squad".into() }
                } else if h.menu != 0 {
                    format("Choose one   /   {}", REWARDS[(h.menu - 1) as usize])
                } else {
                    format("Collect   /   {}", REWARDS[b.reward as usize])
                }
            } else if b.phase == DEFEAT {
                "Squad down".into()
            } else if b.phase != FLIGHT {
                if b.phase == STORE { "Market".into() } else { "Choose a Transit Gate".into() }
            } else if b.mission == 5 {
                format("Survive   {}s", b.seconds)
            } else {
                format(
                    "{} {} remaining{}{}",
                    b.targets,
                    if b.targets == 1 { "objective" } else { "objectives" },
                    if b.power > 0 { "    ·    Cut power" } else { "" },
                    if b.bonus == 1 { "   + Radar" } else { "" },
                )
            };
            let wide = center.min(365.);
            ui.fill_cut(Rect::new(cx - wide * 0.5, 12., wide, 44.), 9., rgb(DARK, 0.90));
            ui.label_fit(cx, 34., wide - 20., pen::ITEM.tone(GOLD), @objective);
        }
        let rx = size.x - 12.;
        ui.fill_cut(Rect::new(rx - w, 12., w, 66.), 10., rgb(DARK, 0.94));
        let balances = Rect::new(rx - w + 8., 18., w - 16., 28.);
        let compact = w < 288.;
        let credits = if compact { format("{}", h.credits) } else { format("{} Credits", h.credits) };
        let salvage = if compact { format("+{}", h.earned) } else { format("+{} Salvage", h.earned) };
        wallet(ui, balances.grid(2, 1, 0, 6.), 9, @credits);
        wallet(ui, balances.grid(2, 1, 1, 6.), 14, @salvage);
        ui.label_fit(
            rx - w * 0.5,
            60.,
            w - 17.,
            pen::CAPTION_DIM,
            if b.mission == 9 {
                "Destroy the guns to thin the barrage"
            } else if b.coast() == OCEAN {
                "Shoot down incoming guided missiles"
            } else {
                "Mountains block flight and fire"
            },
        );
        if b.phase == FLIGHT && b.room == 0 && b.age < 135 {
            let r = Rect::new(cx - center * 0.5, 60., center, 31.);
            ui.fill_cut(r, 6., rgb(DARK, 0.86));
            ui.label_fit(
                cx,
                r.mid_y(),
                center - 16.,
                pen::CAPTION_TEXT,
                "WASD  Fly    Mouse  Aim    LMB  Attack    Q  Special    Space  Dash    E  Use",
            );
        }
        if b.phase == PREVIEW {
            return;
        }
        let y = size.y - 84.;
        let hp = if h.hp * 3 < h.max { RED } else { BLUE };
        ui.fill_cut(Rect::new(12., y, w, 70.), 10., rgb(DARK, 0.94));
        ui.label(29., y + 21., pen::ITEM, NAMES[h.craft as usize]);
        ui.label_right(
            12. + w - 16.,
            y + 22.,
            pen::VALUE.tone(hp),
            @format("{:.1} / {:.1}", h.hp as f32 / 100., h.max as f32 / 100.),
        );
        for j in 0..10 {
            let a = Rect::new(29., y + 42., w - 34., 10.).grid(10, 1, j, 3.);
            ui.fill(a, rgb(0x314453, 1.));
            ui.fill(
                Rect::new(
                    a.x,
                    a.y,
                    a.w * (h.hp as f32 * 10. / h.max as f32 - j as f32).clamp(0., 1.),
                    a.h,
                ),
                rgb(hp, 1.),
            );
        }
        let bar = Rect::new(cx - center * 0.5, y + 15., center, 55.);
        let phase = if h.windup > 0 { "Wind-up" } else if h.volley > 0 { "Volley" }
            else if h.special > 0 { "Recover" } else { "Ready" };
        let cycle = (h.special_windup() + h.volley_ticks()) * 100 + h.recovery();
        let left = if h.windup > 0 {
            (h.windup + h.volley_ticks()) * 100 + h.recovery()
        } else if h.volley > 0 {
            h.volley * 100 + h.recovery()
        } else {
            h.special
        };
        let dash = if h.dash == 0 { "Ready".to_owned() } else { format("{:.1}s", h.dash as f32 / 30.) };
        for (j, (key, name, t, total, value)) in [
            ("SPACE", "Dash", h.dash, 54, dash),
            ("Q", "Special", left, cycle, phase.to_owned()),
        ].into_iter().enumerate() {
            let r = bar.grid(2, 1, j, 9.);
            let tint = if t == 0 { BLUE } else { GOLD };
            ui.fill_cut(r, 9., rgb(DARK, 0.96));
            ui.label_fit(
                r.x + r.w * 0.5,
                r.y + 22.,
                r.w - 16.,
                pen::VALUE.tone(tint),
                @format("{key}    {name}     {value}"),
            );
            ui.fill(
                Rect::new(
                    r.x + 10.,
                    r.y + 40.,
                    (r.w - 20.) * (1. - t as f32 / total as f32).clamp(0., 1.),
                    4.,
                ),
                rgb(tint, 0.85),
            );
        }
        ui.fill_cut(Rect::new(rx - w, y + 15., w, 55.), 9., rgb(DARK, 0.94));
        let info = if h.has(RESERVE_FIELD) {
            format("Barrier  {:.1}s", h.barrier as f32 / 30.)
        } else if self.practice {
            "Practice".into()
        } else {
            format("{} boons", (0..171).filter(|@k| h.has(k)).count())
        };
        ui.label_fit(
            rx - w * 0.5,
            y + 42.,
            w - 24.,
            pen::VALUE,
            @format("{info}    ·    Tab  Flight log"),
        );
    }
}
