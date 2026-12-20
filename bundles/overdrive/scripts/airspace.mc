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
const FLAGS: [literal; 4] = [
    "aster_t4_dreadnought",
    "aster_t4_frigate",
    "regency_t4_space_battlecruiser",
    "edict_t4_space_dreadnought",
];
const TAGS: [literal; 14] = [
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
];
fn ring(ui: ~Ui, q: Vec2, r: f32, tint: u32, a: f32) {
    ui.arc(q, r, 0., angles::TAU, 2., rgb(tint, a));
}
extend Deck {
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
        let unit = if coast >= 6 { 0.25 } else { 0.4 };
        let plane = water + if coast == 1 { 20. } else { 4. };
        // One flight plane per Skyline sector. Round up from the highest
        // sample across the extended arena (including the western escarpment).
        // Keep the extra altitude on the projection ray so aim stays aligned.
        let clearance = [184., 0., 80., 80., 88., 96., 0., 0.][coast];
        let origin = Vec2::new(x as f32, y as f32)
            .min(size - size.min(Vec2::splat(440.)))
            .max(size.min(Vec2::splat(520.)) * 0.7);
        let at = |q: Vec2| origin + (q - Vec2::new(800., 560.)) * Vec2::new(unit, -unit);
        let mut cam = Camera::new(size, viewport);
        cam.pitch_free = Some(angles::FRAC_PI_2);
        cam.fov = 0.45;
        cam.distance = cam.projection_scale() * unit / (self.zoom * self.scale).max(0.01);
        cam.focus = at(self.focus).extend(plane);
        let mut edits = List::new();
        let mut scenery = List::new();
        for v in @self.objects {
            let q = at(Vec2::new(v.x as f32, v.y as f32));
            if v.kind == 34 {
                let half = Vec2::splat((unit * v.r as f32).min(36.));
                if edits.len() < 16 && (q - half).cmpge(Vec2::ZERO).all() && (q + half).cmple(size).all()
                {
                    // Sampling a settling plateau again feeds the interpolated
                    // height back into the renderer and rebuilds the terrain.
                    if self.pad_heights.len() == edits.len() {
                        self.pad_heights.push(call::<f32>(Request::Ground(q)).max(water + 0.4));
                    }
                    let level = self.pad_heights[edits.len()];
                    edits.push(canvas::Plateau { min: q - half, max: q + half, height: level });
                }
                continue;
            }
            if v.kind == 15 {
                let level = call::<f32>(Request::Ground(q.clamp(Vec2::ZERO, size))).max(water);
                ridge(~scenery, q, level, v.r as f32 * unit, v.x + 3 * v.y, coast);
                continue;
            }
            if v.kind == 32 {
                let level = call::<f32>(Request::Ground(q.clamp(Vec2::ZERO, size)));
                if level > water {
                    city_block(
                        ~frame,
                        book,
                        *v,
                        q,
                        level.max(water + 0.5),
                        self.map.faction as usize,
                        unit,
                    );
                }
                continue;
            }
            // Ground and air use the same projection ray as the HUD. Feed
            // real flight trails, shells and death events to the battle renderer.
            let lift = |height: f32| q.extend(plane).lerp(cam.eye(), (height / cam.distance).min(0.55));
            if matches(v.kind, 19 | 20 | 22) {
                let pos = lift(clearance + if self.map.mission == 9 { 162. } else { 66. });
                let a = v.angle as f32 * angles::TAU / 65536.;
                let head = v.kind == 19;
                let tail = if head { 4. } else { 15. };
                let prev = pos - Vec2::new(a.cos(), -a.sin()).extend(0.) * tail;
                frame.projectiles.push(ProjectileInstance {
                    pos: pos.to_array(),
                    prev_pos: prev.to_array(),
                    color: if head { WeaponColor::Orange as u32 } else { PROJECTILE_TRAIL },
                    size: if head { v.r as f32 * unit * 1.8 } else { unit * 5. },
                    plasma: if head { 0. } else { unit * 12. },
                    wake: if head { 0. } else { 0.06 },
                    look: if head { [2., 0.] } else { [0., 0.] },
                    ..Default::default()
                });
                continue;
            }
            if v.kind == 33 && self.drawn_tick != self.tick && frame.events.len() < 24 {
                let key = format(
                    "{}_{}",
                    ["aster", "edict", "regency"][self.map.faction as usize],
                    TYPES[v.aux as usize],
                );
                if let Some(bp) = book.unit_by_key(@key) {
                    let air = matches(v.aux, 6 | 9..=12);
                    let pos = lift(if air { clearance + 54. } else { 4. });
                    frame.events.push(SimEvent::UnitDied {
                        pos: math::FxVec3::new(
                            math::Fx::from_f32(pos.x),
                            math::Fx::from_f32(pos.y),
                            math::Fx::from_f32(pos.z),
                        ),
                        blueprint: bp.id,
                        owner: 1,
                        airborne: air,
                        complete: true,
                    });
                }
                continue;
            }
            let pilot = v.kind == 17;
            let drone = v.kind == 18 && v.r == 10;
            if !pilot && !drone && v.kind > 13 {
                continue;
            }
            let key = if pilot {
                FRAMES[self.pilots[v.id as usize].craft as usize].to_owned()
            } else if drone {
                "aster_t1_air_scout".into()
            } else if v.kind == 11 {
                FLAGS[self.map.region as usize].into()
            } else if v.kind == 12 {
                format("{}_t2_point_defense", ["aster", "aster", "regency", "edict"][self.map.region as usize])
            } else {
                format(
                    "{}_{}",
                    ["aster", "edict", "regency"][self.map.faction as usize],
                    TYPES[v.kind as usize],
                )
            };
            let Some(bp) = book
                .unit_by_key(@key)
                .or_else(|| book.unit_by_key(@format("aster_{}", TYPES[v.kind.min(13) as usize])))
            else {
                continue;
            };
            let air = pilot || drone || matches(v.kind, 6 | 9..=12);
            let height = if v.kind == 12 {
                // Sink the pedestals into the rifle houses and casemates.
                // Heights follow the deck profile in normalized arena points.
                let deck = [
                    [175., 138., 138., 175.],
                    [214., 108., 108., 176.],
                    [84., 84., 84., 84.],
                    [118., 118., 162., 162.],
                ][self.map.region as usize][(v.id - 1).clamp(0, 3) as usize];
                plane + clearance + 50. + unit * deck
            } else if v.kind == 11 {
                plane + clearance + 50.
            } else if air {
                plane + clearance + if pilot { 84. + (time * 3.).sin() * 2. } else { 64. }
            } else {
                call::<f32>(Request::Ground(q.clamp(Vec2::ZERO, size))).max(water)
            };
            let pos = if air { lift(height - plane) } else { q.extend(height) };
            let heading = -(v.angle as f32) * angles::TAU / 65536.;
            let turret_yaw = -(v.turret as f32) * angles::TAU / 65536.;
            let bank = if pilot { self.pilots[v.id as usize].bank as f32 / 1000. } else { 0. };
            let id = 0x0e000000
                + if pilot {
                    100
                } else if drone {
                    110
                } else {
                    0
                }
                + v.id as u32;
            // Project map metres back to the hit silhouette at flying height.
            // The simulation and renderer share the bow-to-stern span.
            let radius = match v.kind {
                11 => HALF_LENGTH as f32,
                12 => 34.,
                17 => 27.,
                18 => 15.,
                5..=7 | 9 => 30.,
                _ => v.r as f32,
            };
            let scale =
                (radius * unit * (1. - (height - plane) / cam.distance)) / bp.radius.to_f32().max(0.1);
            frame.units.push(
                UnitInstance {
                    unit_id: id,
                    blueprint: bp.id.0 as u32,
                    owner_flags: if pilot || drone { [5, 2, 10, 3][v.id as usize] } else { 1 },
                    pos: pos.to_array(),
                    prev_pos: pos.to_array(),
                    heading,
                    prev_heading: heading,
                    turret_yaw,
                    prev_turret_yaw: turret_yaw,
                    bank: [bank, bank],
                    radius: bp.radius.to_f32(),
                    health: if pilot { 1. } else { (v.aux & 255) as f32 / 100. },
                    build: 1.,
                    ..Default::default()
                }
                .with_scale(scale),
            );
            if !pilot && v.aux & 512 != 0 {
                frame.shields.push(ShieldInstance {
                    unit_id: id,
                    pos: pos.to_array(),
                    radius: radius * unit * 1.32,
                    packed: 5 | (u32::from(bp.tech) << 16) | (bp.shield_look << SHIELD_LOOK_SHIFT),
                    height: bp.height.to_f32() * scale,
                    health: 1.,
                    open: 1.,
                    prev_open: 1.,
                });
            }
        }
        self.drawn_tick = self.tick;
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
        if h.menu == 0 {
            perimeter(ui, lo, hi, at(h.x, h.y));
        }
        for v in @self.objects {
            let q = at(v.x, v.y);
            let r = if v.kind == 17 { 26. * z } else { v.r as f32 * z };
            let col = rgb(v.tint, 0.98);
            let dir = Vec2::from_angle(v.angle as f32 * angles::TAU / 65536.);
            match v.kind {
                12 | 35 => {
                    let hot = v.kind == 12 && v.aux >> 16 <= 18;
                    let tint = if hot { RED } else { GOLD };
                    let a = v.turret as f32 * angles::TAU / 65536.;
                    let bore = Vec2::from_angle(a);
                    if v.kind == 35 {
                        // Burned-out ports remain readable after a section kill.
                        ui.dot(q, r * 0.75, rgb(DARK, 0.54));
                        for k in 0..5 {
                            let t = k as f32 * 2.4;
                            let p = q + Vec2::from_angle(t) * (k as f32 * r * 0.13);
                            ui.dot(p, r * 0.13, rgb(0xff641e, 0.5 + 0.28 * (t + ui.time * 5.).sin()));
                        }
                        continue;
                    }
                    let life = (v.aux & 255) as f32 * 0.01;
                    if hot {
                        ui.dot(q, r, rgb(tint, 0.26 + 0.12 * (ui.time * 17.).sin()));
                    }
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
                0..=11 | 13 => {
                    if v.kind == 11 {
                        continue;
                    }
                    let label = if v.aux & 256 != 0 { GOLD } else { WHITE };
                    let text = TAGS[v.kind as usize];
                    let target = v.aux & 256 != 0;
                    if target || matches(v.kind, 0..=5) {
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
                    if v.aux & 512 != 0 {
                        ui.arc(q, r + 5., 0.15, angles::PI - 0.15, 2., rgb(BLUE, 0.76));
                    }
                    for (k, tint) in
                        [BLUE, GOLD, PAINT[2], PAINT[3], PAINT[1], PAINT[5]].into_iter().enumerate()
                    {
                        if v.aux & (1024 << k) != 0 {
                            ui.dot(q + Vec2::new(k as f32 * 8. - 18., r + 6.), 3.6, rgb(tint, 1.));
                        }
                    }
                }
                15 => mountain(ui, q, r, q.distance(at(h.x, h.y)) < r + 110. * z),
                17 => {
                    let p = self.pilots[v.id as usize];
                    if p.hp > 0 {
                        let drive = if p.dash > 47 { 2.2 } else { 1. };
                        for side in [-1., 1.] {
                            let tail = q - dir * (r * 0.67) + dir.perp() * (side * r * 0.24);
                            ui.triangle(
                                tail + dir.perp() * 3.,
                                tail - dir.perp() * 3.,
                                tail - dir * r * drive,
                                rgb(BLUE, 0.47),
                            );
                            ui.stroke(tail, tail - dir * (r * drive * 0.57), 2., rgb(WHITE, 0.91));
                        }
                    }
                    if p.hp == 0 {
                        ui.label_centred(q.x, q.y - 41., pen::ITEM.tone(GOLD), "Hold E");
                        ui.arc(q, 34., 0., angles::TAU * p.revive as f32 / 60., 4., rgb(GOLD, 1.));
                    } else {
                        if p.guard > 0 {
                            ring(ui, q, r + 7., WHITE, 0.7);
                        }
                        if p.dome > 0 {
                            ring(ui, q, 128. * z, BLUE, 1.);
                        }
                        if p.has(RESERVE_FIELD) && p.barrier == 0 {
                            ring(ui, q, r + 10., BLUE, 0.9);
                        }
                        let perfect = if p.fitted(1) { 13 } else { 20 };
                        if p.charge > 0 {
                            ui.arc(
                                q,
                                r + 15.,
                                0.,
                                angles::TAU * p.charge as f32 / 36.,
                                4.,
                                rgb(
                                    if (perfect..=perfect + 5).contains(@p.charge) {
                                        GOLD
                                    } else {
                                        BLUE
                                    },
                                    1.,
                                ),
                            );
                        }
                        if v.id as usize == self.local {
                            // Keep the aircraft legible over asphalt and incoming fire.
                            for k in 0..4 {
                                let a = k as f32 * angles::FRAC_PI_2;
                                ui.arc(q, r + 6., a + 0.32, a + 1.25, 4., rgb(DARK, 0.8));
                                ui.arc(q, r + 6., a + 0.32, a + 1.25, 2., rgb(BLUE, 0.95));
                            }
                            ui.dot(q, 3., rgb(WHITE, 1.));
                            ui.stroke(q + dir * (r + 4.), q + dir * (r + 20.), 2., rgb(BLUE, 1.));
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
                19 => {
                    ui.dot(q, r * 1.5, rgb(0xe72b1b, 0.28));
                    ui.dot(q, r * 0.89, rgb(0xfd3822, 1.));
                    ui.dot(q, r * 0.53, rgb(0xffefd4, 1.));
                }
                18 if v.r == 10 => {
                    for j in 0..3 {
                        let a = ui.time * 1.7 + j as f32 * angles::TAU / 3.;
                        ui.arc(q, r * 1.7, a, a + 1.25, 2., col);
                    }
                }
                18 | 25 => {
                    ui.dot(q, r + 2., rgb(DARK, 0.83));
                    ui.dot(q, r, col);
                    ui.dot(q, r * 0.42, rgb(WHITE, 1.));
                }
                20 => {
                    if v.aux & 2 != 0 {
                        ui.dot(q, r, col);
                    }
                    if v.aux & 1 != 0 {
                        ring(ui, q, r, BLUE, 0.95);
                    }
                    ui.stroke(q - dir * r * 2., q, r * 1.2, col);
                    ui.stroke(q - dir * r * 1.9, q, r * 0.46, rgb(WHITE, 1.));
                }
                21 | 24 => ring(ui, q, r, v.tint, 0.88),
                22 => {
                    let a = dir.to_angle();
                    ui.arc(q - dir * r * 0.6, r * 1.15, a - 1.1, a + 1.1, 7., col);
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
                23 => ui.stroke(q, at(v.r, v.aux), 1.6, rgb(v.tint, 0.58)),
                26..=29 => {
                    ui.dot(q, r, rgb(v.tint, 0.19));
                    ring(ui, q, r, v.tint, 0.92);
                    let t = ui.time * 3.;
                    ui.arc(q, r * 0.7, t, t + 3., 3., col);
                    if v.kind == 29 {
                        ring(ui, q, r * (v.aux as f32 / 48.).min(1.), WHITE, 0.85);
                    }
                }
                30 => {
                    ui.fill(Rect::new(q.x - r, 0., r * 2., size.y), rgb(RED, 0.16));
                    ui.vline(q.x - r, 0., size.y, col);
                    ui.vline(q.x + r, 0., size.y, col);
                }
                _ => {}
            }
        }
        let b = self.map;
        if h.menu != 0 {
            return;
        }
        if matches(b.phase, EXITS | STORE) {
            self.exits(ui);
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
        ui.label_fit_left(
            30.,
            58.,
            w - 32.,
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
                    if life > 66 {
                        1
                    } else if life > 33 {
                        2
                    } else {
                        3
                    },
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
            } else if b.phase != FLIGHT {
                "Choose a route".into()
            } else if b.mission == 5 {
                format("Survive   {}s", b.seconds)
            } else {
                format(
                    "{} {}     {}{}",
                    b.targets,
                    if b.targets == 1 { "target" } else { "targets" },
                    if b.power > 0 { "Cut power   " } else { "" },
                    if b.bonus == 1 { "+ Radar" } else { "" },
                )
            };
            let wide = center.min(365.);
            ui.fill_cut(Rect::new(cx - wide * 0.5, 12., wide, 44.), 9., rgb(DARK, 0.90));
            ui.label_fit(cx, 34., wide - 20., pen::ITEM.tone(GOLD), @objective);
        }
        let rx = size.x - 12.;
        ui.fill_cut(Rect::new(rx - w, 12., w, 66.), 10., rgb(DARK, 0.94));
        ui.label_right(
            rx - 15.,
            33.,
            pen::VALUE,
            @format("{} Credits     +{} Salvage", h.credits, h.earned),
        );
        ui.label_right(
            rx - 15.,
            57.,
            pen::CAPTION_DIM,
            if b.mission == 9 {
                "Destroy the guns to thin the barrage"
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
        for (j, (key, name, t, total)) in
            [("SPACE", "Dash", h.dash, 54), ("Q", "Special", h.special / 100, 330)]
                .into_iter()
                .enumerate()
        {
            let r = bar.grid(2, 1, j, 9.);
            let tint = if t == 0 { BLUE } else { GOLD };
            ui.fill_cut(r, 9., rgb(DARK, 0.96));
            let value = if t == 0 { "Ready".to_owned() } else { format("{:.1}s", t as f32 / 30.) };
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
