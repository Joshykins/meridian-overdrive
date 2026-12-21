// Run inside the game guest, using the normal damage and objective handlers.
fn wall_checks(course: i32) {
    let mut s = Box::new(Sortie { difficulty: 100, pace: 100, budget: 160, ..Default::default() });
    s.pilots.push(Pilot::default());
    let centre = Pos(560, 400);
    let across = course + 16384;
    s.wall(centre, course);
    assert(s.foes.len() == 3);
    assert(s.wall_joins(0) == 1 && s.wall_joins(1) == 17 && s.wall_joins(2) == 16);
    assert(wall_mask(s.wall_joins(0), 0, 3) == 1 && wall_mask(s.wall_joins(0), 2, 3) == 17);
    assert(wall_mask(s.wall_joins(2), 2, 3) == 16);
    for d in -80..=80 {
        assert(s.foes.iter().any(|e| e.touches(centre.go(course, d), 0)));
    }
    assert(!s.foes[1].touches(centre.go(across, WALL_TILE / 2 + 1), 0));
    // Even the piercing round that makes the breach is absorbed. The
    // following shot passes through the gap to the unprotected patrol.
    s.spawn(PATROL, centre.go(across, 56), true, None);
    for shot in 0..3 {
        s.launch(0, ATTACK, centre.go(across, -56), across, 48, 4, 15, 235, 60, false);
        for _ in 0..4 { s.firearms(); }
        if shot == 0 { assert(s.foes[1].hp > 0 && s.foes[1].hp < s.foes[1].max); }
        if shot == 1 {
            assert(s.foes[1].hp <= 0 && s.foes[3].hp == s.foes[3].max);
            assert(s.wall_joins(0) == 0 && s.wall_joins(2) == 0);
        }
    }
    assert(s.foes[3].hp <= 0 && s.foes[0].hp == s.foes[0].max && s.foes[2].hp == s.foes[2].max);
    s.wall(centre.go(course, 160), course);
    assert(s.wall_joins(2) == 1 && s.wall_joins(4) == 17);
}
fn encounter_checks() {
    beam_checks();
    wall_checks(0);
    wall_checks(16384);
    let mut s = Box::new(Sortie {
        difficulty: 100, pace: 100, budget: 160, seed: 147, ..Default::default()
    });
    s.pilots.push(Pilot {
        h: PilotLog { hp: 10000, max: 10000, x: 600, y: 500, ..Default::default() },
        ..Default::default()
    });
    s.b.room = 6;
    let centre = Pos(480, 500);
    s.spawn(GENERATOR, centre, false, None);
    s.spawn(PATROL, Pos(740, 500), true, None);
    s.defend();
    assert(s.pilots[0].h.hp == 8850);
    s.pilots[0].h.guard = 0;
    s.damage(0, 0, 100000, 0, false);
    s.cleanup();
    for _ in 0..26 { s.fields(); }
    assert(s.pilots[0].h.hp == 7050 && s.foes[1].hp <= 0);
    assert(s.fx.iter().filter(|v| v.kind == 61).count() == 26);

    // A guided missile can turn toward a pilot, but a rail passing through
    // it removes it before contact and never increments the objective count.
    s.foes.clear();
    s.spawn(GUNSHIP, centre, false, None);
    s.foes[0].face = 8192;
    s.barrage(0, false);
    assert(s.shots.len() == 1 && s.shots[0].power == MISSILE_POWER);
    s.incoming();
    assert(s.shots[0].a < 8192);
    s.launch(0, ATTACK, Pos(455, 500), 0, 48, 12, 8, 45, 60, false);
    s.firearms();
    s.incoming();
    assert(s.shots.is_empty());
    s.pilots[0].h.guard = 0;
    s.lance(centre, Pos(700, 500));
    assert(s.pilots[0].h.hp == 5460 && s.fx.last().unwrap().kind == 62);
    s.pilots[0].h.guard = 0;
    s.block(Pos(560, 400), 13, 0);
    s.pilots[0].h.x = 700;
    s.pilots[0].h.y = 400;
    s.lance(Pos(400, 400), Pos(800, 400));
    assert(s.pilots[0].h.hp == 5460 && s.city[0].angle == 2);
    assert(s.fx.last().unwrap().kind == 62 && s.fx.last().unwrap().r == 517);
    s.b.pressure = 5;
    s.hurt(0, 1000, 3);
    assert(s.pilots[0].h.hp == 3960);
    s.b.pressure = 0;

    s.b.room = 19;
    s.enter(3, 9);
    assert(s.foes.iter().any(|e| e.kind == CARRIER && e.objective));
    assert(s.foes.iter().filter(|e| naval(e.kind)).count() >= 10);
    assert(s.peaks.is_empty() && s.city.is_empty());
    let count = s.foes.len();
    s.b.pressure = 5;
    s.enter(3, 9);
    assert(s.foes.len() > count);
    s.b.pressure = 0;

    for (region, room) in BOSS_ROOMS.into_iter().enumerate() {
        s.b.room = room;
        s.enter(9, 14);
        assert(s.b.region == region as i32 && s.b.stage == 1);
        let original = s.foes[0].pos;
        s.defend();
        let centre = s.foes[0].pos;
        assert(centre != original);
        for (k, [x, y]) in GUN_PORTS[region].into_iter().enumerate() {
            assert(s.foes[k + 1].pos == Pos(centre.0 + x, centre.1 + y));
        }
        s.foes[1].hp = 0;
        for stage in 2..=3 {
            s.damage(0, 0, 9000000, 0, false);
            assert(s.foes[0].hp > 0 && !s.finished());
            s.defend();
            assert(s.b.stage == stage && s.foes[1].hp == 0);
            assert(s.fx.iter().any(|v| v.kind == 64 && v.aux == stage));
            s.barrage(0, false);
            assert(s.zones.iter().any(|z| z.kind == 5));
        }
        s.damage(0, 0, 9000000, 0, false);
        assert(s.finished());
    }
}

