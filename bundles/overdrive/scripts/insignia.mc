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
// Live portraits share four square renderer targets across the entire HUD.
fn sponsor_unit(ui: ~Ui, index: usize, s: usize, area: Rect) {
    let d = area.h.min(area.w);
    let square = Rect::new(area.x + (area.w - d) * 0.5, area.mid_y() - d * 0.5, d, d);
    ui.unit_showcase(index, PATRONS[s], square, -0.67 + 0.25 * (ui.time * 0.8 + s as f32).sin());
}
fn wallet(ui: ~Ui, area: Rect, kind: usize, text: @str) {
    let tint = reward_color(kind);
    let d = (area.h * 0.32).min(11.);
    let pad = d + 9.;
    ui.fill_cut(area, 6., rgb(0x06111d, 0.98));
    ui.fill_cut(area, 6., rgb(tint, 0.12));
    ui.hline(area.x + 6., area.bottom() - 1., area.w - 12., rgb(tint, 0.64));
    reward_seal(ui, Vec2::new(area.x + pad, area.mid_y()), d, kind, tint);
    ui.label_fit_left(area.x + pad * 2., area.mid_y(), area.w - pad * 2. - 6., pen::VALUE.tone(tint), text);
}
fn insignia(ui: ~Ui, area: Rect, k: usize, hot: bool, index: usize) {
    let [s, t] = CARDS[k].owners;
    let tone = PAINT[s];
    let other = if s != t { PAINT[t] } else { 0x284662 };
    let o = Vec2::new(area.x + area.w * 0.75, area.mid_y());
    let radius = (area.h * 0.255).min(area.w * 0.135);
    let time = ui.time * 0.48 + k as f32 * 0.13;
    engraving(ui, area, s, hot);
    let _clip = ui.clip_begin(area);
    for j in 0..24 {
        let phase = (j as f32 * 0.618 + time * 0.17).fract();
        let u = (j * 71 + k * 17) % 97;
        let start = Vec2::new(area.x + area.w * u as f32 / 97., area.bottom() - phase * area.h);
        ui.stroke(start, start + Vec2::new(3., -7.), 1.2, rgb(tone, (phase * angles::PI).sin() * 0.36));
    }
    for j in (1..=6).rev() {
        ui.dot(o, radius * (0.95 + j as f32 * 0.13), rgb(tone, 0.055));
    }
    ui.dot(o, radius, rgb(0x08172a, 0.98));
    ring(ui, o, radius, other, 0.9);
    let hex = [0, 1, 2, 3, 4, 5]
        .map(|n| o + Vec2::from_angle(n as f32 * angles::TAU / 6. + angles::FRAC_PI_2) * radius * 1.38);
    ui.polyline(@hex, 1.3, rgb(tone, if hot { 0.89 } else { 0.46 }), true);
    for p in hex {
        ui.diamond(p, if hot { 3.3 } else { 2. }, rgb(tone, 1.));
    }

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
    // An offer always has one live slot. A Duo alternates its two owners.
    let sponsor = if s == t || (ui.time * 0.4) as i32 % 2 == 0 { s } else { t };
    let width = area.w * 0.59;
    let model = Vec2::new(area.x + width * 0.5, area.mid_y());
    for n in 0..4 {
        ui.dot(model, area.h * (0.37 + n as f32 * 0.065), rgb(DARK, 0.11));
    }
    sponsor_unit(ui, index, sponsor, Rect::new(area.x, area.y - area.h * 0.11, width, area.h * 1.22));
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
    for c in 0..171 {
        if c == k || h.has(c) {
            continue;
        }
        if h.eligible(c) {
            continue;
        }
        if next.eligible(c) {
            opens.push(CARDS[c].name);
        } else if CARDS[c].groups.iter().any(|g| g.contains(@(k as u8))) {
            path.push(CARDS[c].name);
        }
    }
    if !opens.is_empty() {
        ("Makes eligible".into(), summary(@opens))
    } else if !path.is_empty() {
        ("Builds toward".into(), summary(@path))
    } else if !CARDS[k].gate.is_empty() {
        ("Requirement met".into(), CARDS[k].gate.into())
    } else {
        ("".into(), "".into())
    }
}
