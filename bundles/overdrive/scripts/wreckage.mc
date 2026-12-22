// The last flight of a lost fighter, and its rebuild. The simulation owns
// the clock and the drift over the ground. Everything here is drawn from the
// pilot's log, so a late or coalesced frame lands on the same beat.
//
// ARC burns: a fireball, a flat spin trailing fire, magazines cooking off.
// Edict seizes: the hull hangs in its own arcs, then drops like a stone.
// Regency unravels: a crimson breach and a corkscrew that sheds shards.
const HEAVY: [literal; 3] =
    ["aster_t3_strategic_bomber", "edict_t3_strategic_bomber", "regency_t3_strategic_bomber"];
const LIGHT: [literal; 3] = ["aster_t1_air_scout", "edict_t1_air_scout", "regency_t1_air_scout"];
const RACES: [literal; 3] = ["arc", "edict", "regency"];
// Rebuild light. ARC fabricators work in their own yellow-orange.
const FORGE: [u32; 3] = [0xffa445, 0x49ffb2, 0xff3874];
// The Edict hull seizes for this long before it falls.
const SEIZE: i32 = 25;
// A rebuilt hull is whole here. The rest of the rebuild flies clear.
const WHOLE: i32 = 38;
const COOKOFF: [i32; 3] = [13, 27, 45];

