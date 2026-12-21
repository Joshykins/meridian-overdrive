// Lots use Meridian's faction meshes. Their native footprints drive the
// renderer's paving, plazas and paths, so they stay fixed as the pilot moves.
const CIVIC: [[literal; 9]; 3] = [
    [
        "civilian_highrise",
        "civilian_exchange_tower",
        "civilian_depot",
        "civilian_rotunda",
        "civilian_hab_terrace",
        "civilian_solar_array",
        "civilian_cistern",
        "civilian_square_lamp",
        "civilian_sky_tower",
    ],
    [
        "edict_city_charter",
        "edict_city_freehold",
        "edict_city_workhall",
        "edict_city_chancery",
        "edict_city_tenure",
        "edict_city_relay",
        "edict_city_lodge",
        "edict_city_square_lamp",
        "edict_city_canon",
    ],
    [
        "regency_city_stack",
        "regency_city_stack_lapped",
        "regency_city_silos",
        "regency_city_audience",
        "regency_city_dwelling",
        "regency_city_pylon",
        "regency_city_dwelling_pair",
        "regency_city_square_lamp",
        "regency_city_spire",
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
        let fit = if slot == 0 {
            v.r as f32 * unit / bp.radius.to_f32().max(0.1)
        } else {
            unit * 2.5
        };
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
                health: if v.kind == 43 { 0.7 } else { v.angle as f32 / v.turret.max(1) as f32 },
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
    if matches(v.aux, 1 | 3 | 8) && v.kind == 32 {
        add(7, side * s * 1.58, s * 0.94, heading, 1);
        add(7, side * s * 1.58, -s * 0.94, heading, 2);
    }
}

// Tree stands occupy surveyed level lots only. A golden-angle spiral
// breaks up the grid, with two age classes and gaps around the outer row.
fn grove(out: ~List<canvas::Scenery>, q: Vec2, z: f32, r: f32, region: i32) {
    let phase = q.x * 0.113 + q.y * 0.091;
    for i in 0..17 {
        let a = phase + i as f32 * 2.4;
        let at = q + Vec2::from_angle(a) * r * ((i as f32 + 0.2) / 17.).sqrt();
        let tree = match region {
            0 | 3 => "tree_palm",
            1 => "tree_pine",
            _ => "tree_conifer",
        };
        out.push(canvas::Scenery {
            model: tree.into(),
            pos: at.extend(z - 0.4).to_array(),
            heading: a,
            scale: (0.7 + 0.2 * a.sin() + 0.24 * (i % 2) as f32) * r / 21.,
        });
    }
}
