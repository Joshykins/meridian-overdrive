use super::*;

fn practice(players: u8) -> Run {
    Run::new(
        &ModeInput {
            players,
            map: "practice".into(),
            ..Default::default()
        },
        0,
        false,
        0,
    )
}

#[test]
fn four_missions_five_guardians_and_three_partial_repairs() {
    let mut r = practice(2);
    let mut bosses = Vec::new();
    let mut breaks = 0;
    let mut sectors = Vec::new();
    for _ in 0..120 {
        if r.status.phase == WON {
            break;
        }
        if r.status.phase == CHOICE {
            if r.deck.intermission != 0 {
                breaks += 1;
                assert_eq!(r.deck.repaired, 4);
                assert_eq!((r.pilots[0].hp, r.pilots[1].hp), (3, 2));
            }
            r.choose(1);
            continue;
        }
        if let Some(cache) = r.drops.cache {
            r.pilots[0].pos = cache;
            r.collect();
            assert_eq!(r.status.phase, CHOICE);
            continue;
        }
        if r.status.boss > 0 {
            let id = r.status.boss;
            bosses.push((r.status.wave, id));
            assert_eq!(r.deck.stages, if id == 5 { 4 } else { 3 });
            for stage in 1..=r.deck.stages {
                r.hp = r.max_hp * u32::from(r.deck.stages + 1 - stage) / u32::from(r.deck.stages);
                r.step();
                assert_eq!(r.deck.stage, stage);
            }
            r.hp = 0;
            r.pilots[0].hp = 1;
            r.pilots[1].hp = 0;
            r.resolve();
            assert_eq!(r.deck.cleared, u8::from(id == 5));
            assert_eq!(r.status.unlocked, u8::from(id == 5));
            for _ in 0..CLEAR_TICKS {
                r.step();
            }
        } else {
            sectors.push(r.mission.target);
            r.mission.done = r.mission.goal;
            r.resolve();
        }
    }
    assert_eq!(r.status.phase, WON);
    assert_eq!(bosses, [(1, 1), (2, 4), (2, 2), (3, 3), (4, 5)]);
    assert_eq!(
        sectors,
        [
            PLANE, SHIP, STRUCTURE, TURRET, BASE, SHIP, PLANE, SHIP, TURRET, BASE, STRUCTURE, SHIP,
            PLANE, TURRET, BASE
        ]
    );
    assert_eq!(breaks, 3);
    assert_eq!(r.progress.ranks, [0, 34, 0]);
    assert_eq!(r.log.picks, 34);
    assert_eq!(r.progress.renown, 0);
}

#[test]
fn no_timeout_and_no_bypass_of_fortifications() {
    let mut run = practice(1);
    run.pilots[0].pos = Point::at(18, 18);
    for _ in 0..4000 {
        run.friendly.clear();
        run.step();
    }
    assert_eq!(run.status.phase, PLAY);
    assert_eq!(run.mission.target, PLANE);
    run.tune("base", 3);
    for _ in 0..180 {
        run.step();
    }
    let travel = run.mission.scroll;
    let base = run.enemies.iter().find(|e| e.kind == BASE).unwrap();
    run.friendly.push(Bolt::new(
        &run.gear,
        Shot::new(base.pos, Angle::ZERO, 0, CYAN),
        true,
    ));
    run.step();
    assert_eq!(run.mission.scroll, travel);
    assert_eq!(run.mission.holding, 1);
    assert!(run
        .enemies
        .iter()
        .filter(|e| e.kind == BASE)
        .all(|e| e.hp == e.max_hp));
    assert_eq!(run.mission.goal, 4);
    for e in &mut run.enemies {
        if e.kind == TURRET {
            e.hp = 0;
        }
    }
    run.step();
    assert_eq!((run.mission.target, run.mission.goal), (BASE, 3));
    for e in &mut run.enemies {
        if e.kind == BASE {
            e.hp = 0;
        }
    }
    run.step();
    assert_eq!(run.status.phase, PLAY);
    assert_eq!(run.status.boss, 0);
    assert!(run.drops.cache.is_some());
    run.pilots[0].pos = Point::at(18, 18);
    for _ in 0..330 {
        run.step();
    }
    assert_eq!(run.log.missed, 1);
    assert_eq!(run.status.boss, 3);
    run.step();
    assert_eq!(run.mission.scroll, travel);
}

#[test]
fn offers_are_seeded_and_each_faction_keeps_a_live_choice() {
    let sequence = |seed| {
        let mut r = practice(1);
        r.tune("seed", seed);
        let mut offers = Vec::new();
        for i in 0..150 {
            r.draft();
            let cards = r.status.choices;
            let mut duos = 0;
            for (slot, id) in cards.into_iter().enumerate() {
                if let Some(pair) = duo_index(id) {
                    assert_eq!(r.mission.links & (1 << pair), 0);
                    duos += 1;
                } else {
                    assert_eq!(usize::from((id - 1) / 12), slot);
                }
            }
            assert!(duos <= 1);
            offers.push(cards);
            r.deck.sector = 0;
            r.choose(i % 3);
        }
        for (id, repeat) in r.status.choices.into_iter().zip([5, 16, 32]) {
            assert!(id == repeat || duo_index(id).is_some());
        }
        assert_eq!(r.gear.level(Overrule), 4);
        assert_eq!(r.gear.level(ShockFront), 1);
        assert_eq!(r.gear.level(Tribute), 1);
        offers
    };
    assert_eq!(sequence(93), sequence(93));
    assert_ne!(sequence(93), sequence(94));
}