struct Descent [copy] {
    sky: FlightPlane,
    eye: Vec3,
    at: Vec2,
    plane: f32,
    distance: f32,
    top: f32,
    ground: f32,
    roof: bool,
}
extend Descent {
    // A point `out` arena units from the hull, at a share of the way down.
    // Returns its place on the camera ray and the size of an arena unit there.
    consume spot(out: Vec2, down: f32) -> (Vec3, f32) {
        let unit = self.sky.unit / (1. - ((self.top - self.plane) / self.distance).min(0.55));
        let altitude = self.top + (self.ground - self.top) * down;
        let z = ((altitude - self.plane) / self.distance).min(0.55);
        ((self.at + out * unit).extend(self.plane).lerp(self.eye, z), unit * (1. - z))
    }
}
struct Pose [copy] {
    down: f32,
    sway: Vec2,
    yaw: f32,
    pitch: f32,
    roll: f32,
}
fn ease(t: f32) -> f32 {
    let t = t.clamp(0., 1.);
    t * t * (3. - 2. * t)
}
fn last_pose(craft: usize, fall: i32, calm: bool) -> Pose {
    let f = fall.min(LANDING[craft]) as f32;
    let t = f / LANDING[craft] as f32;
    let k = if calm { 0.3 } else { 1. };
    match craft {
        0 => Pose {
            down: t * t,
            sway: Vec2::ZERO,
            yaw: k * 540. * t * t,
            pitch: k * 24. * t,
            roll: k * (22. * (f * 0.36).sin() + 14. * t),
        },
        1 => {
            let drop = ((f - SEIZE as f32) / (LANDING[1] - SEIZE) as f32).max(0.);
            let grip = if drop > 0. { 0. } else { k * (1. - t) };
            Pose {
                down: drop * drop,
                sway: Vec2::new((f * 2.9).sin(), (f * 3.7).cos()) * (1.6 * grip),
                yaw: k * 34. * drop,
                pitch: k * 16. * drop,
                roll: k * (-58. * drop * drop + 4. * grip * (f * 2.3).sin()),
            }
        }
        _ => {
            let turn = 0.21 * f;
            Pose {
                down: t.powf(1.6),
                sway: Vec2::new(turn.sin(), 1. - turn.cos()) * (k * 38. * (1. - t)),
                yaw: k * -430. * t,
                pitch: k * 18. * t,
                roll: k * 330. * t * t,
            }
        }
    }
}
fn died(frame: ~RenderFrame, book: @Blueprints, key: @str, at: Vec3, owner: u8, crash: bool) {
    let Some(bp) = book.unit_by_key(key) else { return; };
    if frame.events.len() >= 128 { return; }
    let pos = math::FxVec3::new(
        math::Fx::from_f32(at.x), math::Fx::from_f32(at.y), math::Fx::from_f32(at.z),
    );
    frame.events.push(if crash {
        SimEvent::AircraftCrashed { pos, blueprint: bp.id }
    } else {
        SimEvent::UnitDied { pos, blueprint: bp.id, owner, airborne: true, complete: true }
    });
}
extend Deck {
    query wreckage(frame: ~RenderFrame, fx: ~Edits, book: @Blueprints, v: Glyph, d: Descent) {
        let i = v.id as usize;
        let p = self.pilots[i];
        let craft = p.craft as usize;
        let owner = [5u32, 2, 10, 3][i];
        let calm = self.reduced_motion;
        let Some(bp) = book.unit_by_key(FRAMES[craft]) else { return; };
        let rebuilding = p.rebuild > 0;
        let age = REBUILD - p.rebuild;
        let mut pose = last_pose(craft, if rebuilding { self.fell[i] } else { p.fall }, calm);
        if rebuilding {
            let left = 1. - ease(age as f32 / WHOLE as f32);
            pose.down *= left;
            pose.sway *= left;
            // Finish the nearest whole turn so the nose ends on the heading.
            pose.yaw = (pose.yaw - (pose.yaw / 360.).round() * 360.) * left;
            pose.roll = (pose.roll - (pose.roll / 360.).round() * 360.) * left;
            pose.pitch *= left;
        }
        let landed = !rebuilding && p.fall >= p.landing();
        // Wreck meshes bed into the soil. On a roof, char the hull instead.
        let buried = landed && !d.roof;
        let (pos, unit) = d.spot(pose.sway, pose.down);
        let nose = -(v.angle as f32) * angles::TAU / 65536.;
        // The host poses a wreck by its heading and bank alone.
        let heading = nose + if buried { pose.yaw.to_radians() } else { 0. };
        let bank = if buried { [0.16, -0.12, 0.22][craft] } else { 0. };
        let seconds = (p.fall - p.landing()).max(0) as f32 / RATE as f32;
        let mut hull = UnitInstance {
            unit_id: 0x0f000000 + i as u32,
            blueprint: bp.id.0 as u32,
            owner_flags: if buried { KIND_WRECK | owner } else { owner },
            pos: pos.to_array(),
            prev_pos: pos.to_array(),
            heading,
            prev_heading: heading,
            radius: bp.radius.to_f32(),
            bank: [bank, bank],
            gait: [seconds, seconds, 1.],
            health: if rebuilding { 1. } else if buried { 0.7 } else { 0.04 },
            build: if rebuilding { ease((age as f32 + 1.) / WHOLE as f32) } else { 1. },
            ..Default::default()
        }.with_scale(27. * unit / bp.radius.to_f32().max(0.1));
        // Several simulation steps can share a frame. Play each beat once.
        let steps = (self.tick.saturating_sub(self.drawn_tick) as i32).clamp(1, 8);
        let clock = if rebuilding { age } else { p.fall };
        let beat = |k: i32| clock >= k && clock - steps < k;
        let turn = Transform::default().ypr(pose.yaw, pose.pitch, pose.roll);
        if rebuilding {
            if beat(WHOLE) && !calm { hull = hull.with_transit(true); }
            let glow = 1. - (age - WHOLE).max(0) as f32 / (REBUILD - WHOLE) as f32;
            fx.painted_model(frame, hull, turn, enamel(FORGE[craft], 0.42 * glow,
                1.15 + if craft == 2 { 2.2 } else { 0.7 } * glow));
            self.forge(frame, fx, book, craft, owner, age, pos, unit, d.sky);
            if beat(WHOLE) {
                fx.effect(@format("restored_{}", RACES[craft]), pos.to_array(),
                    (unit * 2.6).clamp(0.05, 12.), 1.);
            }
            return;
        }
        let heat = if craft == 1 && p.fall < SEIZE { p.fall as f32 / SEIZE as f32 } else { 0. };
        if buried {
            frame.units.push(hull);
        } else if landed {
            fx.painted_model(frame, hull, turn, enamel(0x6a5c54, 0.6, 0.75));
        } else {
            fx.painted_model(frame, hull, turn,
                enamel(FORGE[craft], 0.2 + heat * 0.6, 1.35 + heat * 1.7));
        }
        let effect = |fx: ~Edits, key: literal, at: Vec3, size: f32, gain: f32| {
            if fx.effects.len() < 128 {
                fx.effect(@format("{key}_{}", RACES[craft]), at.to_array(), (unit * size).clamp(0.05, 12.), gain);
            }
        };
        if beat(1) {
            // The Edict charge holds its hull together a while longer.
            died(frame, book, if craft == 1 { FRAMES[1] } else { HEAVY[craft] }, pos, owner as u8, false);
            effect(fx, "breach", pos, 3.1, if calm { 0.6 } else { 1.3 });
        }
        match craft {
            0 => {
                for (j, k) in COOKOFF.into_iter().enumerate() {
                    if beat(k) {
                        let out = Vec2::from_angle(j as f32 * 2.4 + 0.7) * 17.;
                        let (at, _) = d.spot(pose.sway + out, pose.down);
                        died(frame, book, "aster_t2_gunship", at, owner as u8, false);
                        effect(fx, "breach", at, 1.5, 0.9);
                    }
                }
            }
            1 => {
                if p.fall < SEIZE {
                    let grip = 1. - p.fall as f32 / SEIZE as f32;
                    self.arcs(frame, d, pose, 9, 40. + 60. * grip, 1.);
                    ripple(frame, pos, unit, 22. + 62. * grip, -0.16, FORGE[1], 0.9);
                }
                if beat(SEIZE) {
                    died(frame, book, FRAMES[1], pos, owner as u8, false);
                    effect(fx, "breach", pos, 2.2, 1.);
                }
            }
            _ => {
                if !landed && !calm {
                    // Plates peel off the spiral and hang behind it.
                    if let Some(shard) = book.unit_by_key("regency_t5_shard") {
                        for j in 0..9 {
                            let born = j * 7 + 3;
                            let life = p.fall - born;
                            if !(0..26).contains(@life) { continue; }
                            let from = last_pose(2, born, false);
                            let out = Vec2::from_angle(j as f32 * 2.4) * (8. + life as f32 * 2.6);
                            let (at, size) = d.spot(from.sway + out, from.down + life as f32 * 0.005);
                            let left = 1. - life as f32 / 26.;
                            fx.painted_model(frame, UnitInstance {
                                unit_id: 0x0f000100 + (i * 16) as u32 + j as u32,
                                blueprint: shard.id.0 as u32,
                                owner_flags: owner,
                                pos: at.to_array(), prev_pos: at.to_array(),
                                heading: j as f32, prev_heading: j as f32,
                                radius: shard.radius.to_f32(), health: 1., build: 1.,
                                ..Default::default()
                            }.with_scale(9. * size * left.max(0.1) / shard.radius.to_f32().max(0.1)),
                            Transform::default().ypr(life as f32 * 24., 0., life as f32 * 17.),
                            enamel(FORGE[2], 0.7, 1.7));
                        }
                    }
                }
            }
        }
        // Trail. Fire, cold sparks or shed plasma left where the hull was.
        let falling = !landed && (craft != 1 || p.fall > SEIZE);
        if falling {
            // Keep the fire off the nose, so the hull stays in sight.
            let pos = pos - direction(v.angle) * (unit * 17.);
            for k in (3..p.landing()).step_by(if calm { 6 } else { 3 }) {
                if beat(k) { effect(fx, "trail", pos, 1.5, 0.9); }
            }
            for k in (6..p.landing()).step_by(9) {
                if beat(k) && craft != 1 { died(frame, book, LIGHT[craft], pos, owner as u8, false); }
            }
        }
        if craft == 0 && !landed {
            // Torn panels keep the speed the hull had when it broke up.
            for j in 0..5 {
                let f = p.fall as f32;
                let out = Vec2::from_angle(j as f32 * 1.26 + 0.4) * (f * (1.1 + 0.25 * j as f32));
                let (at, size) = d.spot(out, (pose.down * 1.25).min(1.));
                fx.painted_model(frame, UnitInstance {
                    unit_id: 0x0f000100 + (i * 16) as u32 + j as u32,
                    pos: at.to_array(), prev_pos: at.to_array(), owner_flags: owner,
                    ..hull
                }.with_scale(27. * size / bp.radius.to_f32().max(0.1)),
                Transform { scale: [0.17, 0.09 + 0.02 * j as f32, 0.5], ..Default::default() }
                    .ypr(f * (9. + j as f32 * 3.), f * 13., f * 7.),
                enamel(0x4a4038, 0.75, 0.5));
            }
        }
        // Impact, then what is left of it burning.
        let land = p.landing();
        if beat(land) {
            died(frame, book, HEAVY[craft], pos, owner as u8, true);
            died(frame, book, FRAMES[craft], pos, owner as u8, false);
            effect(fx, "crash", pos, 4.2, if calm { 0.7 } else { 1.5 });
        }
        let since = p.fall - land;
        if (0..14).contains(@since) && !calm {
            let t = since as f32 / 14.;
            ripple(frame, pos, unit, 24. + 150. * t.sqrt(), 0.34, FORGE[craft], 1.4 * (1. - t));
        }
        if craft == 1 && since >= 0 {
            // The last charge runs to earth through the broken hull.
            let left = 1. - since as f32 / EMBERS as f32;
            if left > 0. { self.arcs(frame, d, pose, 5, 34. + 80. * left * left, 0.35 + 0.65 * left); }
        }
        for k in [6, 13, 22] {
            if beat(land + k) {
                let out = Vec2::from_angle(k as f32 * 1.9) * 15.;
                let (at, _) = d.spot(out, 1.);
                if craft != 1 { died(frame, book, LIGHT[craft], at, owner as u8, true); }
                effect(fx, "trail", at, 2., 1.1);
            }
        }
    }
    // Broken arcs jump out from the hull and never twice along one path.
    query arcs(frame: ~RenderFrame, d: Descent, pose: Pose, count: i32, reach: f32, gain: f32) {
        let phase = if self.reduced_motion { 0. } else { (self.tick / 2) as f32 };
        for j in 0..count {
            let mut angle = angles::TAU * j as f32 / count as f32 + (phase * 1.7 + j as f32).sin() * 0.5;
            let mut out = pose.sway;
            let (mut from, _) = d.spot(out, pose.down);
            for k in 0..4 {
                angle += 1.1 * (phase * 2.3 + j as f32 * 5.1 + k as f32 * 2.9).sin();
                out += Vec2::from_angle(angle) * (reach * 0.25);
                let (to, unit) = d.spot(out, pose.down);
                d.sky.beam(frame, from, to, 5. - k as f32, false, 0.9 * gain);
                if k == 3 { disc(frame, to, (to - from).normalize_or_zero(), unit * 5., FORGE[1], 3., gain); }
                from = to;
            }
        }
    }
    // Each race puts a hull together its own way.
    query forge(
        frame: ~RenderFrame, fx: ~Edits, book: @Blueprints,
        craft: usize, owner: u32, age: i32, at: Vec3, unit: f32, sky: FlightPlane,
    ) {
        let t = age as f32 / WHOLE as f32;
        let tint = FORGE[craft];
        if age >= WHOLE {
            let k = (age - WHOLE) as f32 / (REBUILD - WHOLE) as f32;
            ripple(frame, at, unit, 30. + 120. * k.sqrt(), 0.8, tint, 1.7 * (1. - k));
            return;
        }
        let spin = if self.reduced_motion { 0. } else { age as f32 };
        let flat = |angle: f32, r: f32| at + Vec2::from_angle(angle).extend(0.) * (r * unit);
        match craft {
            0 => {
                // Four fabricators work the hull from its corners.
                for j in 0..4 {
                    let a = j as f32 * angles::FRAC_PI_2 + 0.78;
                    let head = flat(a, 56. - 10. * t);
                    let sweep = flat(a + 2.6 * (spin * 0.31 + j as f32 * 1.7).sin(), 17.);
                    sky.beam(frame, head, sweep, 4.2, true, 0.9);
                    disc(frame, head, (at - head).normalize_or_zero(), unit * 9., tint, 3., 1.2);
                    disc(frame, sweep, (sweep - head).normalize_or_zero(), unit * 6., tint, 3., 1.4);
                    // Hot metal thrown off the weld.
                    if !self.reduced_motion && age % 4 == j && fx.effects.len() < 128 {
                        fx.effect("trail_arc", sweep.to_array(), (unit * 0.7).clamp(0.05, 12.), 0.7);
                    }
                }
            }
            1 => {
                // Ruled squares close on the hull, each a quarter turn on.
                for ring in 0..3 {
                    let k = (t * 1.5 + ring as f32 / 3.).fract();
                    let r = 104. - 74. * ease(k);
                    let a = 0.785 + ring as f32 * 0.26 * (1. - t);
                    for j in 0..4 {
                        let from = flat(a + j as f32 * angles::FRAC_PI_2, r);
                        let to = flat(a + (j + 1) as f32 * angles::FRAC_PI_2, r);
                        sky.beam(frame, from, to, 5., false, 0.4 + 0.6 * k);
                        disc(frame, from, (to - from).normalize_or_zero(), unit * 5., tint, 3., 0.4 + k);
                    }
                }
            }
            _ => {
                // The shed shards fly back and close into the hull.
                let Some(shard) = book.unit_by_key("regency_t5_shard") else { return; };
                for j in 0..14 {
                    let k = (t * 1.35 - j as f32 * 0.029).clamp(0., 1.);
                    if k >= 1. { continue; }
                    let a = j as f32 * 2.4 + k * k * 4.6;
                    let pos = flat(a, 124. * (1. - k * k) + 8.);
                    fx.painted_model(frame, UnitInstance {
                        unit_id: 0x0f000200 + owner * 16 + j as u32,
                        blueprint: shard.id.0 as u32,
                        owner_flags: owner,
                        pos: pos.to_array(), prev_pos: pos.to_array(),
                        heading: a + 2.1, prev_heading: a + 2.1,
                        radius: shard.radius.to_f32(), health: 1., build: 1.,
                        ..Default::default()
                    }.with_scale(17. * unit / shard.radius.to_f32().max(0.1)),
                    Transform::default(), enamel(tint, 0.7, 1.7));
                }
            }
        }
    }
    // How far the camera leans in on the local wreck.
    query drama() -> f32 {
        let h = self.pilots[self.local];
        if self.reduced_motion || !matches(self.map.phase, FLIGHT | DEFEAT) { return 0.; }
        if h.rebuild > 0 { return ease(h.rebuild as f32 / REBUILD as f32); }
        if h.fall == 0 { return 0.; }
        // With the squad still flying, give the view back after the crash.
        let waiting = h.spare == 0 && self.pilots.iter().any(|p| p.hp > 0 && p.offline == 0);
        let out = if waiting { ease((h.fall - h.landing() - 12) as f32 / 24.) } else { 0. };
        ease(h.fall as f32 / 22.) * (1. - out)
    }
    query shudder() -> Vec2 {
        let h = self.pilots[self.local];
        if self.reduced_motion || h.fall == 0 { return Vec2::ZERO; }
        let mut force = 0.;
        for (k, size) in [(1, 14.), (if h.craft == 1 { SEIZE } else { COOKOFF[1] }, 6.), (h.landing(), 20.)] {
            let t = h.fall - k;
            if (0..20).contains(@t) { force += size * (1. - t as f32 / 20.).powi(3); }
        }
        let f = h.fall as f32;
        Vec2::new((f * 2.7).sin(), (f * 3.9).cos()) * force
    }
    update casualty_audio(ui: ~Ui, before: @[PilotLog]) {
        let gain = self.fx_gain;
        let here = self.pilots[self.local];
        for i in 0..self.pilots.len().min(before.len()) {
            let p = self.pilots[i];
            let prev = before[i];
            if p.rebuild > prev.rebuild { self.fell[i] = prev.fall; }
            if gain <= 0. || !p.down() { continue; }
            let own = i == self.local;
            let level = gain * if own { 1. } else { 0.5 };
            let pan = if own { 0. } else { ((p.x - here.x) as f32 / 740.).clamp(-0.75, 0.75) };
            let race = RACES[p.craft as usize];
            let hit = |k: i32| prev.fall < k && p.fall >= k;
            if p.rebuild > prev.rebuild {
                ui.audio.cue(@format("od_revive_{race}"), level, pan, 1.);
            }
            if hit(1) { ui.audio.cue(@format("od_down_{race}"), level, pan, 1.); }
            if p.craft == 0 {
                for (j, k) in COOKOFF.into_iter().enumerate() {
                    if hit(k) { ui.audio.cue("od_cookoff", level, pan, 1.08 - j as f32 * 0.09); }
                }
            }
            if hit(p.landing()) { ui.audio.cue(@format("od_crash_{race}"), level, pan, 1.); }
        }
    }
    query casualty_notice(ui: ~Ui, h: PilotLog) {
        let w = ui.size.x;
        let y = ui.size.y;
        let building = h.rebuild > 0;
        let craft = h.craft as usize;
        let tint = if building { FORGE[craft] } else { RED };
        let shock = if building { 0. } else { (1. - h.fall as f32 / 16.).max(0.) };
        let edge = rgb(if building { tint } else { 0xff253c },
            if self.reduced_motion { 0.08 } else { 0.07 + 0.55 * shock * shock });
        let clear = rgb(0x000000, 0.);
        let d = y * 0.17;
        ui.gradient_h(Rect::new(0., 0., d, y), edge, clear);
        ui.gradient_h(Rect::new(w - d, 0., d, y), clear, edge);
        ui.gradient_v(Rect::new(0., 0., w, d), edge, clear);
        ui.gradient_v(Rect::new(0., y - d, w, d), clear, edge);
        if self.map.phase == DEFEAT { return; }
        let a = Rect::new(w * 0.5 - 165., y - 130., 330., 38.);
        ui.fill_cut(a, 8., rgb(if building { DARK } else { 0x440f1c }, 0.96));
        ui.brackets(a, 9., rgb(tint, 0.9));
        let squad = self.pilots.iter().any(|p| p.hp > 0 && p.offline == 0);
        let text = if building {
            "Rebuilding"
        } else if h.fall < h.landing() {
            "Ship destroyed"
        } else if h.spare != 0 {
            "Recovery"
        } else if squad {
            "Squadmates can hold E at your wreck"
        } else {
            "Ship destroyed"
        };
        ui.label_centred(w * 0.5, a.mid_y() - if building { 4. } else { 0. },
            pen::ITEM.tone(if building { WHITE } else { 0xffb4a0 }), text);
        if building {
            let k = 1. - h.rebuild as f32 / REBUILD as f32;
            ui.fill(Rect::new(a.x + 14., a.bottom() - 9., a.w - 28., 3.), rgb(0x314453, 1.));
            ui.fill(Rect::new(a.x + 14., a.bottom() - 9., (a.w - 28.) * k, 3.), rgb(tint, 1.));
        }
    }
}
