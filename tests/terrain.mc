// These probes run in the same deterministic guest as live encounters.
fn terrain_checks() {
    let mut s = Box::new(Sortie { seed: 17, difficulty: 100, pace: 100, budget: 160, ..Default::default() });
    s.pilots.push(Pilot {
        h: PilotLog { hp: 10000, max: 10000, x: -200, y: 310, craft: 1, ..Default::default() },
        ..Default::default()
    });
    let a = s.pilots[0].pos();
    let b = Pos(-200, 490);
    s.peaks = list[Pos(WEST, 310), Pos(-142, 400), Pos(WEST, 490)];
    s.spawn(PATROL, b, true, None);
    // Neither endpoint touches the rock. The middle crosses at high
    // speed, and the second trace only brushes the edge of the shell.
    assert(screened(@s.peaks, a, b, 0));
    assert(screened(@s.peaks, Pos(-136, 310), Pos(-136, 490), 6));
    assert(!screened(@s.peaks, Pos(-135, 310), Pos(-135, 490), 6));
    assert(!screened(@s.peaks, a, a, 0));
    assert(s.nearest(a, 0, 300).is_none());
    s.launch(0, SPECIAL, a, 16384, 0, 1, 196, 155, 60, false);
    s.firearms();
    s.splash(0, a, 220, 8000, 99);
    assert(s.foes[0].hp == s.foes[0].max && s.foes[0].pos == b);
    // Flak may not target a pilot in cover. A fast incoming round may
    // not tunnel through the ridge even when it ends on top of the pilot.
    s.foes[0].kind = AA;
    s.foes[0].cd = 0;
    s.foes[0].aim = a;
    s.foes[0].face = 49152;
    s.defend();
    assert(s.zones.is_empty());
    s.shots.push(Round { pos: b, a: 49152, speed: 180, power: 1, source: 0, grazed: 0 });
    s.incoming();
    assert(s.pilots[0].h.hp == s.pilots[0].h.max);
    s.peaks.clear();
    s.launch(0, SPECIAL, a, 16384, 0, 1, 196, 155, 60, false);
    s.firearms();
    assert(s.foes[0].hp < s.foes[0].max);
    // Three distinct interceptor cadences and the opening defenders.
    // A full-strength unmodified Shrike needs two shots
    // against an opening plant, four against a shielded factory.
    for race in 0..3 {
        s.shots.clear();
        s.foes.clear();
        s.b.faction = race;
        s.spawn(PATROL, b, true, None);
        s.foes[0].cd = 0;
        s.defend();
        assert(s.shots.len() == [1, 3, 2][race as usize]);
        assert(s.shots[0].speed == [14, 12, 9][race as usize]);
    }
    s.enter(0, 0);
    assert(s.foes.iter().filter(|e| e.kind == WALL).count() == 3);
    assert(s.foes.iter().filter(|e| e.kind == PATROL).count() == 3);
    assert(s.b.targets == 3);
    assert(s.peaks.iter().all(|@q| !approach(q)));
    assert(s.peaks.len() == 2 * RIDGE_POINTS);
    for slope in s.peaks.chunks(RIDGE_POINTS) {
        assert(slope[0].1 == NORTH && slope[RIDGE_POINTS - 1].1 == SOUTH);
        for pair in slope.windows(2) {
            assert(pair[1].1 > pair[0].1);
        }
    }
    assert(s.foes[0].max == 25200 && s.foes[1].max == 42000);
    for _ in 0..3 {
        s.damage(0, 1, 23500, 0, false);
    }
    assert(s.foes[1].hp == 6750);
    s.damage(0, 1, 23500, 0, false);
    assert(s.foes[1].hp <= 0);
    s.damage(0, 0, 23500, 0, false);
    assert(s.foes[0].hp == 1700);
    s.damage(0, 0, 23500, 0, false);
    assert(s.foes[0].hp <= 0);
    // A breached power grid calls support without clearing live shots,
    // replacing surviving defenders, or waiting between stages.
    s.foes[2].cd = 0;
    let start = s.foes.len();
    s.defend();
    assert(s.foes.len() == start + 1);
    assert(!s.finished() && s.b.targets == 1 && s.alert);
    let called = s.foes.len();
    assert(called > start + 1);
    assert(!s.finished() && s.foes.len() == called);
    assert(s.foes[start + 1..].iter().all(|e| {
        !e.objective && e.pos.inside() && !s.blocked(e.pos, true)
            && !e.pos.near(s.pilots[0].pos(), 300)
    }));
    s.foes[2].hp = 0;
    assert(s.finished() && s.foes.iter().any(|e| e.hp > 0));
}
