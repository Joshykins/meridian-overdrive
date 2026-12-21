// Run inside the game guest, using the normal damage and objective handlers.
fn encounter_checks() {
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