#[test]
fn skyline_columns_are_distinct_and_the_targets_are_real() {
    let mut openings = Vec::new();
    let mut kinds = [false; 5];
    for group in 0..6 {
        let mut run = practice(1);
        run.age = 145 * group + 1;
        run.formations();
        run.frame();
        let opening: Vec<_> = run
            .sprites
            .iter()
            .filter(|s| (BASE..=PLANE).contains(&s.kind))
            .map(|s| (s.kind, s.x, s.y))
            .collect();
        assert!(!opening.is_empty());
        assert!(!openings.contains(&opening));
        openings.push(opening);
        let y = run.enemies[0].pos.1;
        run.step();
        assert!(run.enemies[0].pos.1 > y);
        for e in &mut run.enemies {
            kinds[(e.kind - BASE) as usize] = true;
            e.pos = Point::at(50 + i32::from(e.id) * 110, 200);
            run.friendly.push(Bolt::new(
                &run.gear,
                Shot::new(e.pos, Angle::ZERO, 0, CYAN),
                true,
            ));
            e.hp = 1;
        }
        run.attack();
        assert!(run.enemies.is_empty());
        assert_eq!(run.progress.kills as usize, openings.last().unwrap().len());
        run.frame();
        for (kind, _, _) in openings.last().unwrap() {
            assert!(run
                .sprites
                .iter()
                .any(|s| s.kind == BURST && s.shield == *kind));
        }
    }
    assert!(kinds.into_iter().all(|present| present));
}

#[test]
fn piercing_bursts_hit_each_enemy_once() {
    let mut r = practice(1);
    r.tune("weapon", 2);
    r.step();
    r.enemies[0].max_hp = 120;
    r.enemies[0].hp = 120;
    r.enemies[0].pos = Point::at(500, 300);
    let pos = r.enemies[0].pos;
    r.max_hp = 100;
    r.hp = 100;
    r.core = pos;
    r.friendly.push(Bolt::new(
        &r.gear,
        Shot::new(pos, Angle::ZERO, 0, CYAN),
        true,
    ));
    r.attack();
    r.attack();
    assert_eq!(r.hp, r.max_hp - r.gear.power());
    assert_eq!(r.enemies[0].hp, r.enemies[0].max_hp - r.gear.power());
}

#[test]
fn refit_spends_only_available_renown_and_pressure_requires_a_clear() {
    let mut r = Run::new(&ModeInput::default(), 123, true, 35);
    assert_eq!(r.gear.capacity(), 8);
    assert!(!r.refit(1));
    r.status.phase = REFIT;
    r.refit(ARTIFACT);
    assert!(!r.refit(2));
    assert!(r.refit(1));
    assert_eq!(r.deck.balance, 0);
    assert_eq!(r.progress.renown, 35);
    assert_eq!(r.gear.capacity(), 9);
    assert!(!r.refit(1));
    assert!(!r.refit(PRESSURE));
    r.deck.cleared = 1;
    for flag in 0..3 {
        assert!(r.refit(PRESSURE + flag));
    }
    r.refit(ARTIFACT + 1);
    r.refit(LAUNCH);
    assert_eq!((r.speed, r.density, r.traffic), (120, 135, 140));
    assert!(!r.refit(ARTIFACT));
    r.reward(500);
    assert_eq!(r.deck.experience, [0, 0]);
    assert_eq!((r.gear.spark, r.gear.shell), (0, 1));
    assert_eq!(r.deck.balance, 500);
    assert_eq!(r.status.best, 123);
}

#[test]
fn graze_once_then_hit_and_dash_protects() {
    let mut r = Run::new(&ModeInput::default(), 0, false, 0);
    let p = r.pilots[0].pos;
    r.pilots[0].shield = 0;
    r.hostile
        .push(Shot::new(p.offset(Point::at(15, 0)), Angle::ZERO, 0, ROSE));
    r.step();
    r.step();
    assert_eq!(r.status.grazes, 1);
    r.hostile[0].pos = p;
    r.step();
    assert_eq!(r.pilots[0].hp, 7);
    r.pilots[0].shield = 0;
    r.pilots[0].input.value = RIGHT | DASH;
    r.hostile
        .push(Shot::new(p.offset(Point::at(15, 0)), Angle::ZERO, 0, ROSE));
    r.step();
    assert_eq!(r.pilots[0].hp, 7);
    assert!(r.pilots[0].pos.0 > p.0);
    r.pilots[0].input.value = 0;
    for _ in 0..20 {
        r.step();
    }
    r.pilots[0].hp = 1;
    r.hostile
        .push(Shot::new(r.pilots[0].pos, Angle::ZERO, 0, ROSE));
    r.step();
    assert_eq!(r.status.phase, LOST);
}

#[test]
fn stress_four_pilots_at_maximum_traffic() {
    let mut run = practice(4);
    run.tune("density", 250);
    run.tune("speed", 50);
    run.tune("traffic", 150);
    run.tune("weapon", 1);
    run.tune("boss", 5);
    run.hp = run.max_hp / 4;
    for _ in 0..1500 {
        run.step();
        if run.status.phase == CHOICE {
            run.choose(2);
        }
        run.frame();
        assert!(run.sprites.len() <= MAX_SPRITES);
        assert_eq!(run.status.phase, PLAY);
    }
    assert!(run.hostile.len() >= 300);
}

