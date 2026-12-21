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
        // repeaters and crescent. No warmup and no queued primary release.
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
        assert(s.pilots[0].h.special == 33000 && s.pilots[0].h.vent == 15);
        assert(s.bolts.len() == [9, 1, 8][craft as usize]);
        assert(s.bolts.iter().all(|b| b.slot == SPECIAL && b.impulse == 100));
        s.pilots[0].input.value = 0;
        for _ in 0..15 {
            s.fly(0);
        }
        assert(s.pilots[0].h.vent == 0 && s.pilots[0].h.impulse == 0);
        assert(s.bolts.len() == [9, 1, 8][craft as usize]);
    }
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
    p.h.special = 9000;
    p.h.barrier = 300;
    let pos = p.pos();
    let round = Round { pos: pos.go(0, 30), a: 0, speed: 8, power: 1, source: 0, grazed: 0 };
    s.shots.push(round);
    s.incoming();
    let h = s.pilots[0].h;
    assert(h.dash == 40 && h.special == 9000 && h.barrier == 300);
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
    assert(h.dash == 24 && h.special == 8100 && s.pilots[0].stock == 1);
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
    s.pilots[0].h.special = 9000;
    s.close_pass(0, 0);
    let p = @s.pilots[0];
    assert(p.h.dash == 24 && p.h.special == 8100 && p.h.guard == 0);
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
