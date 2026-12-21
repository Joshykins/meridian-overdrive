fn spatial() {
    let mut s = Box::new(Sortie { difficulty: 100, pace: 100, ..Default::default() });
    s.pilots.push(Pilot {
        h: PilotLog { craft: 1, hp: 10000, max: 10000, ..Default::default() },
        ..Default::default()
    });
    s.enter(0, WILD);
    s.clear();
    let k = s.pilots[0].h.offers[1] as usize;
    // No auto-draft, even if an old click arrives in the pickup zone.
    let p = ~s.pilots[0];
    p.h.x = 800;
    p.h.y = GATE_Y;
    p.input.value = CONFIRM | USE;
    s.advance();
    assert(s.b.phase == RECOVERY && s.pilots[0].h.selection == 0);
    let p = ~s.pilots[0];
    p.h.y = PAD_Y;
    p.input.value = CONFIRM | SHOOT | 2 | (2 << 10);
    s.advance();
    assert(s.pilots[0].h.x > 800 && !s.pilots[0].h.has(k) && !s.bolts.is_empty());
    s.pilots[0].input.value = CONFIRM | USE;
    s.advance();
    assert(s.pilots[0].h.has(k) && s.b.phase == RECOVERY);
    for _ in 0..INSTALL_TIME {
        s.pilots[0].input.value = CONFIRM;
        s.advance();
    }
    assert(s.b.phase == EXITS);
    s.pilots[0].input.value = CONFIRM | SHOOT | 2;
    let x = s.pilots[0].h.x;
    s.advance();
    assert(s.pilots[0].h.x > x && !s.bolts.is_empty());
    s.enter(8, MARKET);
    s.pilots[0].h.credits = 300;
    s.pilots[0].input.value = CONFIRM | USE;
    s.advance();
    assert(s.pilots[0].h.credits == 300);
    for j in 0..3 {
        let p = ~s.pilots[0];
        p.h.x = GATE_X[j];
        p.h.y = PAD_Y;
        let before = p.h.credits;
        p.input.value = CONFIRM | USE;
        s.advance();
        assert(s.pilots[0].h.credits == before && s.pilots[0].h.inspecting == j as i32 + 1);
        // Leaving the runway cancels the purchase, even with E held.
        s.pilots[0].h.y = PAD_Y + PICKUP_RADIUS + 8;
        s.pilots[0].input.value = CONFIRM | HELD;
        s.advance();
        assert(s.pilots[0].h.inspecting == 0 && s.pilots[0].h.credits == before);
        s.pilots[0].h.y = PAD_Y;
        s.pilots[0].input.value = CONFIRM | USE;
        s.advance();
        assert(s.pilots[0].h.credits == before);
        if j == 0 {
            s.pilots[0].h.hp = s.pilots[0].h.max;
            s.advance();
            assert(s.pilots[0].h.credits == before && s.pilots[0].h.shop & 2 == 0);
            s.pilots[0].h.hp -= 3500;
        }
        s.advance();
        assert(s.pilots[0].h.credits == before - PRICES[j]);
        if j == 0 { assert(s.pilots[0].h.hp == s.pilots[0].h.max); }
        s.pilots[0].h.installing = 0;
        if j > 0 {
            let p = ~s.pilots[0];
            p.h.x = GATE_X[0];
            p.input.value = CONFIRM | if p.h.calibrating() { 1 << 10 } else { USE };
            s.advance();
            assert(s.pilots[0].h.shopping());
            s.pilots[0].h.installing = 0;
        }
        s.pilots[0].h.x = GATE_X[j];
        s.pilots[0].input.value = CONFIRM | USE;
        s.advance();
        s.advance();
        assert(s.pilots[0].h.credits == before - PRICES[j]);
    }
}