#[test]
fn fresh_pilot_cannot_idle_through_the_opening() {
    let mut r = Run::new(&ModeInput::default(), 0, false, 0);
    r.pilots[0].input.value = AUTO | PRIMARY;
    for _ in 0..6000 {
        r.step();
        if r.status.phase == CHOICE {
            r.choose(1);
        }
        if r.status.phase != PLAY {
            break;
        }
    }
    assert_eq!(r.status.phase, LOST);
    assert_eq!(r.status.wave, 1);
    assert!(r.progress.renown > 0);
    assert_eq!(r.status.unlocked, 0);
}

#[test]
fn contact_only_from_aircraft_and_shares_hit_immunity() {
    let mut run = Run::new(&ModeInput::default(), 0, false, 0);
    run.step();
    let p = run.pilots[0].pos;
    run.pilots[0].shield = 0;
    run.enemies.truncate(1);
    run.enemies[0].kind = SHIP;
    run.enemies[0].pos = p;
    run.step();
    assert_eq!(run.pilots[0].hp, 8);
    run.enemies[0].kind = PLANE;
    run.hostile.push(Shot::new(p, Angle::ZERO, 0, ROSE));
    run.step();
    assert_eq!(run.pilots[0].hp, 7);
    assert_eq!(run.status.hit, 1);
    run.step();
    assert_eq!(run.pilots[0].hp, 7);
    run.pilots[0].shield = 0;
    run.enemies[0].pos = p;
    run.pilots[0].input.value = DASH | RIGHT;
    run.step();
    assert_eq!(run.pilots[0].hp, 7);
}

#[test]
fn mixed_patrons_turn_dashes_into_bursts_grazes_into_clears_and_cover_into_piercing() {
    let mut r = practice(1);
    r.tune("weapon", 1);
    for (i, boon) in [
        (0, ChainLightning),
        (1, Schism),
        (0, Bulkhead),
        (2, Slipstream),
        (0, ShockFront),
        (1, FinalWord),
    ] {
        r.draft();
        r.status.choices[i] = boon as u8;
        r.choose(i);
    }
    assert_eq!(r.mission.links, 0);
    for pair in 0..4 {
        r.draft();
        r.status.choices[0] = FIRST_DUO + pair;
        r.choose(0);
    }
    assert_eq!(r.mission.links, STORM | HALO | AEGIS | boons::LIVE_WIRE);
    r.age = 24;
    r.pilots[0].input.value = DASH | RIGHT;
    r.step();
    assert_eq!(r.friendly.len(), 28);
    r.pilots[0].input.value = AUTO | PRIMARY;
    r.friendly.clear();
    for _ in 0..5 {
        r.step();
    }
    assert_eq!(r.friendly.len(), 2);
    assert!(r.friendly.iter().all(|b| b.pierce));
    r.status.grazes = 5;
    r.pilots[0].shield = 0;
    r.pilots[0].thrust = 0;
    for x in [15, 80, 260] {
        r.hostile.push(Shot::new(
            r.pilots[0].pos.offset(Point::at(x, 0)),
            Angle::ZERO,
            0,
            ROSE,
        ));
    }
    r.step();
    assert_eq!(r.hostile.len(), 1);
}

#[test]
fn each_lane_adds_more_defenses_fighters_and_hostile_fire() {
    let mut prev = (0, 0, 0);
    for mission in 1..=3 {
        let mut r = practice(1);
        r.tune("base", mission);
        let hull: u32 = r.enemies.iter().map(|e| e.hp).sum();
        let (mut planes, mut shots) = (0, 0);
        for _ in 0..600 {
            r.friendly.clear();
            r.step();
            planes += r
                .enemies
                .iter()
                .filter(|e| e.kind == PLANE && e.pos.1 > 0)
                .count();
            shots += r.hostile.len();
        }
        eprintln!(
            "mission {mission}: {planes} aircraft ticks, {shots} shot ticks, {hull} defense hull"
        );
        assert!(planes > prev.0 && shots > prev.1 && hull > prev.2);
        prev = (planes, shots, hull);
    }
}

#[test]
fn signature_boons_reflect_pierce_and_intercept() {
    let mut r = practice(1);
    r.gear.levels[ShockFront as usize] = 1;
    let p = r.pilots[0].pos;
    r.hostile.push(Shot::new(
        p.offset(Point::at(-50, 0)),
        Angle::ZERO,
        30,
        ROSE,
    ));
    r.pilots[0].input.value = DASH | RIGHT;
    r.step();
    assert!(r.hostile.is_empty());
    assert!(r.friendly[0].shot.delta.0 < 0);
    r.friendly.clear();
    r.gear.levels[Mandate as usize] = 1;
    r.pilots[0].volleys = 3;
    r.tune("weapon", 1);
    r.pilots[0].input.value = PRIMARY;
    r.age = 29;
    r.step();
    assert_eq!(r.friendly.len(), 3);
    assert!(r.friendly.iter().all(|b| b.pierce));
    r.gear.levels[RoyalGuard as usize] = 1;
    r.pilots[0].thrust = 0;
    let guard = r.pilots[0].satellite(r.age + 1);
    r.hostile.push(Shot::new(guard, Angle::ZERO, 0, ROSE));
    r.step();
    assert!(r.hostile.is_empty());
    assert_eq!(r.pilots[0].guard, 90);
}

