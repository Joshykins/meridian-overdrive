// Compare tap, partial, timed and late releases using the same input the
// room sends. Impulse must survive on the bolt but last one tick in the log.
fn combat_feedback() {
    moving_boons();
    for (ticks, mods, power, damage) in [
        (1, 0, 5, 50), (10, 0, 50, 95), (20, 0, 125, 235), (25, 0, 125, 235),
        (26, 0, 100, 145), (13, 2, 125, 235),
    ] {
        let mut s = Box::new(Sortie::default());
        s.pilots.push(Pilot {
            h: PilotLog { x: 400, y: 500, hp: 10000, max: 10000, mods, ..Default::default() },
            ..Default::default()
        });
        s.pilots[0].input.value = SHOOT;
        for _ in 0..ticks {
            s.fly(0);
        }
        assert(s.bolts.is_empty());
        s.pilots[0].input.value = 0;
        s.fly(0);
        assert(s.pilots[0].h.impulse == power && s.pilots[0].h.charge == 0);
        assert(s.bolts.len() == 1 && s.bolts[0].power == damage * 100);
        assert(s.bolts[0].r == 9 + power / 20);
        s.fly(0);
        assert(s.pilots[0].h.impulse == 0 && s.bolts[0].impulse == power);
    }
    for craft in 0..3 {
        let mut s = Box::new(Sortie::default());
        s.pilots.push(Pilot {
            h: PilotLog { craft, x: 400, y: 500, hp: 10000, max: 10000, ..Default::default() },
            ..Default::default()
        });
        // Interrupt a part-charged rail, or the primary cooldown on the
        // repeaters and crescent. A held primary cannot leak through a cast.
        s.pilots[0].input.value = SHOOT;
        s.fly(0);
        if craft == 0 {
            assert(s.pilots[0].h.charge == 1);
        } else {
            assert(s.pilots[0].cooldown > 1);
        }
        s.bolts.clear();
        s.pilots[0].input.value = CAST | SHOOT;
        s.fly(0);
        assert(!s.pilots[0].firing && s.pilots[0].h.charge == 0);
        let (windup, volley, recovery) = [(8, 0, 12), (11, 0, 15), (6, 6, 14)][craft as usize];
        assert(s.bolts.is_empty() && s.pilots[0].h.windup == windup);
        for t in 1..windup + volley + recovery {
            s.pilots[0].input.value = SHOOT | if t == 1 { ROLL | 2 } else { 0 };
            s.fly(0);
            let h = s.pilots[0].h;
            if t == 1 { assert(h.dash == 54 && h.x == 432); }
            assert(!h.special_ready() && h.charge == 0);
            let expected = if t < windup { 0 } else if craft == 2 {
                (2 + 2 * ((t - windup) / 2)).min(8)
            } else if craft == 0 { 9 } else { 1 };
            assert(s.bolts.len() == expected as usize);
            if t == windup {
                assert(h.vent == 15 && h.impulse == 100 && s.bolts[0].pos == s.pilots[0].pos());
            }
            if t == windup + volley {
                assert(h.special == recovery * 100);
            }
        }
        assert(s.bolts.iter().all(|b| b.slot == SPECIAL && b.impulse == 100));
        s.fly(0);
        assert(s.pilots[0].h.special_ready());
        assert(s.pilots[0].h.charge == 1 || s.bolts.last().unwrap().slot == ATTACK);

        // Repeated Q starts the next cast on the first free step.
        s.bolts.clear();
        s.pilots[0].input.value = CAST;
        for _ in 0..windup + volley + recovery + 1 { s.fly(0); }
        assert(s.pilots[0].h.windup == windup);
        assert(s.bolts.len() == [9, 1, 8][craft as usize]);
        s.pilots[0].reset_weapons();
        assert(s.pilots[0].h.special_ready());
    }
    // Encore lengthens the volley. Recovery bonuses cannot skip pairs.
    let mut s = Box::new(Sortie::default());
    s.pilots.push(Pilot {
        h: PilotLog { craft: 2, mods: 4, x: 400, y: 500, ..Default::default() },
        ..Default::default()
    });
    s.pilots[0].h.install(DEEP_CELL);
    s.pilots[0].h.install(FAST_FEED);
    s.pilots[0].cadence = 60;
    for t in 0..=16 {
        s.pilots[0].input.value = if t == 0 { CAST } else { 0 };
        s.fly(0);
    }
    assert(s.bolts.len() == 12 && s.pilots[0].h.special == 1400);
    for t in 1..=10 {
        s.pilots[0].input.value = if t == 8 { CAST } else { 0 };
        s.fly(0);
        if t == 1 { assert(s.pilots[0].h.special == 1253); }
    }
    assert(s.pilots[0].h.windup == 6);

    // Late seekers must neither steal nor duplicate the next Firebreak.
    s.pilots[0].h.install(FIREBREAK);
    s.budget = 160;
    s.foes.push(Foe { pos: Pos(600, 500), hp: 100000, max: 100000, ..Default::default() });
    for _ in 0..6 { s.fly(0); }
    assert(s.bolts.len() == 14);
    let mut bolts = take(~s.bolts);
    for index in [1, 12, 0, 13] {
        s.hit(~bolts[index], 0);
    }
    assert(s.zones.len() == 2);
    s.pilots[0].reset_weapons();
    s.fly(0);
    assert(s.bolts.is_empty() && s.pilots[0].h.special_ready());
}
// Fly and dash continuously. No incoming shot is necessary to earn any
// of the cooldown, charge or protection effects.
fn moving_boons() {
    let mut s = Box::new(Sortie { budget: 160, ..Default::default() });
    s.b.room = 1;
    s.pilots.push(Pilot {
        h: PilotLog { x: 400, y: 500, hp: 10000, max: 10000, ..Default::default() },
        ..Default::default()
    });
    s.foes.push(Foe { pos: Pos(1120, 500), hp: 100000, max: 100000, ..Default::default() });
    s.pilots[0].h.install(GROUND_ROD);
    s.pilots[0].h.install(BALLAST);
    for step in 0..18 {
        assert(s.pilots[0].stock == 0);
        s.pilots[0].input.value = if step == 0 { ROLL | 2 } else { 2 };
        s.fly(0);
    }
    assert(s.pilots[0].speed() && s.pilots[0].stock == 1);
    s.hurt(0, 1000, 1);
    assert(s.pilots[0].h.hp == 9200);
    s.pilots[0].h.guard = 0;
    s.pilots[0].h.dash = 0;
    s.hurt(0, 1000, 1);
    assert(s.pilots[0].h.hp == 8200);

    let p = ~s.pilots[0];
    for c in [RESERVE_FIELD, HOT_RESTART, CLOSE_PASS, QUICK_DRAW, SLIPSTREAM, PACESETTER, ROLLING_THUNDER] {
        p.h.install(c);
    }
    p.h.guard = 0;
    p.h.dash = 40;
    p.h.special = 1200;
    p.h.barrier = 300;
    let pos = p.pos();
    let round = Round { pos: pos.go(0, 30), a: 0, speed: 8, power: 1, source: 0, grazed: 0 };
    s.shots.push(round);
    s.incoming();
    let h = s.pilots[0].h;
    assert(h.dash == 40 && h.special == 1200 && h.barrier == 300);
    // Secondary damage cannot advance Close Pass. The first hit consumes
    // Ground Rod, and the third direct hit earns a fresh charge.
    let mut b = Bolt { slot: ATTACK, power: 1000, ..Default::default() };
    s.hit(~b, 0);
    assert(s.foes[0].hp == 98400 && s.pilots[0].stock == 0);
    for slot in [REPEAT, ATTACK] {
        let mut b = Bolt { slot, power: 1000, ..Default::default() };
        s.hit(~b, 0);
    }
    assert(s.pilots[0].h.dash == 40 && s.pilots[0].h.barrier == 285);
    let mut b = Bolt { slot: SPECIAL, power: 1000, ..Default::default() };
    s.hit(~b, 0);
    let h = s.pilots[0].h;
    assert(h.dash == 24 && h.special == 900 && s.pilots[0].stock == 1);
    s.pilots[0].h.install(MIRROR_WAKE);
    s.pilots[0].h.install(THREAD_THE_NEEDLE);
    s.reflect(0, @round);
    assert(s.pilots[0].h.dash == 8 && s.pilots[0].landed == 3);

    // Combine the remaining upgrades on a single target. Close Pass
    // should resolve after the hit and prime the next damage event.
    for c in [
        REDLINE, SAFE_LANE, BREAKAWAY, FUSE_SHOT, SHORT_FUSE, LOCK_ON, HOT_PURSUIT, CADENCE,
        FAST_HANDS, SCRAP_HEAP, SCAVENGER_RUN, DRAG_FIELD, SLIP_LANE,
    ] {
        s.pilots[0].h.install(c);
    }
    s.loot.push(pos.go(0, 200));
    for _ in 0..3 {
        let mut b = Bolt { slot: ATTACK, power: 1000, ..Default::default() };
        s.hit(~b, 0);
    }
    let p = @s.pilots[0];
    assert(p.h.dash == 0 && p.h.special == 0 && p.h.guard == 12);
    assert(p.cadence == 90 && p.slip == 90 && s.loot[0] == pos);
    let m = s.foes[0].marks[0];
    assert(m.fuse == 1 && m.blast == 12000 && m.hot && m.tag == 120);
    s.fields();
    s.cleanup();
    assert(s.pilots[0].drive == 60 && !s.foes[0].marks[0].hot && s.loot.is_empty());
    s.pilots[0].h.guard = 0;
    s.pilots[0].h.dash = 40;
    s.pilots[0].h.special = 1200;
    s.close_pass(0, 0);
    let p = @s.pilots[0];
    assert(p.h.dash == 24 && p.h.special == 900 && p.h.guard == 0);
    assert(p.cadence == 105 && p.chain == 3);
    // A round outside the normal Drag Field loses 15% of its speed only
    // during the first half of Slip Lane's cooldown.
    s.shots.clear();
    s.shots.push(Round { pos: pos.go(0, 250), a: 0, speed: 20, power: 1, source: 0, grazed: 0 });
    s.incoming();
    assert(s.shots[0].pos == pos.go(0, 267));
    for _ in 0..45 {
        s.pilots[0].timers();
    }
    s.incoming();
    assert(s.shots[0].pos == pos.go(0, 287));
}
