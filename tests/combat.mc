// Compare tap, partial, timed and late releases using the same input the
// room sends. Impulse must survive on the bolt but last one tick in the log.
fn combat_feedback() {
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