// Sample steering at 100 ms intervals. Pick the direction with the most
// clearance from incoming fire over the next quarter second.
fn evade(r: &Run) -> i64 {
    let p = &r.pilots[0];
    let speed = [100, 68, 84][r.gear.airframe];
    let mut best = (i32::MIN, 0);
    for (cmd, dx, dy) in [
        (0, 0, 0),
        (LEFT, -1, 0),
        (RIGHT, 1, 0),
        (UP, 0, -1),
        (DOWN, 0, 1),
        (UP | LEFT, -1, -1),
        (UP | RIGHT, 1, -1),
        (DOWN | LEFT, -1, 1),
        (DOWN | RIGHT, 1, 1),
    ] {
        let mut score = 2000;
        let speed = if dx != 0 && dy != 0 {
            speed * 181 / 256
        } else {
            speed
        };
        for t in [3, 6, 9, 12, 15] {
            let x = (p.pos.0 + dx * speed * t).clamp(18 * UNIT, 1182 * UNIT);
            let y = (p.pos.1 + dy * speed * t).clamp(18 * UNIT, 782 * UNIT);
            for b in &r.hostile {
                let delta = Point(
                    (x - b.pos.0 - b.delta.0 * t) / UNIT,
                    (y - b.pos.1 - b.delta.1 * t) / UNIT,
                );
                score = score.min(delta.0 * delta.0 + delta.1 * delta.1 + t * 5);
            }
            for e in &r.enemies {
                if e.kind == PLANE
                    && Point(x, y).near(
                        e.pos
                            .offset(Point(0, t * UNIT * (5 + r.tier().min(3) as i32))),
                        32,
                    )
                {
                    score = 0;
                }
            }
        }
        // Return toward the lower half between threats and line up
        // further down the cache path before crossing it.
        let destination = r.drops.cache.map_or(Point::at(600, 605), |drop| {
            Point(drop.0, (drop.1 + 180 * UNIT).min(660 * UNIT))
        });
        let travel = Point(p.pos.0 + dx * speed * 6, p.pos.1 + dy * speed * 6);
        if score == 2000 && p.pos.near(destination, 55) && cmd != 0 {
            score -= 1;
        } else if score == 2000 && !p.pos.near(destination, 55) {
            score -= travel.distance2(destination).isqrt() / 50;
        }
        if score > best.0 {
            best = (score, cmd);
        }
    }
    // Track caches while there is time to dodge. Retain the survival
    // constraint when the next move would put us directly in danger.
    let steer = if let Some(cache) = r.drops.cache.filter(|_| best.0 > 210) {
        let delta = cache.0 - p.pos.0;
        if delta.abs() < 20 * UNIT {
            best.1 & (UP | DOWN)
        } else if delta > 0 {
            RIGHT
        } else {
            LEFT
        }
    } else {
        best.1
    };
    // Release the beam to evade. Bank a full swarm for Pilum.
    let light = match r.gear.weapon {
        0 if steer != 0
            && (best.0 < 1500 || r.drops.cache.is_some() || r.log.ticks.is_multiple_of(18)) =>
        {
            0
        }
        _ => PRIMARY,
    };
    steer
        | light
        | if p.special == 0 && (r.hp > 0 || !r.enemies.is_empty()) {
            SPECIAL
        } else {
            0
        }
        | if r.hp > 0 && r.core.1 > 0 { WAKE } else { 0 }
        | AUTO
        | if steer == 0 { FOCUS } else { 0 }
        | if best.0 < 210 && p.shield < 3 {
            DASH
        } else {
            0
        }
}

#[test]
fn purchased_rescue_is_spent_only_once() {
    let mut r = Run::new(&ModeInput::default(), 0, false, 500);
    r.status.phase = REFIT;
    r.refit(ARTIFACT);
    assert!(r.refit(4));
    r.refit(LAUNCH);
    for attempt in 0..2 {
        r.pilots[0].hp = 1;
        r.pilots[0].shield = 0;
        r.hostile
            .push(Shot::new(r.pilots[0].pos, Angle::ZERO, 0, ROSE));
        r.step();
        if attempt == 0 {
            assert_eq!((r.pilots[0].hp, r.pilots[0].shield), (3, 120));
            r.status.wave = 2;
            r.begin();
        }
    }
    assert_eq!(r.status.phase, LOST);
}

#[test]
fn mixed_fighters_keep_their_hull_dash_and_weapon() {
    let mut input = ModeInput {
        players: 3,
        ..Default::default()
    };
    for i in 0..3 {
        input.values.0.insert(format!("pilot.{i}"), i);
    }
    let mut r = Run::new(&input, 0, false, 0);
    for p in &mut r.pilots {
        p.input.value = DASH | RIGHT | PRIMARY;
    }
    r.fly();
    assert_eq!(
        r.pilots.iter().map(|p| (p.hp, p.dash)).collect::<Vec<_>>(),
        [(8, 96), (9, 120), (7, 120)]
    );
    assert_eq!(r.arcs.len(), 1);
    r.pilots[2].input.value = 0;
    r.fly();
    assert_eq!(r.friendly.len(), 2);
    assert_eq!(r.friendly[0].shot.tint, ANTIMATTER);
    assert_eq!(r.friendly[1].kind, DISC);
    assert_eq!(r.friendly[1].bounces, 3);
    r.status.wave = 2;
    r.begin();
    assert_eq!(r.pilots.iter().map(|p| p.hp).collect::<Vec<_>>(), [8, 9, 7]);
}

