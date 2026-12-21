// These probes run in the same deterministic guest as live encounters.
fn terrain_checks() {
    let mut s = Box::new(Sortie { seed: 17, difficulty: 100, pace: 100, budget: 160, ..Default::default() });
    s.pilots.push(Pilot {
        h: PilotLog { hp: 10000, max: 10000, x: 710, y: 400, craft: 1, ..Default::default() },
        ..Default::default()
    });
    let a = s.pilots[0].pos();
    let b = Pos(890, 400);
    s.peaks.push((Pos(800, 400), 58));
    s.spawn(PATROL, b, true, None);
    // Neither endpoint touches the rock. The middle crosses at high
    // speed, and the second trace only brushes the edge of the shell.
    assert(screened(@s.peaks, a, b, 0));
    assert(screened(@s.peaks, Pos(710, 464), Pos(890, 464), 6));
    assert(!screened(@s.peaks, Pos(710, 465), Pos(890, 465), 6));
    assert(!screened(@s.peaks, a, a, 0));
    assert(s.nearest(a, 0, 300).is_none());
    s.launch(0, SPECIAL, a, 0, 0, 1, 196, 155, 60, false);
    s.firearms();
    s.splash(0, a, 220, 8000, 99);
    assert(s.foes[0].hp == s.foes[0].max && s.foes[0].pos == b);
    // Flak may not target a pilot in cover. A fast incoming round may
    // not tunnel through the ridge even when it ends on top of the pilot.
    s.foes[0].kind = AA;
    s.foes[0].cd = 0;
    s.foes[0].aim = a;
    s.foes[0].face = 32768;
    s.defend();
    assert(s.zones.is_empty());
    s.shots.push(Round { pos: b, a: 32768, speed: 180, power: 1, source: 0, grazed: 0 });
    s.incoming();
    assert(s.pilots[0].h.hp == s.pilots[0].h.max);
    s.peaks.clear();
    s.launch(0, SPECIAL, a, 0, 0, 1, 196, 155, 60, false);
    s.firearms();
    assert(s.foes[0].hp < s.foes[0].max);
    // Three distinct interceptor cadences and one opening pair on
    // the flanks. A full-strength unmodified Shrike needs two shots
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
    assert(s.foes.len() == 8);
    assert(s.peaks.iter().all(|@(q, _)| !approach(q)));
    assert(s.peaks.iter().filter(|@(_, r)| *r >= 80).count() == 4);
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
    // Killing only the original objectives leaves the escort and any
    // aircraft produced by the hangar alive. No rewards until wave three.
    s.foes[2].cd = 0;
    s.defend();
    assert(s.foes.len() == 9 && s.foes.iter().all(|e| e.objective));
    for e in ~s.foes {
        if e.kind != PATROL {
            e.hp = 0;
        }
    }
    assert(!s.finished() && s.b.targets == 3 && s.b.next_wave == 0);
    s.pilots[0].h.x = 800;
    s.pilots[0].h.y = NORTH + 85;
    for wave in 2..=3 {
        for e in ~s.foes {
            e.hp = 0;
        }
        assert(!s.finished() && s.b.next_wave == WAVE_DELAY);
        assert(s.foes.is_empty() && s.shots.is_empty());
        for _ in 0..WAVE_DELAY {
            assert(!s.finished());
        }
        assert(s.b.wave == wave && s.b.next_wave == 0 && s.b.targets == wave + 1);
        assert(s.foes.iter().all(|e| {
            e.objective && e.pos.inside() && !s.blocked(e.pos, true)
                && !e.pos.near(s.pilots[0].pos(), 300)
        }));
    }
    for e in ~s.foes {
        e.hp = 0;
    }
    assert(s.finished());
}
