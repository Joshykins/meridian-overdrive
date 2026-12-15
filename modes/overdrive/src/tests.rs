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
fn sprint_midpoints_choices_and_boss_clear() {
    for weapon in 0..3 {
        let mut run = practice(1);
        run.tune("waves", 3);
        run.tune("seconds", 10);
        run.tune("weapon", weapon);
        run.pilots[0].input.value = AUTO;
        for wave in 1..=2 {
            for mid in [1, 0] {
                for _ in 0..300 {
                    assert_eq!(run.status.phase, PLAY);
                    run.step();
                }
                assert_eq!(run.status.phase, CHOICE);
                assert_eq!(run.status.wave, wave);
                assert_eq!(run.progress.midwave, mid);
                let bullets = run.hostile.len();
                run.choose(1);
                assert_eq!(run.status.phase, PLAY);
                if mid == 1 {
                    assert_eq!(run.hostile.len(), bullets);
                    assert_eq!(run.age, 300);
                } else {
                    assert!(run.hostile.is_empty());
                    assert_eq!(run.age, 0);
                }
            }
        }
        assert_eq!(run.status.boss, 1);
        assert_eq!(run.progress.ranks, [0, 4, 0]);
        for _ in 0..6000 {
            run.step();
            if run.status.phase == CHOICE {
                assert_eq!(run.progress.midwave, 1);
                assert!(run.hp <= run.max_hp / 2);
                run.choose(0);
            }
            if run.status.phase == WON {
                break;
            }
        }
        assert_eq!(
            run.status.phase, WON,
            "weapon {weapon}, remaining HP {}",
            run.hp
        );
        assert_eq!(run.progress.ranks, [1, 4, 0]);
        assert_eq!(run.status.unlocked, 1);
        assert!(run.status.score >= 5000);
        assert!(run.progress.kills > 1);
        assert_eq!(run.progress.renown, 0);
    }
}

#[test]
fn offers_are_seeded_and_each_faction_keeps_a_live_choice() {
    let sequence = |seed| {
        let mut r = practice(1);
        r.tune("seed", seed);
        let mut offers = Vec::new();
        for i in 0..150 {
            r.draft(true);
            let cards = r.status.choices;
            assert!((1..=4).contains(&cards[0]));
            assert!((5..=8).contains(&cards[1]));
            assert!((9..=12).contains(&cards[2]));
            offers.push(cards);
            r.choose(i % 3);
        }
        assert_eq!(r.status.choices, [3, 7, 9]);
        assert_eq!(r.gear.level(Overrule), 4);
        assert_eq!(r.gear.level(ShockFront), 1);
        assert_eq!(r.gear.level(Tribute), 1);
        offers
    };
    assert_eq!(sequence(93), sequence(93));
    assert_ne!(sequence(93), sequence(94));
}

#[test]
fn every_route_has_a_different_opening_and_the_targets_are_real() {
    let mut openings = Vec::new();
    let mut kinds = [false; 5];
    for route in 0..6 {
        let mut run = practice(1);
        run.tune("route", route);
        run.step();
        run.frame();
        let opening: Vec<_> = run
            .sprites
            .iter()
            .filter(|s| s.kind >= BASE)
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
            run.friendly.push(Bolt {
                shot: Shot::new(e.pos, Angle::ZERO, 0, CYAN),
                struck: 0,
                core_hit: false,
            });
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
fn lance_pierces_each_enemy_once() {
    let mut r = practice(1);
    r.tune("weapon", 2);
    r.step();
    let pos = r.enemies[0].pos;
    r.core = pos;
    r.friendly.push(Bolt {
        shot: Shot::new(pos, Angle::ZERO, 0, CYAN),
        struck: 0,
        core_hit: false,
    });
    r.attack();
    r.attack();
    assert_eq!(r.hp, r.max_hp - 6);
    assert_eq!(r.enemies[0].hp, r.enemies[0].max_hp - 6);
}

#[test]
fn mastery_applies_next_flight_and_composes_with_hull_stats() {
    let input = ModeInput::default();
    let mut r = Run::new(&input, 0, false, 24);
    r.hp = 0;
    r.step();
    assert_eq!(r.progress.renown, 25);
    assert_eq!(r.gear.capacity(), 8);
    let mut next = Run::new(&input, 0, false, r.progress.renown);
    assert_eq!(next.pilots[0].hp, 9);
    next.tune("airframe", 1);
    assert_eq!(next.pilots[0].hp, 12);
    next.tune("airframe", 2);
    assert_eq!(next.pilots[0].hp, 8);
    assert_eq!(next.gear.power(), 3);
    let veteran = Run::new(&input, 0, true, 150);
    assert!(veteran.gear.recharge() < r.gear.recharge());
    assert_eq!(veteran.gear.power(), 3);
    assert_eq!(veteran.gear.spread(), 2);
    assert_eq!(veteran.progress.ranks, [0; 3]);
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
fn stress_four_pilots_and_endless() {
    let mut run = practice(4);
    run.tune("density", 250);
    run.tune("speed", 50);
    run.tune("waves", 0);
    run.tune("weapon", 1);
    run.status.wave = 35;
    run.begin();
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
fn solo_sprint_can_win_and_earn_a_permanent_reward() {
    let mut run = Run::new(&ModeInput::default(), 0, false, 0);
    for (key, value) in [
        ("waves", 3),
        ("seconds", 20),
        ("speed", 80),
        ("density", 75),
        ("dash", 1),
        ("hull", 8),
    ] {
        run.tune(key, value);
    }
    // Sweep both ways and dash at each turn, with real damage enabled.
    for t in 1..=6000 {
        let dir = if (t / 95) % 2 == 0 { LEFT } else { RIGHT };
        run.pilots[0].input.value = AUTO | dir | if t % 95 == 0 { DASH } else { 0 };
        run.step();
        if run.status.phase == CHOICE {
            run.choose(1);
        }
        if run.status.phase != PLAY {
            break;
        }
    }
    assert_eq!(run.status.phase, WON);
    assert_eq!(run.status.unlocked, 1);
    // Each kill grants 1, except bosses (25), plus 10 per wave.
    assert_eq!(run.progress.renown, run.progress.kills + 24 + 30);
}