#[test]
#[ignore = "18 full campaign attempts, run with --release --ignored"]
fn pacing() {
    let mut wins = [0u32; 2];
    let mut seconds_total = [0; 2];
    let mut picks_total = [0; 2];
    for seed in [0, 41, 137] {
        for fighter in 0..3 {
            for strong in [false, true] {
                let mut input = ModeInput::default();
                input.values.0.insert("airframe".into(), fighter);
                let mut r = Run::new(&input, 0, false, 0);
                r.tune("seed", seed);
                r.status.phase = REFIT;
                if strong {
                    r.log.ranks = REFIT_CAPS;
                    r.log.experience[0] = 120;
                }
                r.refit(ARTIFACT);
                r.refit(LAUNCH);
                let mut times = [0; 4];
                let mut bosses = [0; 6];
                let mut misses = [0; 4];
                let mut stages = [0; 6];
                for t in 0..220000 {
                    while r.status.phase == CHOICE {
                        r.choose(if r.progress.midwave == ROUTING {
                            // A damaged pilot may take the supply flight. The
                            // other pilots alternate between named sponsors.
                            if r.pilots[0].hp <= 3 && r.status.choices[2] != WAKE_DEPOT {
                                2
                            } else {
                                r.log.picks as usize % 2
                            }
                        } else {
                            let fallback = r.log.picks as usize % 3;
                            if r.pilots[0].hp <= 3 {
                                r.status
                                    .choices
                                    .iter()
                                    .position(|&id| id == Bulkhead as u8 || id == RepairPulse as u8)
                                    .unwrap_or(fallback)
                            } else {
                                fallback
                            }
                        });
                    }
                    if r.status.phase == WON {
                        break;
                    }
                    let slot = r.status.wave as usize - 1;
                    times[slot] += 1;
                    let id = r.status.boss as usize;
                    bosses[id] += 1;
                    stages[id] = stages[id].max(r.deck.stage);
                    if r.progress.midwave == EXITING {
                        let p = &mut r.pilots[0];
                        let x = if matches!(r.mission.offers[0], TURRET | CORE) {
                            600
                        } else if p.hp <= 3 && r.status.choices[2] != WAKE_DEPOT {
                            980
                        } else {
                            220 + 380 * i32::from(r.log.picks % 2)
                        };
                        let gate = Point::at(x, 265);
                        p.input.value = if p.pos.near(gate, 60) {
                            ENTER_GATE
                        } else {
                            let axis = |d: i32, neg, pos| {
                                if d < -8 * UNIT {
                                    neg
                                } else if d > 8 * UNIT {
                                    pos
                                } else {
                                    0
                                }
                            };
                            axis(gate.0 - p.pos.0, LEFT, RIGHT) | axis(gate.1 - p.pos.1, UP, DOWN)
                        };
                    } else if t % 3 == 0 {
                        r.pilots[0].input.value = evade(&r);
                    }
                    r.step();
                    if r.status.hit != 0 {
                        misses[slot] += 1;
                    }
                    if r.status.phase == LOST {
                        break;
                    }
                }
                let seconds = times.iter().sum::<u32>() / HZ;
                eprintln!(
                    "outcome {} picks {} missed {} earned {}",
                    r.status.phase, r.log.picks, r.log.missed, r.log.earned
                );
                if r.status.phase == LOST {
                    eprintln!(
                        "loss seed {seed}, fighter {fighter}, upgraded {strong}, mission {}",
                        r.status.wave
                    );
                    continue;
                }
                assert_eq!(r.status.phase, WON);
                assert_eq!(&stages[1..], &[3, 3, 3, 3, 4]);
                assert_eq!(r.log.picks + r.log.missed + r.stations, 34);
                assert!(
                    (400..=2200).contains(&seconds),
                    "seed {seed}, fighter {fighter} time {seconds}"
                );
                wins[strong as usize] += 1;
                seconds_total[strong as usize] += seconds;
                picks_total[strong as usize] += u32::from(r.log.picks);
                eprintln!(
                "seed {seed}, fighter {fighter}, upgraded {strong}, {seconds}s, missions {:?}, encounters {:?}, hits {misses:?}, ranks {:?}, phases {stages:?}",
                times.map(|t| t / HZ), bosses.map(|t| t / HZ), r.progress.ranks,
            );
            }
        }
    }
    eprintln!(
        "Fresh and veteran totals, wins {wins:?}, picks {picks_total:?}, elapsed {seconds_total:?}"
    );
    assert!(wins[0] >= 3 && wins[1] >= 8);
    for i in 0..2 {
        assert!(picks_total[i] >= wins[i] * 28);
    }
    assert!(seconds_total[0] / wins[0] > seconds_total[1] / wins[1]);
}

