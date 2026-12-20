import root::boon_art;
const PATRONS: [literal; 9] = [
    "aster_t2_mobile_shield",
    "aster_t3_sniper",
    "aster_t2_fire_bomber",
    "edict_t1_mobile_artillery",
    "edict_t1_scout",
    "edict_t1_tank",
    "regency_t2_gravity_bomber",
    "regency_t1_scout",
    "regency_t5_host",
];
const DOCTRINES: [literal; 9] = [
    "Reflection",
    "Lightning",
    "Burn",
    "Fuses",
    "Critical hits",
    "Piercing",
    "Gravity",
    "Momentum",
    "Swarm",
];
const INK: [u32; 4] = [0xb1c6d5, 0x79bdff, 0xd196ff, 0xffbd63];
// The old campaign has different sponsors. Use its animated ink by
// meaning, independent of the old reward IDs and old rarity rules.
fn icon(k: usize) -> u8 {
    let s = CARDS[k].owners[0];
    let f = k % 15;
    let glyphs = [
        [10, 11, 9, 12],
        [1, 2, 3, 4],
        [29, 30, 31, 32],
        [13, 14, 15, 16],
        [21, 22, 23, 24],
        [17, 18, 19, 20],
        [34, 35, 36, 33],
        [25, 26, 27, 28],
        [12, 4, 36, 23],
    ];
    match k {
        HULL_PLATING => 5,
        INSULATION => 8,
        RESERVE_FIELD => 11,
        HARD_RETURN => 10,
        BREACH => 21,
        HOT_RESTART => 7,
        _ => glyphs[s][(f + f / 4) % 4],
    }
}
fn insignia(ui: ~Ui, area: Rect, k: usize, hot: bool) {
    let [s, t] = CARDS[k].owners;
    let tone = PAINT[s];
    let other = if s != t { PAINT[t] } else { 0x284662 };
    let o = Vec2::new(area.x + area.w * 0.5, area.mid_y());
    let radius = area.h * 0.31;
    let time = ui.time * 0.48 + k as f32 * 0.13;
    ui.gradient_v(area, rgb(tone, if hot { 0.29 } else { 0.14 }), rgb(0x071322, 0.62));
    let _clip = ui.clip_begin(area);
    for j in 0..24 {
        let phase = (j as f32 * 0.618 + time * 0.17).fract();
        let u = (j * 71 + k * 17) % 97;
        let start = Vec2::new(area.x + area.w * u as f32 / 97., area.bottom() - phase * area.h);
        ui.stroke(start, start + Vec2::new(3., -7.), 1.2, rgb(tone, (phase * angles::PI).sin() * 0.36));
    }
    for side in [-1., 1.] {
        let color = if side < 0. { tone } else { PAINT[t] };
        for j in 0..6 {
            let offset = (j as f32 - 2.5) * radius * 0.27;
            let a = o + Vec2::new(side * radius, offset * 0.65);
            let b = o + Vec2::new(side * radius * (1.35 + 0.12 * (j % 2) as f32), offset);
            ui.polyline(@[a, b, b + Vec2::new(side * area.w * 0.44, 0.)], 1., rgb(color, 0.22), false);
            ui.dot(b, 2.2, rgb(color, 0.75));
        }
    }
    for j in (1..=6).rev() {
        ui.dot(o, radius * (0.95 + j as f32 * 0.13), rgb(tone, 0.055));
    }
    ui.dot(o, radius, rgb(0x08172a, 0.98));
    ring(ui, o, radius, other, 0.9);
    for j in 0..3 {
        let a = time + angles::TAU * j as f32 / 3.;
        ui.arc(o, radius * 1.09, a, a + 1.8, 2., rgb(if j == 1 { PAINT[t] } else { tone }, 0.85));
    }
    for j in 0..18 {
        let d = Vec2::from_angle(angles::TAU * j as f32 / 18. - time * 0.23);
        ui.stroke(o + d * (radius * 1.18), o + d * (radius * 1.26), 1.3, rgb(tone, 0.68));
    }
    if s == t {
        boon_art::sigil::draw(ui, o, radius * 0.69, icon(k), tone, time);
    } else {
        for (i, side) in [(s, -1.), (t, 1.)] {
            boon_art::sigil::draw(
                ui,
                o + Vec2::new(side * radius * 0.42, 0.),
                radius * 0.37,
                icon(i * 15),
                PAINT[i],
                time,
            );
        }
    }
    ui.clip_end(_clip);
}
fn summary(names: @[literal]) -> String {
    if names.len() > 2 {
        format("{} · {}  +{}", names[0], names[1], names.len() - 2)
    } else {
        names.join(" · ")
    }
}
fn route_note(h: PilotLog, k: usize) -> (String, String) {
    let mut next = h;
    next.install(k);
    let mut opens = List::new();
    let mut path = List::new();
    let mut lost = List::new();
    for c in 0..171 {
        if c == k || h.has(c) {
            continue;
        }
        if h.eligible(c) {
            if !next.eligible(c) {
                lost.push(CARDS[c].name);
            }
        } else if next.eligible(c) {
            opens.push(CARDS[c].name);
        } else if CARDS[c].groups.iter().any(|g| g.contains(@(k as u8))) {
            path.push(CARDS[c].name);
        }
    }
    if !lost.is_empty() {
        ("Closes".into(), summary(@lost))
    } else if !opens.is_empty() {
        ("Makes eligible".into(), summary(@opens))
    } else if !path.is_empty() {
        ("Builds toward".into(), summary(@path))
    } else if !CARDS[k].gate.is_empty() {
        ("Requirement met".into(), CARDS[k].gate.into())
    } else {
        ("".into(), "".into())
    }
}
