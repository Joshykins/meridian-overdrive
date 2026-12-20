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
    let mut add = |k: usize, x: f32, y: f32, a: f32| {
        let Some(bp) = book.unit_by_key(CIVIC[race][k]) else {
            return;
        };
        let pos = (q + Vec2::new(x, y)).extend(ground).to_array();
        let id = 0x0f000000 + frame.units.len() as u32;
        let fit = if unit < 0.3 { 0.7 } else { 1. };
        frame.units.push(
            UnitInstance {
                unit_id: id,
                blueprint: bp.id.0 as u32,
                owner_flags: 7,
                pos,
                prev_pos: pos,
                heading: a,
                prev_heading: a,
                radius: bp.radius.to_f32(),
                health: 1.,
                build: 1.,
                ..Default::default()
            }
            .with_scale(fit),
        );
    };
    let s = unit * 40.;
    let side = if v.x < 800 { 1. } else { -1. };
    if matches(v.kind, 15 | 16 | 35 | 36) {
        add(
            if matches(v.kind, 15 | 35) { ((v.x + v.y) / 160 % 2) as usize } else { 2 },
            0.,
            0.,
            heading,
        );
        add(7, s * 1.42, -s * 1.35, heading);
        add(7, -s * 1.42, -s * 1.35, heading);
        add(7, -s * 1.42, s * 1.35, heading);
        add(7, s * 1.42, s * 1.35, heading);
    } else if v.aux % 3 == 0 {
        add(3, 0., 0., heading);
        add(7, side * s * 1.58, s * 0.94, heading);
        add(7, side * s * 1.58, -s * 0.94, heading);
    } else {
        add(4, -side * s, s, heading);
        add(4, -side * s, -s, heading);
        add(5, side * s, s, heading + angles::FRAC_PI_2);
        add(6, side * s, -s, heading);
    }
}