#[test]
fn beam_stops_at_the_first_target_cannon_splashes_and_disc_rebounds() {
    for weapon in 0..3 {
        let mut r = practice(1);
        r.tune("weapon", weapon);
        r.age = 1;
        r.formations();
        r.enemies.truncate(2);
        for (i, e) in r.enemies.iter_mut().enumerate() {
            e.pos = Point::at(600, 500 - i as i32 * 100);
            e.hp = 500;
            e.max_hp = 500;
        }
        r.pilots[0].input.value = AUTO | PRIMARY;
        r.age = 0;
        r.fly();
        if weapon == 2 {
            r.pilots[0].input.value = AUTO;
            r.fly();
        }
        let power = if weapon == 1 { 55 } else { r.gear.power() };
        match weapon {
            0 => {
                assert_eq!(r.arcs.len(), 1);
                assert!(r.friendly.is_empty());
                assert_eq!(r.enemies[1].hp, 500);
            }
            1 => {
                for _ in 0..5 {
                    r.attack();
                }
                assert!(r.friendly.is_empty());
                assert_eq!(r.enemies[1].hp, 500 - power / 2);
            }
            _ => {
                for _ in 0..16 {
                    r.attack();
                }
                assert_eq!(r.friendly[0].bounces, 1);
                assert_eq!(r.enemies[1].hp, 500 - power);
            }
        }
        assert_eq!(r.enemies[0].hp, 500 - power);
    }
}

#[test]
fn disc_reflects_at_the_boundary_and_expires() {
    let mut r = practice(1);
    r.tune("weapon", 2);
    r.pilots[0].pos = Point::at(1182, 500);
    r.pilots[0].input.x = 1200;
    r.pilots[0].input.y = 500;
    r.pilots[0].input.value = PRIMARY;
    r.fly();
    r.pilots[0].input.value = 0;
    r.fly();
    r.attack();
    r.attack();
    assert_eq!(r.friendly[0].bounces, 2);
    assert!(r.friendly[0].shot.delta.0 < 0);
    for _ in 0..300 {
        r.attack();
    }
    assert!(r.friendly.is_empty());
}

#[test]
fn kill_drops_are_visible_before_collection_and_renown_banks_once() {
    for (kills, kind) in [(0, RENOWN), (149, REPAIR), (44, WAKE_DROP)] {
        let mut r = Run::new(&ModeInput::default(), 0, false, 7);
        r.progress.kills = kills;
        r.age = 1;
        r.formations();
        let wreck = Point::at(400, 250);
        r.enemies[0].hp = 0;
        r.enemies[0].pos = wreck;
        r.attack();
        r.frame();
        assert_eq!(r.progress.kills, kills + 1);
        assert_eq!(r.progress.renown, 7);
        let drop = r.sprites.iter().find(|s| s.kind == kind).unwrap();
        assert_eq!((drop.x, drop.y), (400, 250));
        if kind == RENOWN {
            r.collect();
            r.frame();
            let moving = r.sprites.iter().find(|s| s.kind == RENOWN).unwrap();
            assert!(moving.x > 400 && moving.y > 250);
            assert_eq!(r.log.earned, 0);
            for _ in 0..30 {
                r.collect();
            }
            assert_eq!((r.progress.renown, r.deck.balance, r.log.earned), (8, 8, 1));
        } else {
            r.pilots[0].pos = wreck;
            r.pilots[0].hp = 1;
            r.collect();
            assert_eq!(r.pilots[0].hp, if kind == REPAIR { 2 } else { 1 });
            assert_eq!(r.log.wakes[0], u8::from(kind == WAKE_DROP));
        }
        r.frame();
        assert!(!r.sprites.iter().any(|s| s.kind == kind));
    }
}

#[test]
fn dead_pilot_cannot_claim_drops_and_wake_capacity_is_per_pilot() {
    let mut r = practice(2);
    r.cache(Next::Fight);
    let pos = r.drops.cache.unwrap();
    r.pilots[0].pos = pos;
    r.pilots[0].hp = 0;
    r.drops.spawn(REPAIR, pos, 1);
    for _ in 0..3 {
        r.drops.spawn(WAKE_DROP, pos, 1);
    }
    r.collect();
    assert_eq!(r.status.phase, PLAY);
    assert_eq!(r.log.wakes, [0; 4]);
    assert_eq!(r.pilots[0].hp, 0);

    r.pilots[1].pos = pos;
    r.pilots[1].hp -= 1;
    r.collect();
    assert_eq!(r.status.phase, CHOICE);
    assert_eq!(r.pilots[1].hp, r.gear.capacity());
    assert_eq!(r.log.wakes, [0, 2, 0, 0]);
    r.frame();
    assert_eq!(r.sprites.iter().filter(|s| s.kind == WAKE_DROP).count(), 1);
    r.choose(1);
    assert_eq!(r.log.picks, 1);
    r.pilots[0].hp = 1;
    r.collect();
    assert_eq!(r.log.wakes, [1, 2, 0, 0]);
    r.frame();
    assert!(!r.sprites.iter().any(|s| s.kind == WAKE_DROP));
}

