// Show one concrete change at the effective level (grade and calibration
// stack). Units mirror the simulation: 30 ticks/s and hundredths of hull.
fn effect_value(k: usize, n: i32) -> (literal, String) {
    let pct = |base: i32, step: i32| format("{}%", base + n * step);
    let sec = |ticks: i32, step: i32| format("{:.2}s", (ticks + n * step) as f32 / RATE as f32);
    let amount = |base: i32, step: i32| format("{}", base + n * step);
    match k {
        MIRROR_SALVO => ("Attack bonus", pct(25, 10)),
        DOME_PULSE => ("Special bonus", pct(40, 15)),
        MIRROR_WAKE => ("Dash damage", amount(20, 5)),
        ESCORT => ("Drone interval", sec(75, -6)),
        BACKLASH => ("Return damage", amount(60, 20)),
        HULL_PLATING => ("Resistance", pct(12, 3)),
        INSULATION => ("Hazard resist", pct(50, 5)),
        RESERVE_FIELD => ("Recharge time", sec(360, -30)),
        HARD_RETURN => ("Return bonus", pct(75, 25)),
        BREACH => ("Exposure", pct(25, 3)),
        SHATTER_RING => ("Ring damage", amount(100, 25)),
        HOT_RESTART => ("Time saved", sec(15, 3)),
        CROSSFIRE => ("Bounce damage", pct(50, 10)),
        CLOSED_CIRCUIT => ("Time saved", sec(30, 3)),
        ARC_SHOT => ("Arc damage", amount(18, 4)),
        FORKED_BOLT => ("Arc damage", amount(35, 6)),
        STORM_EYE | SPOTTER | LINE_GUN => ("Drone interval", sec(60, -2)),
        LIVE_HULL => ("Shock damage", format("{:.1}", 45. + n as f32 * 7.5)),
        LONG_SIGHT | CLOSE_QUARTERS => ("Damage bonus", pct(20, 4)),
        DEEP_CELL => ("Recovery rate", pct(12, 4)),
        GROUND_ROD => ("Charge bonus", pct(60, 10)),
        LONG_ARC => ("Extra reach", pct(40, 10)),
        STATIC => ("Shock damage", amount(60, 10)),
        BRACE => ("Resistance", pct(30, 5)),
        OVERLOAD => ("Splash damage", amount(40, 8)),
        FIREFLY | FUSILIER | HIVE_QUEEN => ("Drone interval", sec(45, -2)),
        TAIL_GUN => ("Damage bonus", pct(25, 5)),
        HEAT_SINK => ("Hazard resist", pct(40, 5)),
        FIREBREAK => ("Patch duration", sec(120, 15)),
        SLOW_BURN => ("Extra burn time", sec(60, 12)),
        WIDE_DROP => ("Patch radius", amount(114, 4)),
        SMOLDER => ("Extra duration", sec(90, 15)),
        ORDNANCE => ("Damage bonus", pct(10, 2)),
        BLAST_MAT => ("Blast resist", pct(30, 5)),
        LONG_FUSE => ("Fuse bonus", pct(60, 10)),
        PACKED_SHELL => ("Added damage", amount(12, 2)),
        SHOT_GROUP => ("Splinter bonus", pct(25, 5)),
        NEEDLE_EYE | BLIND_SPOT => ("Crit chance", pct(15, 3)),
        DEAD_AIM => ("Crit chance", pct(25, 4)),
        FINE_POINT => ("Crit chance", pct(4, 1)),
        FIRST_LOOK => ("Damage bonus", pct(40, 6)),
        LOCK_ON => ("Mark duration", sec(120, 15)),
        CLEAN_KILL => ("Crit damage", pct(250, 10)),
        TRACERS => ("Crit window", sec(60, 6)),
        PURSUIT => ("Drone bonus", pct(40, 8)),
        COLD_READ => ("Time saved", format("{:.2}s", (3. + n as f32 * 0.5) / RATE as f32)),
        LANCE_TIP => ("Pierce damage", pct(75, 5)),
        CUT_THROUGH => ("Pierce damage", pct(60, 6)),
        QUICK_CYCLE => ("Attack rate", pct(12, 3)),
        CADENCE | CUT_LINE | DYING_STAR => ("Duration", sec(90, if k == CADENCE { 12 } else { 15 })),
        DEEP_BORE => ("Seam Cut bonus", format("{:.1}", 15. + n as f32 * 2.5)),
        FAST_FEED => ("Recovery rate", pct(35, 5)),
        SEVER => ("Shared damage", pct(25, 5)),
        ANCHOR => ("Well interval", sec(18, -2)),
        BALLAST => ("Resistance", pct(20, 4)),
        MASS_DRIVER => ("Special bonus", pct(20, 4)),
        HEAVY_CORE => ("Extra radius", pct(16, 3)),
        CRUSH => ("Crush damage", amount(15, 3)),
        LONG_REACH => ("Field radius", amount(288, 20)),
        RUN_AND_GUN => ("Attack rate", pct(30, 5)),
        FLYBY => ("Special bonus", pct(50, 10)),
        OVERTAKE => ("Dash bonus", pct(25, 5)),
        WINGMAN => ("Drone interval", sec(30, -2)),
        SLIPSTREAM => ("Speed duration", sec(60, 8)),
        TAILWIND => ("Flight speed", pct(15, 3)),
        LIGHT_FRAME => ("Cooldown cut", pct(15, 3)),
        CLOSE_PASS => ("Time saved", sec(8, 2)),
        REDLINE => ("Damage bonus", pct(25, 4)),
        BANK_TURN => ("Speed duration", sec(60, 8)),
        QUICK_DRAW => ("Time saved", format("{:.2}s", (3. + n as f32 * 0.5) / RATE as f32)),
        MANDIBLES => ("Damage bonus", pct(25, 5)),
        FORAGER => ("Extra repair", format("{:.1}", 1. + 0.2 * n as f32)),
        FULL_NEST => ("Shard cap", format("{}", 10 + n.min(2))),
        FEEDING => ("Extra lifespan", sec(60, 12)),
        MAGNET => ("Time saved", sec(15, 3)),
        REFIT => ("Time saved", sec(6, 1)),
        // Other tunable cores increase their direct hit multiplier in hit().
        _ => ("Direct damage", pct(100, 10)),
    }
}
const IMPROVED: u32 = 0x72ffac;
fn increase(ui: ~Ui, r: Rect, name: @str, before: @str, after: @str) {
    let at = Vec2::new(r.x + r.w * 0.71, r.mid_y());
    ui.label_fit_left(r.x + 8., at.y, r.w * 0.40, pen::CAPTION.tone(WHITE), name);
    ui.label_fit(r.x + r.w * 0.54, at.y, r.w * 0.20, pen::VALUE.tone(0xb1c6d5), before);
    // The Canvas font subset has no right arrow.
    let tip = at + Vec2::X * 7.;
    ui.stroke(at - Vec2::X * 8., tip, 2.5, rgb(IMPROVED, 1.));
    ui.polyline(@[at + Vec2::Y * 6., tip, at - Vec2::Y * 6.], 2.5, rgb(IMPROVED, 1.), false);
    ui.label_fit(r.x + r.w * 0.875, at.y, r.w * 0.21, pen::ITEM.tone(IMPROVED), after);
}
fn upgrade(ui: ~Ui, area: Rect, h: PilotLog, k: usize, promotion: bool) {
    ui.fill_cut(area, 7., rgb(IMPROVED, 0.065));
    ui.hline(area.x + 7., area.y, area.w - 14., rgb(IMPROVED, 0.43));
    let grade = (h.level(k) >> 4) as usize;
    let rank = h.level(k) & 15;
    let row = area.grid(1, 2, 0, 0.);
    if promotion {
        increase(ui, row, "Rarity", GRADES[grade], GRADES[grade + 1]);
    } else {
        increase(ui, row, "Level", @format("{rank}"), @format("{}", rank + 1));
    }
    let (name, current) = effect_value(k, h.boost(k));
    let (_, next) = effect_value(k, h.boost(k) + 1);
    increase(ui, area.grid(1, 2, 1, 0.), name, @current, @next);
}
