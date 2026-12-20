const TYPES: [literal; 14] = [
    "t1_power",
    "t1_land_factory",
    "t1_air_factory",
    "t1_radar",
    "t2_aa",
    "t1_engineer",
    "t1_interceptor",
    "t2_hover",
    "t1_attack_boat",
    "t2_interceptor",
    "t3_strategic_bomber",
    "t4_dreadnought",
    "t2_aa",
    "t1_power",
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
        let [x, y] = SKYLINE_AIRFIELDS[self.map.region as usize];
        let unit = 0.37;
        let origin =
            Vec2::new(x as f32, y as f32).min(size * 0.8).max(size.min(Vec2::splat(520.)) * 0.7);
        let at = |q: Vec2| origin + (q - Vec2::new(800., 560.)) * Vec2::new(unit, -unit);
        let mut cam = Camera::new(size, viewport);
        cam.pitch_free = Some(angles::FRAC_PI_2);
        cam.distance = cam.projection_scale() * unit / (self.zoom * self.scale).max(0.01);
        cam.focus = at(self.focus).extend(water + 3.);
        let mut edits = List::new();
        for v in @self.objects {
            let q = at(Vec2::new(v.x as f32, v.y as f32));
            if matches(v.kind, 15 | 16) {
                let edge = Vec2::splat(v.r as f32 * unit);
                if (q - edge).cmpge(Vec2::ZERO).all() && (q + edge).cmple(size).all() {
                    edits.push(canvas::Plateau {
                        min: q - edge,
                        max: q + edge,
                        height: water + if v.kind == 15 { 45. } else { 9. },
                    });
                }
                continue;
            }
            let pilot = v.kind == 17;
            if !pilot && v.kind > 13 {
                continue;
            }
            let key = if pilot {
                FRAMES[self.pilots[v.id as usize].craft as usize].to_owned()
            } else if v.kind == 11 {
                FLAGS[self.map.region as usize].into()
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
            let air = pilot || matches(v.kind, 6 | 9..=12);
            let height = if air {
                water + if pilot { 75. + (time * 3.).sin() * 2. } else { 48. }
            } else {
                call::<f32>(Request::Ground(q.clamp(Vec2::ZERO, size))).max(water)
            };
            let pos =
                q.extend(water + 3.).lerp(cam.eye(), ((height - water - 3.) / cam.distance).min(0.55));
            let heading = if v.kind == 11 { 0. } else { -(v.angle as f32) * angles::TAU / 65536. };
            let bank = if pilot { self.pilots[v.id as usize].bank as f32 / 1000. } else { 0. };
            let id = 0x0e000000 + if pilot { 100 } else { 0 } + v.id as u32;
            // Project map metres back to the hit silhouette at flying height.
            // Capitals have an elongated hull with batteries along its near edge.
            let radius = match v.kind {
                11 => 222.,
                17 => 20.,
                _ => v.r as f32,
            };
            let scale = (radius * unit * (1. - (height - water - 3.) / cam.distance))
                / bp.radius.to_f32().max(0.1);
            frame.units.push(UnitInstance {
                unit_id: id,
                blueprint: bp.id.0 as u32,
                owner_flags: if pilot { [5, 2, 10, 3][v.id as usize] } else { 1 },
                pos: pos.to_array(),
                prev_pos: pos.to_array(),
                heading,
                prev_heading: heading,
                bank: [bank, bank],
                radius: bp.radius.to_f32(),
                health: 1.,
                build: 1.,
                ..Default::default()
            }.with_scale(scale));
        }
        call::<()>(Request::Relief(edits));
        canvas::submit(Submission { camera: cam, time, frame: Some(frame) });
        Ok(())
    }
    query hud(ui: ~Ui) {
        let size = ui.size;
        let z = self.zoom;
        let h = self.pilots[self.local];
        let at = |x, y| self.point(x, y, size);
        let lo = at(0, 0);
        let hi = at(W, H);
        ui.polyline(@[lo, Vec2::new(hi.x, lo.y), hi, Vec2::new(lo.x, hi.y)], 2., rgb(BLUE, 0.65), true);
        for v in @self.objects {
            let q = at(v.x, v.y);
            let r = v.r as f32 * z;
            let col = rgb(v.tint, 0.98);
            let dir = Vec2::from_angle(v.angle as f32 * angles::TAU / 65536.);
            match v.kind {
                0..=13 => {
                    if v.aux & 256 != 0 {
                        let a = q.clamp(Vec2::new(50., 125. + r), size - Vec2::new(50., 72.));
                        if a != q {
                            ui.dot(a, 7., rgb(GOLD, 1.));
                        }
                        ui.label_centred(
                            a.x,
                            a.y - r - 22.,
                            pen::MICRO.tone(GOLD),
                            if v.kind == 11 {
                                BOSSES[self.map.region as usize]
                            } else {
                                TAGS[v.kind as usize]
                            },
                        );
                    } else if matches(v.kind, 0..=5 | 12) {
                        ui.label_centred(q.x, q.y - r - 19., pen::MICRO, TAGS[v.kind as usize]);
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
                        ring(ui, q, r + 4., BLUE, 0.92);
                    }
                    for (k, tint) in
                        [BLUE, GOLD, PAINT[2], PAINT[3], PAINT[1], PAINT[5]].into_iter().enumerate()
                    {
                        if v.aux & (1024 << k) != 0 {
                            ui.dot(q + Vec2::new(k as f32 * 8. - 18., r + 6.), 3.6, rgb(tint, 1.));
                        }
                    }
                }
                15 | 16 => {
                    let d = Vec2::splat(r);
                    ui.fill(Rect::new(q.x - r, q.y - r, 2. * r, 2. * r), rgb(v.tint, 0.14));
                    ui.polyline(
                        @[q - d, q + Vec2::new(r, -r), q + d, q + Vec2::new(-r, r)],
                        2.,
                        col,
                        true,
                    );
                    ui.label_centred(q.x, q.y, pen::MICRO, if v.kind == 15 { "BLOCK" } else { "LOW" });
                }
                17 => {
                    let p = self.pilots[v.id as usize];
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
                18 | 19 | 25 => {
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
                31 => ui.stroke(q, at(v.r, v.aux), 2., rgb(BLUE, 0.42)),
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
        if matches(b.phase, EXITS | STORE) {
            for j in 0..3 {
                let q = at(GATE_X[j], GATE_Y);
                let votes = self.pilots.iter().filter(|p| p.selection == j as i32 + 1).count();
                ring(ui, q, 90. * z, if votes > 0 { GOLD } else { BLUE }, 0.9);
                ui.fill_cut(Rect::new(q.x - 93., q.y - 26., 186., 54.), 8., rgb(DARK, 0.94));
                ui.label_centred(q.x, q.y - 9., pen::ITEM.tone(GOLD), REWARDS[b.gates[j] as usize]);
                ui.label_centred(
                    q.x,
                    q.y + 13.,
                    pen::CAPTION_TEXT,
                    @format(
                        "{}    E   {}",
                        if b.room == 28 {
                            ["West", "Centre", "East"][j]
                        } else {
                            MISSIONS[b.routes[j] as usize]
                        },
                        votes,
                    ),
                );
            }
            ui.label_centred(
                size.x / 2.,
                size.y / 2.,
                pen::ITEM,
                if b.phase == STORE { "E   /   Market" } else { "Gather at one gate  ·  E to confirm" },
            );
        }
        ui.fill(Rect::new(0., 0., size.x, 57.), rgb(DARK, 0.92));
        ui.label(
            18.,
            19.,
            pen::ITEM,
            @format(
                "{}   /   {:02}    {}",
                REGIONS[b.region as usize],
                b.room + 1,
                MISSIONS[b.mission as usize],
            ),
        );
        ui.label(18., 41., pen::CAPTION_ACCENT, @format("Reward    {}", REWARDS[b.reward as usize]));
        let objective = if b.phase == PREVIEW {
            "Seed preview".into()
        } else if b.phase != FLIGHT {
            "Choose a route".into()
        } else if b.mission == 5 {
            format("Survive  {}s", b.seconds)
        } else {
            format(
                "Targets   {}     {}   {}",
                b.targets,
                if b.power > 0 { "Cut power" } else { "" },
                if b.bonus == 1 { "Bonus  ·  destroy radar" } else { "" },
            )
        };
        ui.label_fit(size.x * 0.52, 28., size.x * 0.39, pen::ITEM.tone(GOLD), @objective);
        ui.label_right(
            size.x - 18.,
            18.,
            pen::BODY_TEXT,
            @format("{} Credits    +{} Salvage", h.credits, h.earned),
        );
        ui.label_right(
            size.x - 18.,
            40.,
            pen::CAPTION_DIM,
            "Amber blocks flight    ·    Blue stops shots",
        );
        if b.phase == FLIGHT && b.room == 0 && b.age < 165 {
            ui.fill_cut(Rect::new(size.x * 0.15, 64., size.x * 0.7, 32.), 6., rgb(DARK, 0.86));
            ui.label_fit(size.x*0.5,80.,size.x*0.66,pen::CAPTION_TEXT,"WASD   Fly      Mouse   Aim      LMB   Attack      Q   Special      Space   Dash      E   Interact");
        }
        let y = size.y - 44.;
        ui.fill(Rect::new(0., y, size.x, 44.), rgb(DARK, 0.94));
        ui.label(
            16.,
            y + 21.,
            pen::ITEM.tone(if h.hp * 3 < h.max { RED } else { BLUE }),
            @format("Hull {:.1} / {:.1}", h.hp as f32 / 100., h.max as f32 / 100.),
        );
        let ability =
            |t: i32| if t == 0 { "Ready".to_owned() } else { format("{:.1}s", t as f32 / 30.) };
        ui.label_fit(
            size.x * 0.52,
            y + 21.,
            size.x * 0.49,
            pen::BODY_TEXT,
            @format(
                "Space   {}      Q   {}      {}",
                ability(h.dash),
                ability(h.special / 100),
                if h.has(RESERVE_FIELD) {
                    format("Barrier   {}", ability(h.barrier))
                } else {
                    String::new()
                },
            ),
        );
        ui.label_right(
            size.x - 16.,
            y + 21.,
            pen::CAPTION_TEXT,
            if self.practice { "Practice   ·   Tab" } else { "Tab   /   Inspect" },
        );
    }
}