#[test]
fn stored_wake_requires_a_charge_clears_fire_and_damages_visible_guardian() {
    let mut r = practice(1);
    r.boss(1);
    r.age = 95;
    r.log.wakes[0] = 1;
    r.hostile
        .push(Shot::new(Point::at(80, 80), Angle::ZERO, 0, ROSE));
    r.step();
    assert_eq!(r.log.wakes[0], 1);
    assert_eq!(r.hostile.len(), 1);
    assert_eq!(r.hp, r.max_hp);
    r.pilots[0].input.value = WAKE;
    r.step();
    assert_eq!(r.hp, r.max_hp);
    assert_eq!(r.hostile.len(), 1);
    r.frame();
    assert!(r.sprites.iter().any(|s| s.kind == SURGE_FX));
    for _ in 0..81 {
        r.pulses();
    }
    assert!(r.hostile.is_empty());
    assert_eq!(r.hp, r.max_hp - 1200);
    assert_eq!(r.status.score, 1200);
    assert_eq!(r.log.wakes[0], 0);
    r.frame();
    assert!(r
        .sprites
        .iter()
        .any(|s| s.kind == BURST && s.shield == WAKE_FX));
    r.hostile
        .push(Shot::new(Point::at(80, 80), Angle::ZERO, 0, ROSE));
    r.step();
    assert_eq!(r.hostile.len(), 1);
    assert_eq!(r.hp, r.max_hp - 1200);
}

#[test]
fn wake_breaks_towers_but_cannot_bypass_the_airfield_lock() {
    let mut r = practice(1);
    r.stronghold();
    for e in &mut r.enemies {
        e.pos.1 = 110 * UNIT;
    }
    r.log.wakes[0] = 2;
    r.pilots[0].input.value = WAKE;
    r.step();
    assert_eq!(r.log.wakes[0], 1);
    for _ in 0..45 {
        r.step();
    }
    assert_eq!(r.mission.target, BASE);
    assert!(!r
        .enemies
        .iter()
        .any(|e| matches!(e.kind, TURRET | STRUCTURE)));
    let base = r.enemies.iter().find(|e| e.kind == BASE).unwrap();
    assert_eq!(base.hp, base.max_hp);
    assert_eq!(r.log.wakes[0], 1);
    r.pilots[0].wake_cd = 1;
    for _ in 0..45 {
        r.step();
    }
    let base = r.enemies.iter().find(|e| e.kind == BASE).unwrap();
    assert_eq!(base.hp, base.max_hp - 180);
    assert_eq!(r.log.wakes[0], 0);
}

#[test]
fn holding_fire_does_not_pin_the_ship_during_salvage() {
    let mut r = practice(1);
    r.pilots[0].input.value = PRIMARY | RIGHT | AUTO;
    r.step();
    let x = r.pilots[0].pos.0;
    r.mission.done = r.mission.goal;
    r.resolve();
    r.step();
    assert!(r.pilots[0].pos.0 > x);
    assert!(r.arcs.is_empty() && r.pulses.is_empty());
    assert_eq!(r.pilots[0].released, 0);
}

#[test]
fn a_full_sector_queues_three_caches_and_waits_for_the_last_one() {
    let mut r = practice(1);
    r.mission.done = r.mission.goal / 3;
    r.resolve();
    let first = r.drops.cache.unwrap();
    r.collect();
    // A fast clear while the first cache is still falling must not replace it.
    r.mission.done = r.mission.goal;
    r.resolve();
    assert!(r.drops.cache.unwrap().1 > first.1);
    assert_eq!(r.drops.next, Next::Route);
    r.pilots[0].pos = first;
    r.step();
    assert_eq!(r.status.phase, CHOICE);
    r.choose(1);
    assert_eq!((r.log.picks, r.log.missed, r.deck.sector), (1, 0, 0));
    r.pilots[0].pos = Point::at(18, 18);
    for _ in 0..350 {
        r.step();
        if r.log.missed != 0 {
            break;
        }
    }
    assert_eq!((r.log.picks, r.log.missed, r.deck.sector), (1, 1, 0));
    r.pilots[0].pos = r.drops.cache.unwrap();
    r.step();
    assert_eq!(r.status.phase, CHOICE);
    r.choose(1);
    assert_eq!((r.log.picks, r.log.missed, r.deck.sector), (2, 1, 1));
    assert_eq!(r.mission.target, SHIP);
    assert_eq!(r.drops.next, Next::Fight);
    assert!(r.drops.cache.is_none());
}

#[test]
fn glaive_mastery_counts_distinct_boons_and_freezes_exactly_one_second() {
    let mut r = practice(1);
    for boon in [GravityWell, GravityWell, Breakwater, Stasis, Stasis] {
        r.draft();
        r.status.choices[2] = boon as u8;
        r.choose(2);
        let expected = if r.log.picks >= 4 { 1 << 8 } else { 0 };
        assert_eq!(r.log.legends, expected);
    }
    r.pilots[0].input.value = SPECIAL;
    for _ in 0..AEB_CHARGE {
        r.step();
        r.pilots[0].input.value = 0;
        assert_eq!(r.stasis, 0);
    }
    let pos = Point::at(100, 180);
    r.hostile.push(Shot::new(pos, Angle::ZERO, UNIT, ROSE));
    for _ in 0..HZ {
        r.step();
        assert_eq!(r.hostile[0].pos.0, pos.0);
    }
    assert_eq!(r.stasis, 0);
    r.step();
    assert_eq!(r.hostile[0].pos.0, pos.0 + UNIT);
}

