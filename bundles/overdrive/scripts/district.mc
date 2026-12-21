// Lots use Meridian's faction meshes. Their native footprints drive the
// renderer's paving, plazas and paths, so they stay fixed as the pilot moves.
const CIVIC: [[literal; 8]; 3] = [
    [
        "civilian_highrise",
        "civilian_exchange_tower",
        "civilian_depot",
        "civilian_rotunda",
        "civilian_hab_terrace",
        "civilian_solar_array",
        "civilian_cistern",
        "civilian_square_lamp",
    ],
    [
        "edict_city_charter",
        "edict_city_freehold",
        "edict_city_workhall",
        "edict_city_chancery",
        "edict_city_tenure",
        "edict_city_relay",
        "edict_city_square_lamp",
        "edict_city_square_lamp",
    ],
    [
        "regency_city_stack",
        "regency_city_stack_lapped",
        "regency_city_silos",
        "regency_city_audience",
        "regency_city_dwelling",
        "regency_city_pylon",
        "regency_city_square_lamp",
        "regency_city_square_lamp",
    ],
];
fn city_block(
    frame: ~RenderFrame,
    book: @Blueprints,
    v: Glyph,
    q: Vec2,
    ground: f32,
    race: usize,
    unit: f32,
) {
    let heading = if v.x < 800 { 0. } else { angles::PI };
    let mut add = |k: usize, x: f32, y: f32, a: f32, slot: u32| {
        let Some(bp) = book.unit_by_key(CIVIC[race][k]) else {
            return;
        };
        let pos = (q + Vec2::new(x, y)).extend(ground).to_array();
        let id = 0x0f000000 + v.id as u32 * 3 + slot;
        let fit = if unit < 0.3 { 0.7 } else { 1. };
        frame.units.push(
            UnitInstance {
                unit_id: id,
                blueprint: bp.id.0 as u32,
                owner_flags: if v.kind == 43 { KIND_WRECK | 7 } else { 7 },
                pos,
                prev_pos: pos,
                heading: a,
                prev_heading: a,
                radius: bp.radius.to_f32(),
                health: if v.kind == 43 { 0.7 } else { v.angle as f32 / 3. },
                build: 1.,
                ..Default::default()
            }
            .with_scale(fit),
        );
    };
    let s = unit * 40.;
    let side = if v.x < 800 { 1. } else { -1. };
    let angle = if v.aux == 5 { heading + angles::FRAC_PI_2 } else { heading };
    add(v.aux as usize, 0., 0., angle, 0);
    if v.aux == 3 && v.kind == 32 {
        add(7, side * s * 1.58, s * 0.94, heading, 1);
        add(7, side * s * 1.58, -s * 0.94, heading, 2);
    }
}

// Broken ridges of jointed rock. The lean of each face carries the summit
// inward. The smaller talus pieces break up the outline around the foot.
fn ridge(out: ~List<canvas::Scenery>, q: Vec2, z: f32, r: f32, seed: i32, coast: usize) {
    let phase = seed as f32 * 0.031;
    let mut add = |name: literal, at: Vec2, h: f32, heading: f32, scale: f32| {
        out.push(canvas::Scenery {
            model: name.into(),
            pos: at.extend(z + h * r).to_array(),
            heading,
            scale: r * scale,
        });
    };
    let cliffs = [
        "cliff_rock_e",
        "cliff_rock_f",
        "cliff_rock_g",
        "cliff_rock_h",
        "cliff_rock_i",
        "cliff_rock_j",
        "cliff_rock_k",
        "cliff_rock_l",
    ];
    for n in 0..6 {
        let a = phase + angles::TAU * n as f32 / 6.;
        let d = Vec2::from_angle(a);
        let height = 0.89 + 0.24 * (a * 2.4).cos();
        add(
            cliffs[((seed / 160 + n * 3) % 8) as usize],
            q + d * (r * 0.54),
            height * 0.42,
            a,
            height / 24.,
        );
        add(
            "rock_large",
            q + Vec2::from_angle(a + 0.42) * r * 0.68,
            -0.08,
            a + 1.,
            0.059 + 0.013 * (3. * a).sin(),
        );
    }
    // A broken crest above the folded cliff faces. Stagger the two summits
    // along the strike, then fill only the sheltered slope with small trees.
    let axis = Vec2::from_angle(phase);
    add("rock_large", q - axis * r * 0.23, 0.66, phase, 0.099);
    add("rock_large", q + axis * r * 0.19, 0.76, phase + 2., 0.085);
    add("rock_slab", q + axis * r * 0.09, 0.98, phase + 0.82, 0.051);
    // At most 36 props per mountain, comfortably below the scene cap
    // of 512 even on a twelve-peak map.
    for i in 0..12 {
        let a = phase + i as f32 * 2.4;
        let d = Vec2::from_angle(a);
        let slope = 0.5 + 0.5 * (a * 4.23).sin();
        let foot = q + d * r * (0.73 + 0.19 * slope);
        add("rock_small", foot, -0.028, a, 0.041 + 0.024 * slope);
        if coast < 6 && i % 3 != 0 && (a - phase).cos() < 0.52 {
            let conifer = if coast == 0 {
                "tree_palm"
            } else if coast < 4 {
                "tree_pine"
            } else {
                "tree_conifer"
            };
            add(conifer, foot + d.perp() * r * 0.062, -0.016, a, 0.022 + 0.026 * slope);
        }
    }
}