// The pilot leaves the lock, then a squadmate flies into the marked line.
// Neither the endpoint nor the weapon can change during the countdown.
fn beam_checks() {
    let mut s = Box::new(Sortie { difficulty: 100, pace: 175, budget: 160, ..Default::default() });
    s.b.room = 11;
    let p = PilotLog { hp: 10000, max: 10000, x: 800, y: 800, ..Default::default() };
    s.pilots.push(Pilot { h: p, ..Default::default() });
    s.spawn(SHRIKE, Pos(800, 200), false, None);
    s.foes[0].cd = LANCE_TICKS + 1;
    s.defend();
    assert(s.foes[0].charging && s.foes[0].aim == Pos(800, 800));
    s.pilots[0].h.x = 1000;
    s.pilots.push(Pilot { h: PilotLog { y: 500, ..p }, ..Default::default() });
    for _ in 1..LANCE_TICKS {
        s.defend();
        assert(s.foes[0].aim == Pos(800, 800) && s.foes[0].pos == Pos(800, 200));
        assert(s.fx.is_empty() && s.pilots[1].h.hp == 10000);
    }
    s.defend();
    assert(s.pilots[0].h.hp == 10000 && s.pilots[1].h.hp == 8410);
    assert(!s.foes[0].charging && s.shots.is_empty());
    let beam = s.fx.last().unwrap();
    assert(beam.kind == 62 && beam.r == 800 && beam.aux == 800);

    // A tower can fall during a charge. Its former facade is still the
    // furthest point announced to the pilot behind it.
    s.foes[0].kind = LANCE;
    s.foes[0].pos = Pos(400, 400);
    s.pilots[0].h.y = 400;
    s.pilots[0].h.x = 700;
    s.block(Pos(560, 400), 13, 74);
    s.foes[0].cd = LANCE_TICKS + 1;
    s.defend();
    assert(s.foes[0].aim == Pos(502, 400) && s.city[0].angle == 6);
    for _ in 0..6 { s.hit_cover(Pos(400, 400), Pos(700, 400), 0); }
    assert(s.city[0].kind == RUBBLE);
    for _ in 0..LANCE_TICKS { s.defend(); }
    assert(s.pilots[0].h.hp == 10000 && s.fx.last().unwrap().r == 502);
    s.fx.clear();

    // Eclipse's odd mounts acquire beams only in the final phase.
    s.b.region = 2;
    s.b.stage = 2;
    s.spawn(BATTERY, Pos(800, 300), false, None);
    s.foes[1].cd = LANCE_TICKS + 1;
    s.foes[0].hp = 0;
    s.defend();
    s.b.stage = 3;
    assert(!s.foes[1].charging && s.next_lance(1));
    for _ in 0..LANCE_TICKS { s.defend(); }
    assert(!s.shots.is_empty() && !s.fx.iter().any(|v| v.kind == 62));

    // Lane edges stay fixed even when the target moves away.
    s.foes[0].aim = Pos(800, 500);
    s.lanes(1);
    assert(s.zones.len() == 3 && s.zones[0].pos.0 == 800);
    s.pilots[0].h.x = 854;
    s.pilots[1].h.x = 853;
    s.pilots[1].h.guard = 0;
    let duration = s.zones[0].time;
    for _ in 1..duration { s.fields(); }
    assert(s.pilots[1].h.hp == 8410 && s.zones[0].time == 1);
    s.fields();
    assert(s.pilots[0].h.hp == 10000 && s.pilots[1].h.hp == 6810);
    assert(s.fx.iter().filter(|v| v.kind == 48).count() == 3);
}