#[test]
fn a_point_blank_burst_cannot_skip_an_entire_guardian_phase() {
    let mut r = practice(1);
    r.boss(3);
    r.age = 95;
    r.hp = 12604;
    r.boss_pass();
    assert_eq!(r.deck.stage, 2);
    let mut bolt = Bolt::new(&r.gear, Shot::new(r.core, Angle::ZERO, 0, CYAN), true);
    bolt.power = r.max_hp;
    r.friendly.push(bolt);
    r.step();
    assert_eq!(r.hp, 12604 - r.max_hp / 3);
    r.step();
    assert_eq!(r.deck.stage, 3);
}

#[test]
fn early_guardian_breaks_only_clear_a_pocket_but_final_breaks_clear_the_field() {
    for id in 1..=OBLIVION {
        let mut r = practice(1);
        r.boss(id);
        r.age = 96;
        r.boss_pass();
        for stage in 2..=r.deck.stages {
            r.hostile.clear();
            r.hostile.push(Shot::new(r.core, Angle::ZERO, 0, GOLD));
            r.hostile
                .push(Shot::new(Point::at(60, 760), Angle::ZERO, 0, ROSE));
            r.hp = r.max_hp - (r.max_hp * u32::from(stage - 1)).div_ceil(u32::from(r.deck.stages));
            r.boss_pass();
            assert_eq!(r.deck.stage, stage);
            if stage == r.deck.stages {
                assert!(r.hostile.is_empty());
            } else {
                assert_eq!(r.hostile.len(), 1);
                assert_eq!(r.hostile[0].tint, ROSE);
            }
            // A break is a single event rather than a persistent shield.
            r.hostile.push(Shot::new(r.core, Angle::ZERO, 0, CYAN));
            r.boss_pass();
            assert_eq!(r.hostile.last().unwrap().tint, CYAN);
        }
    }
}

#[test]
fn near_misses_emit_one_scored_event_per_pilot_in_the_right_place() {
    let mut r = practice(2);
    r.gear.levels[ClosePass as usize] = 2;
    r.pilots[1].shield = 0;
    let pos = r.pilots[1].pos.offset(Point::at(16, 0));
    for _ in 0..3 {
        r.hostile.push(Shot::new(pos, Angle::ZERO, 0, ROSE));
    }
    r.step();
    r.frame();
    let events = r
        .sprites
        .iter()
        .filter(|s| s.kind == NEAR_MISS_FX)
        .collect::<Vec<_>>();
    assert_eq!(events.len(), 1);
    let s = events[0];
    assert_eq!((s.seat, s.radius, s.angle), (1, 3, 225));
    assert_eq!(i32::from(s.x), pos.0 / UNIT);
    assert_eq!(r.status.score, 675);
    r.step();
    r.frame();
    assert!(!r.sprites.iter().any(|s| s.kind == NEAR_MISS_FX));
}

#[test]
fn cleared_squadron_withdraws_and_only_a_living_pilot_can_take_the_chosen_gate() {
    let mut r = Run::new(
        &ModeInput {
            players: 2,
            ..Default::default()
        },
        0,
        false,
        0,
    );
    r.step();
    let first = r.enemies[0].pos;
    r.cache(Next::Route);
    r.drops.cache = Some(Point::at(100, HEIGHT + 30));
    r.step();
    assert_eq!(r.progress.midwave, EXITING);
    assert!(r.enemies[0].pos.1 > first.1);
    let offered = r.mission.offers[2];
    let reward = r.status.choices[2];
    r.frame();
    assert_eq!(r.sprites.iter().filter(|s| s.kind == GATE).count(), 3);
    assert!(!r.sprites.iter().any(|s| s.kind == RING));
    r.pilots[0].pos = Point::at(220, 265);
    r.pilots[0].hp = 0;
    r.pilots[0].input.value = ENTER_GATE;
    r.pilots[1].input.value = ENTER_GATE;
    r.step();
    r.pilots[1].input.value = 0;
    r.pilots[1].pos = Point::at(980, 265);
    for _ in 0..160 {
        r.step();
    }
    assert!(r.enemies.is_empty() && r.hostile.is_empty());
    assert_eq!(r.deck.sector, 0);
    r.choose(1);
    assert_eq!(r.progress.midwave, EXITING);
    r.pilots[1].input.value = ENTER_GATE;
    r.step();
    assert_eq!(r.warp_sprite().unwrap().x, 980);
    for t in 0..WARP_END {
        assert_eq!(r.deck.sector, u8::from(t >= WARP_OUT));
        assert_eq!(r.warp_sprite().unwrap().strength, t);
        r.pilots[1].input.value = PRIMARY | DASH | SPECIAL | ENTER_GATE;
        assert!(r.hostile.is_empty() && r.friendly.is_empty());
        r.step();
    }
    assert!(r.warp.is_none());
    assert_eq!(r.pilots[1].pos.1, 620 * UNIT);
    assert_eq!(r.pilots[0].hp, 0);
    assert!(r.pilots[1].shield > 0);
    assert_eq!(
        (r.progress.midwave, r.deck.sector, r.mission.target, r.route),
        (0, 1, offered, reward)
    );
}

#[test]
fn no_enemy_tuning_change_on_reef_and_steeper_later_districts() {
    let mut run = practice(1);
    for (i, (hp, density)) in [(100, 100), (115, 120), (125, 135), (135, 145)]
        .into_iter()
        .enumerate()
    {
        run.status.wave = i as u32 + 1;
        assert_eq!((run.durability(), run.shot_density()), (hp, density));
    }
}
