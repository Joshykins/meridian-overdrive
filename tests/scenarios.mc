fn check_profile() -> HostResult<()> {
    let bank = Bank::new("self", "career", 1);
    let mut input = ModeInput { map: "hangar".into(), players: 1, values: Default::default() };
    if !bank.flag("migrated")? {
        bank.set("renown", 100)?;
        bank.set("hull", 1)?;
        // The older threshold system could grant a free first rank.
        let grandfathered = career(@input)?;
        assert(grandfathered.salvage == 100);
        bank.set_flag("migrated", false)?;
        bank.set("spent", 35)?;
        bank.set("aegis", 8)?;
        let old = career(@input)?;
        assert(old.salvage == 108 && old.fleet == 7);
        input.values.0.insert("buy".into(), 4);
        let bought = career(@input)?;
        assert(bought.salvage == 103 && bought.ranks[0] == 1);
        input.values.0.clear();
    }
    input.values.0.insert("flight".into(), 55);
    input.values.0.insert("total".into(), 25);
    for _ in 0..2 {
        let loaded = career(@input)?;
        assert(loaded.salvage == 128 && loaded.ranks[0] == 1);
        assert(bank.get("renown")? == 100 && bank.get("hull")? == 1);
    }
    Ok(())
}
// Bank around the northern spur, fly over the city and fire on a hangar.
fn detour(seed: u32) {
    let mut s = Box::new(Sortie { seed, difficulty: 100, pace: 100, budget: 160, ..Default::default() });
    s.pilots.push(Pilot {
        h: PilotLog { hp: 10000, max: 10000, ..Default::default() },
        ..Default::default()
    });
    s.enter(0, 0);
    let wall = s.peaks[2];
    let city = s.city.iter().find(|v| v.kind == CIVILIAN && !matches(v.aux, 1 | 8)).unwrap();
    let low = Pos(city.x, city.y);
    assert(s.blocked(wall, true) && s.blocked(wall, false));
    assert(!s.blocked(low, true) && !s.blocked(low, false));
    let p = ~s.pilots[0];
    p.h.x = wall.0 + 40;
    p.h.y = wall.1;
    p.input.value = CONFIRM | 1;
    for _ in 0..12 {
        let previous = s.pilots[0].pos();
        s.fly(0);
        let next = s.pilots[0].pos();
        assert(next != previous && !screened(@s.peaks, previous, next, 14));
    }
    assert(s.pilots[0].h.x < wall.0 + 40);
    let p = ~s.pilots[0];
    p.h.x = low.0 - 80;
    p.h.y = low.1;
    p.input.value = CONFIRM | 2;
    for _ in 0..16 {
        s.fly(0);
    }
    assert(s.pilots[0].pos() == Pos(low.0 + 80, low.1));
    let j = s.foes.iter().position(|e| e.kind == HANGAR_PAD).unwrap();
    let aim = s.foes[j].pos;
    // Approach along the diagonal corridor between neighbouring lots.
    let p = ~s.pilots[0];
    p.h.x = aim.0 + 80;
    p.h.y = aim.1 + 120;
    p.input.value = CONFIRM | 4;
    for _ in 0..4 {
        s.fly(0);
    }
    let q = s.pilots[0].pos();
    assert(q == Pos(aim.0 + 80, aim.1 + 80));
    s.launch(0, ATTACK, q, q.aim(aim), 48, 23, 10, 45, 60, false);
    for _ in 0..5 {
        s.firearms();
    }
    assert(s.foes[j].hp < s.foes[j].max);
}
fn cover() {
    let mut s = Box::new(Sortie { difficulty: 100, pace: 100, budget: 160, ..Default::default() });
    s.pilots.push(Pilot {
        h: PilotLog { hp: 10000, max: 10000, x: 1710, y: 400, ..Default::default() },
        ..Default::default()
    });
    let ridge = Pos(880, 400);
    s.peaks = list[Pos(EAST, 310), Pos(1790, 400), Pos(EAST, 490)];
    s.pilots[0].input.value = CONFIRM | ROLL | 2;
    for _ in 0..6 {
        let old = s.pilots[0].pos();
        s.fly(0);
        let now = s.pilots[0].pos();
        assert(old != now && !screened(@s.peaks, old, now, 14));
    }
    // A single held heading slides along the face instead of sticking.
    assert(s.pilots[0].h.y != ridge.1);
    assert(!s.blocked(s.pilots[0].orb(0, @s.peaks, @s.towers), false));
    for peaks in [true, false] {
        if !peaks {
            s.peaks.clear();
            s.block(ridge, 15, 0);
        }
        let (a, b, dir) = if peaks {
            (Pos(1870, 290), Pos(1870, 510), 16384)
        } else {
            (Pos(770, 400), Pos(990, 400), 0)
        };
        s.launch(0, ATTACK, a, dir, 48, 20, 9, 30, 60, false);
        s.shots.push(Round {
            pos: b,
            a: dir + 32768,
            speed: 14,
            power: 200,
            source: 0,
            grazed: 0,
        });
        for _ in 0..9 {
            s.firearms();
            s.incoming();
        }
        assert(s.bolts.is_empty() && s.shots.is_empty());
        if !peaks {
            assert(s.city[0].angle == 1);
            assert(s.hit_cover(Pos(770, 400), Pos(970, 400), 2));
            assert(s.city[0].kind == RUBBLE && !s.hit_cover(Pos(770, 400), Pos(970, 400), 2));
            assert(!s.blocked(ridge, true));
        }
    }
    // Skyscrapers block both aircraft and bullets until the final hit.
    // A repair unit seeking an ally on the far side must make progress.
    s.block(ridge, 15, 74);
    assert(s.towers.len() == 1 && s.blocked(ridge, true));
    let from = Pos(770, 400);
    let dest = Pos(990, 400);
    let mut repair = from;
    for _ in 0..96 {
        let next = s.skirt(repair, repair.go(repair.aim(dest), 4), 14);
        assert(!disc_hit(@s.towers, repair, next, 14));
        repair = next;
        if repair.near(dest, 8) { break; }
    }
    assert(repair.near(dest, 8));
    for hits in 1..=6 {
        assert(s.hit_cover(from, dest, 3));
        assert(s.blocked(ridge, true) == (hits < 6));
    }
    assert(s.towers.is_empty() && !s.hit_cover(from, dest, 3));
    assert(s.glide(from, dest, 14, 20) == dest);
    for (x, y, dir, end) in [
        (WEST + 26, 100, 1, Pos(WEST + 20, 100)),
        (EAST - 26, 100, 2, Pos(EAST - 20, 100)),
        (50, NORTH + 26, 4, Pos(50, NORTH + 20)),
        (50, SOUTH - 26, 8, Pos(50, SOUTH - 20)),
    ] {
        let p = ~s.pilots[0];
        p.h.x = x;
        p.h.y = y;
        p.input.value = CONFIRM | dir;
        s.fly(0);
        assert(s.pilots[0].pos() == end && end.inside());
    }
}
fn survey(n: i32) {
    let mut s = Box::new(Sortie {
        seed: (n * 701 + 227) as u32,
        difficulty: 100,
        pace: 100,
        budget: 160,
        ..Default::default()
    });
    s.pilots.push(Pilot::default());
    s.b.room = [0, 1, 6, 7, 12, 13, 18, 19, 24, 25, 4, 10, 16, 22, 28, 2][(n / 8) as usize];
    s.enter(n % 8, 19);
    let coast = @COAST[s.b.coast()];
    if s.b.mission == 3 {
        assert(s.b.coast() == OCEAN && s.peaks.is_empty() && s.city.is_empty());
    }
    assert(!s.blocked(s.pilots[0].pos(), true));
    let mut pads = 0;
    for e in @s.foes {
        if matches(e.kind, 0..=4 | REACTOR | LANCE | GENERATOR) {
            let q = e.pos;
            assert(coast[(q.1 / 160 - 1) as usize].as_bytes()[(q.0 / 160) as usize] != 46);
            assert(s.city.iter().any(|v| v.kind == 34 && v.x == q.0 && v.y == q.1));
            assert(!screened(@s.peaks, q, q, e.r));
            pads += 1;
        }
    }
    let peaks = s.peaks.clone();
    for @q in @peaks {
        assert(q.0 <= WEST + RIDGE_REACH || q.0 >= EAST - RIDGE_REACH);
        if q.0 != WEST && q.0 != EAST {
            assert(s.blocked(q, true) && s.blocked(q, false));
        }
    }
    // Keep both deployment lanes open between the surveyed banks.
    for y in [NORTH + 85, SOUTH - 85] {
        assert(!screened(@peaks, Pos(0, y), Pos(1600, y), 47));
        for e in @s.foes {
            if e.pos.1 == y { assert(!screened(@peaks, e.pos, e.pos, e.r)); }
        }
    }
    if s.b.coast() == 0 {
        // Both Reef slopes continue into the corners.
        for y in [NORTH + 20, SOUTH - 20] {
            assert(s.blocked(Pos(WEST + 190, y), false));
            assert(s.blocked(Pos(EAST - 150, y), false));
        }
    }
    if s.b.coast() == 1 {
        // The west face runs the whole way down. To the east there
        // is open water in the north and a rocky bank in the south.
        assert(s.blocked(Pos(WEST + 215, SOUTH - 85), false));
        assert(!s.blocked(Pos(EAST - 60, NORTH + 85), false));
        assert(s.blocked(Pos(EAST - 100, SOUTH - 85), false));
    }
    // No solid may interrupt even the edge of an interaction circle.
    for j in 0..3 {
        let pad = Pos(GATE_X[j], PAD_Y);
        let gate = Pos(GATE_X[j], GATE_Y);
        assert(!screened(@peaks, pad, pad, PICKUP_RADIUS + 14));
        if s.b.gate(j) { assert(!screened(@peaks, gate, gate, s.b.gate_radius() + 14)); }
    }
    for @(q, r) in @s.towers {
        for j in 0..3 {
            let x = GATE_X[j];
            assert(!q.near(Pos(x, PAD_Y), r + PICKUP_RADIUS + 14));
            if s.b.gate(j) {
                assert(!q.near(Pos(x, GATE_Y), r + s.b.gate_radius() + 14));
            }
        }
    }
    for v in s.city.iter().filter(|v| v.kind == 32) {
        let tower = matches(v.aux, 1 | 8);
        assert(s.blocked(Pos(v.x, v.y), true) == tower);
        assert(v.angle == v.turret && (2..=6).contains(@v.angle));
    }
    s.clear();
    assert(s.peaks == peaks);
    assert(s.city.iter().filter(|v| v.kind == 34).count() == pads);
}
// Drive real input edges in a clean, unmodified airframe.
fn flight_inputs(craft: i32) {
    let mut s = Box::new(Sortie { difficulty: 100, pace: 100, budget: 160, ..Default::default() });
    s.pilots.push(Pilot {
        h: PilotLog { hp: 10000, max: 10000, craft, ..Default::default() },
        ..Default::default()
    });
    s.enter(9, 14);
    let p = ~s.pilots[0];
    p.input.x = 710;
    p.input.y = 200;
    p.input.value = 2 | ROLL;
    s.fly(0);
    let h = s.pilots[0].h;
    assert(h.x == 742 && h.y == 1030 && h.dash == 54 && s.bolts.is_empty());
    for _ in 0..6 {
        s.fly(0);
    }
    assert(s.pilots[0].h.x == 912 && s.pilots[0].h.dash == 48);
    // A simultaneous Q takes priority through wind-up, salvo and recovery.
    s.pilots[0].input.value = CAST | SHOOT;
    s.fly(0);
    s.pilots[0].input.value = SHOOT;
    assert(s.bolts.is_empty());
    for _ in 0..h.special_windup() + h.volley_ticks() { s.fly(0); }
    assert(s.bolts.len() == [9, 1, 8][craft as usize]);
    assert(s.bolts.iter().all(|b| b.slot == SPECIAL && b.seek == (craft == 2)));
    assert(s.pilots[0].h.charge == 0);
    if craft == 2 {
        assert(s.bolts[0].target != s.bolts[1].target);
        for _ in 0..4 {
            s.firearms();
        }
        assert(s.bolts.len() == 8);
        for (i, b) in s.bolts.iter().enumerate() {
            assert(s.bolts[..i].iter().all(|other| other.pos != b.pos));
        }
    }
    s.bolts.clear();
    s.pilots[0].input.value = 0;
    for _ in 0..h.recovery() / 100 { s.fly(0); }
    s.pilots[0].input.value = SHOOT;
    if craft == 0 {
        for _ in 0..20 {
            s.fly(0);
        }
        assert(s.bolts.is_empty());
        s.pilots[0].input.value = 0;
        s.fly(0);
        assert(s.bolts.len() == 1 && s.bolts[0].power == 23500 && s.bolts[0].pierce > 0);
    } else if craft == 1 {
        for _ in 0..17 {
            s.fly(0);
        }
        assert(s.bolts.len() == 5 && s.bolts[0].pos != s.bolts[1].pos);
        assert(s.bolts[3].pierce == 0 && s.bolts[4].pierce > 0);
        assert(s.bolts[4].power > s.bolts[3].power);
    } else {
        s.fly(0);
        assert(s.bolts.len() == 1 && s.bolts[0].r == 27 && s.bolts[0].pierce > 0);
    }
}
fn rejoin_vote() {
    let mut s = Box::new(Sortie { difficulty: 100, pace: 100, ..Default::default() });
    for _ in 0..2 {
        s.pilots.push(Pilot {
            h: PilotLog { hp: 10000, max: 10000, ..Default::default() },
            ..Default::default()
        });
    }
    s.enter(0, 14);
    s.clear();
    s.claim_all();
    s.pilots[0].input.value = CONFIRM;
    s.pilots[1].lost = 149;
    s.pilots[1].input.value = 0;
    s.advance();
    assert(s.pilots[1].h.offline == 0);
    s.advance();
    assert(s.pilots[1].h.offline == 1);
    s.pilots[1].input.value = CONFIRM;
    s.advance();
    assert(s.pilots[1].active() && s.pilots[1].h.earned == 30);
    s.pilots[0].h.x = 800;
    s.pilots[0].h.y = 100;
    s.pilots[0].input.value |= USE;
    s.advance();
    assert(s.b.room == 0);
    s.pilots[1].lost = 150;
    s.pilots[1].input.value = 0;
    s.advance();
    assert(s.b.room == 0 && s.b.depart == DEPARTURE);
    for _ in 0..DEPARTURE { s.advance(); }
    assert(s.b.room == 1 && s.pilots[0].h.earned == 30 && s.pilots[1].h.earned == 30);
}
fn proofs() {
    for n in 0..5 {
        let ship = Foe { kind: CAPITAL, hull: n as i32, pos: Pos(800, 385), r: BEAM[n], ..Default::default() };
        if n == 1 {
            assert(ship.touches(Pos(420, 200), 0) && ship.touches(Pos(420, 570), 0));
            assert(!ship.touches(Pos(350, 385), 0));
        }
        if n == 2 {
            assert(!ship.touches(Pos(1190, 480), 8));
        }
        for x in [if n == 1 { 400 } else { 800 - HALF_LENGTH }, 800, 800 + HALF_LENGTH] {
            assert(ship.touches(Pos(x, 385), 0));
            assert(!ship.touches(Pos(x, if n == 1 { 650 } else { 396 + ship.r }), 10));
        }
        assert(!ship.touches(Pos(813 + HALF_LENGTH, 385), 12));
        for [x, y] in GUN_PORTS[n] {
            let g = Foe { kind: BATTERY, pos: Pos(800 + x, 385 + y), r: 42, ..Default::default() };
            assert(ship.touches(g.pos, g.r + 12));
            let p = Pos(g.pos.0, 805);
            assert(g.in_line(p, 49152, 4) && !g.in_line(p, 16384, 4));
            assert(!g.in_line(Pos(p.0 + 64, p.1), 49152, 4));
        }
    }
    let mut c = Career::default();
    assert(c.buy(2) && !c.buy(2) && !c.buy(1));
    c.salvage = 119;
    assert(c.buy(0) && c.salvage == 59 && !c.buy(1));
    for k in 0..6 {
        for n in 0..LIMITS[k] {
            let price = COSTS[k][n as usize];
            c.salvage = price - 1;
            assert(!c.buy(k + 3));
            c.salvage += 1;
            assert(c.buy(k + 3) && c.salvage == 0);
            assert(Career::read(c.pack()) == Some(c.ranks));
        }
        c.salvage = 999;
        assert(!c.buy(k + 3));
    }
    assert(Career::read(15).is_none());
    let mut pairs = [[false; 9]; 9];
    for k in 0..171 {
        let mut h = PilotLog::default();
        let card = @CARDS[k];
        assert(h.eligible(k) == (k < 135 && k % 15 < 8));
        if k >= 135 {
            let [a, b] = card.owners;
            assert(a < b && !pairs[a][b]);
            pairs[a][b] = true;
        }
        for g in @card.groups {
            if g[0] != 255 {
                let v = g
                    .iter()
                    .copied()
                    .find(|@a| a != 255 && h.occupant(a as usize).is_none())
                    .unwrap();
                h.install(v as usize);
            }
        }
        assert(h.eligible(k) && !h.has(k));
        h.install(k);
        assert(!h.eligible(k));
    }
    let mut h = PilotLog::default();
    h.install(MIRROR_SALVO);
    h.install(ARC_SHOT);
    assert(h.core(0) == Some(MIRROR_SALVO) && !h.eligible(ARC_SHOT) && !h.has(ARC_SHOT));
    let mut pilot = Pilot::default();
    for j in 0..4 { pilot.h.install(90 + j); }
    pilot.h.install(CRUSH);
    pilot.h.cards[CRUSH / 15][CRUSH % 15] = 18;
    for kind in [0, 6, WILD] {
        pilot.offer(kind);
        for k in pilot.h.offers {
            assert(k < 0 || k >= 135 || k % 15 >= 4);
        }
        pilot.h.install(pilot.h.offers[0] as usize);
        assert(pilot.h.level(CRUSH) == 18 && pilot.h.eligible(TIDAL_STRESS) == !pilot.h.has(TIDAL_STRESS));
        for j in 0..4 { assert(pilot.h.core(j) == Some(90 + j)); }
    }
}
extend Sortie {
    update rules() {
        self.budget = 160;
        let mut h = self.pilots[0].h;
        h.guard = 0;
        for c in [MIRROR_SALVO, RESERVE_FIELD, BREACH, HARD_RETURN, PHALANX] {
            h.install(c);
        }
        self.pilots[0].h = h;
        self.bolts.clear();
        self.foes.clear();
        self.peaks.clear();
        let q = Pos(600, 400);
        self.spawn(CAPITAL, q, true, None);
        let before = self.foes[0].hp;
        self.damage(0, 0, 10000, 0, true);
        assert(self.foes[0].hp == before - 10000);
        self.damage(0, 0, 10000, 0, false);
        assert(self.foes[0].hp == before - 22500);
        self.shots.push(Round { pos: q, a: 0, speed: 8, power: 1, source: 0, grazed: 0 });
        self.shots.push(Round { pos: Pos(650, 420), a: 0, speed: 8, power: 4, source: 0, grazed: 0 });
        self.parry_volume(0, q, 10);
        assert(self.bolts.len() == 1 && self.bolts[0].power == 3500 && self.shots[1].speed == 8);
        assert(self.pilots[0].h.barrier == 0);
        self.hurt(0, 1000, 1);
        assert(self.pilots[0].h.dome == 60 && self.pilots[0].h.hp == 10000);
        for _ in 0..60 {
            self.pilots[0].timers();
        }
        assert(self.pilots[0].h.barrier == 360);
        self.casualty_checks();
        if self.pilots.len() > 1 {
            self.pilots[2].h.hp = 0;
        }
        self.pilots[0].h.hp = 5000;
        self.pilots[0].h.rank[3] = 1;
        self.b.reward = 14;
        self.clear();
        self.clear();
        if self.pilots.len() > 1 {
            // A clear rebuilds the downed, and the gates wait for them.
            assert(self.pilots[2].h.rebuild == REBUILD && !self.pilots[2].active());
            for _ in 0..REBUILD { self.casualties(); }
        }
        self.claim_all();
        for p in @self.pilots {
            assert(p.h.hp > 0 && p.h.earned == 30);
        }
        assert(self.pilots[0].h.hp == 5050);
        if self.pilots.len() > 1 {
            for p in ~self.pilots {
                p.h.y = GATE_Y;
                p.h.x = 400;
                p.input.value = USE;
            }
            self.pilots[1].h.x = 800;
            self.gates();
            assert(self.b.room == 0);
            self.pilots[1].h.x = 400;
            self.gates();
            assert(self.b.depart == DEPARTURE);
            for _ in 0..DEPARTURE { self.transit_step(); }
            assert(self.b.room == 1);
        }
        self.enter(8, 17);
        let p = ~self.pilots[0];
        p.h.credits = 50;
        p.h.x = GATE_X[0];
        p.h.y = PAD_Y;
        p.input.value = USE;
        self.choose(0);
        self.choose(0);
        assert(self.pilots[0].h.credits == 15 && self.pilots[0].h.earned == 30);
        self.b.room = 0;
        for p in ~self.pilots {
            *p = Pilot {
                h: PilotLog { hp: 10000, max: 10000, ..Default::default() },
                ..Default::default()
            };
        }
        self.enter(0, 0);
    }
    // Exercise all destinations through the real success and gate handlers.
    // Only objective destruction and time expiry are accelerated.
    update claim_all() {
        assert(self.b.phase == RECOVERY);
        for i in 0..self.pilots.len() {
            let p = ~self.pilots[i];
            let j = if p.h.menu == 0 { 1 } else { p.h.offers.iter().position(|@k| k >= 0).unwrap() };
            p.h.x = GATE_X[j];
            p.h.y = PAD_Y;
            p.input.value = CONFIRM | if p.h.calibrating() { ((j as i64) + 1) << 10 } else { USE };
            if p.h.menu != 0 { self.choose(i); }
        }
        self.collect_reward();
        for p in ~self.pilots {
            assert(p.h.claimed == 1 && p.h.menu == 0);
            p.h.installing = 0;
        }
        self.collect_reward();
        assert(self.b.phase == EXITS);
    }
    update route_check() {
        let room = self.b.room;
        assert(room >= 0 && room < 30);
        assert((self.b.mission == 9) == BOSS_ROOMS.contains(@room));
        assert(self.b.region == room / 6);
        let next_boss = BOSS_ROOMS.contains(@(room + 1));
        let approaches = (0..3).filter(|@j| self.b.gate(j)).count();
        assert(approaches == if room == 29 { 0 } else if next_boss { 1 } else { 3 });
        if next_boss {
            assert(self.b.gate(1) && self.b.routes[1] == 9 && self.b.gate_radius() > GATE_RANGE);
        } else if room < 29 {
            let [a, b, c] = self.b.routes;
            assert(a != b && a != c && b != c);
        }
        let routes = self.b.routes;
        let gates = self.b.gates;
        let prev = self.pilots[0].h.earned;
        if self.b.phase == STORE {
            self.clear();
            assert(self.pilots[0].h.earned == prev);
        } else {
            assert(self.b.phase == FLIGHT);
            for p in @self.pilots {
                assert(!self.blocked(p.pos(), true));
            }
            for e in @self.foes {
                assert(!self.blocked(e.pos, false));
            }
            assert(!self.finished());
            self.remaining = 1;
            for e in ~self.foes {
                if e.objective { e.hp = 0; }
            }
            assert(self.finished());
            self.clear();
            if room < 29 { self.claim_all(); }
            let award = if self.b.mission == 9 { 25 } else { 5 };
            assert(self.pilots[0].h.earned == prev + award + if self.b.reward == 14 { 25 } else { 0 });
        }
        if room == 29 {
            assert(self.b.phase == VICTORY);
            return;
        }
        assert(self.b.routes == routes && self.b.gates == gates);
        let reward = self.b.gates[1];
        if next_boss {
            for p in ~self.pilots {
                p.h.x = GATE_X[0];
                p.h.y = GATE_Y;
                p.input.value = CONFIRM | USE;
            }
            self.gates();
            assert(self.b.depart == 0);
        }
        for i in 0..self.pilots.len() {
            let p = ~self.pilots[i];
            p.h.x = 800;
            p.h.y = 100;
            p.input.value = CONFIRM | USE;
        }
        self.gates();
        assert(self.b.depart == DEPARTURE && self.b.room == room);
        for _ in 0..DEPARTURE { self.transit_step(); }
        assert(self.b.trail[self.b.room as usize] == 2);
        assert(self.b.reward == reward && self.b.room == room + 1);
    }
    update interactions() {
        self.budget = 160;
        let pos = self.pilots[0].pos();
        for p in ~self.pilots {
            p.h.hp = 9000;
        }
        self.loot.push(pos);
        self.cleanup();
        self.cleanup();
        for p in @self.pilots {
            assert(p.h.hp == 9100);
        }
        let p = ~self.pilots[0];
        p.h.hp = 10000;
        p.h.cards = Default::default();
        p.h.install(MIRROR_SALVO);
        p.offer(KIT);
        assert(p.h.offers == [0, -1, -1]);
        p.h.x = GATE_X[0];
        p.h.y = PAD_Y;
        p.h.x = 190;
        p.input.value = USE;
        self.choose(0);
        assert(self.pilots[0].h.level(0) == 1);
        self.pilots[0].input.value = 1 << 10;
        self.choose(0);
        self.pilots[0].h.installing = 0;
        self.pilots[0].h.x = GATE_X[0];
        self.pilots[0].input.value = USE;
        self.pilots[0].offer(PROMOTE);
        self.choose(0);
        assert(self.pilots[0].h.level(0) == 18 && self.pilots[0].h.stat(0, 25, 10) == 45);
        self.bolts.clear();
        self.foes.clear();
        self.peaks.clear();
        self.spawn(CAPITAL, Pos(800, 500), true, None);
        self.pilots[0].h.cards = Default::default();
        self.pilots[0].h.craft = 2;
        self.launch(0, ATTACK, Pos(800, 416), 16384, 22, 23, 27, 65, 60, false);
        let before = self.foes[0].hp;
        for _ in 0..10 {
            self.firearms();
        }
        assert(self.foes[0].hp == before - 6500);
        self.pilots[0].h.install(FUSE_SHOT);
        self.pilots[0].h.install(COOK_OFF);
        self.plant(0, 0, 8000);
        self.burn(0, 0, 3);
        self.detonate(0, 0, 0);
        assert(self.foes[0].hp == before - 22000 && self.foes[0].marks[0].burn == 0);
        self.pilots[0].h.cards = Default::default();
        // An ordinary repeater round must reach the stern gun through
        // the outer contour. Once disabled the same shot hits the hull.
        self.pilots[0].h.craft = 1;
        self.enter(9, 0);
        let gun = self.foes[1].pos;
        let base = self.foes[0].hp;
        for disabled in [false, true] {
            if disabled {
                self.foes[1].hp = 0;
            }
            self.launch(0, ATTACK, Pos(gun.0, 610), 49152, 20, 16, 5, 10, 0, false);
            for _ in 0..14 {
                self.firearms();
            }
            assert(self.foes[1].hp < self.foes[1].max);
            assert((self.foes[0].hp < base) == disabled);
        }
        self.pilots[0].h.craft = 0;
        self.enter(0, 0);
    }
    update scenario() -> HostResult<()> {
        if self.t == 0 {
            proofs();
            self.rules();
        }
        if self.t == 1 {
            self.interactions();
        }
        if self.t == 2 {
            detour(117);
        }
        if self.t == 3 {
            detour(118);
        }
        if (4..=6).contains(@self.t) {
            flight_inputs(self.t - 4);
        }
        if self.t == 8 {
            combat_feedback();
            spatial();
        }
        if (140..146).contains(@self.t) {
            loss((self.t - 140) / 2, (self.t - 140) % 2);
        }
        if self.t == 150 {
            encounter_checks();
        }
        if self.t == 9 {
            terrain_checks();
        }
        if self.t == 7 {
            rejoin_vote();
            cover();
            for face in [0, 16384, 49152] {
                let mut e = Foe { face, course: 24576, ..Default::default() };
                for kind in [AA, BATTERY, CAPITAL, PLANT, WORKS, HANGAR_PAD, RADAR, REACTOR] {
                    e.kind = kind;
                    let (base, yaw) = e.pose();
                    assert(base == 0);
                    assert(yaw == if matches(kind, AA | BATTERY | CAPITAL) { face } else { 0 });
                }
                for kind in [BOAT, FREIGHT] {
                    e.kind = kind;
                    let (hull, yaw) = e.pose();
                    assert(hull == e.course && hull + yaw == face);
                }
            }
        }
        if (10..139).contains(@self.t) && self.t != 90 {
            survey(self.t - 10 - i32::from(self.t > 90));
        }
        if self.t >= 870 {
            if self.t == 870 {
                self.b.room = 0;
                for p in ~self.pilots {
                    p.h.cards = Default::default();
                    p.h.earned = 0;
                    p.h.hp = p.h.max;
                    p.h.offline = 0;
                }
                self.enter(0, 0);
            }
            self.route_check();
            self.t += 1;
            return self.publish();
        }
        if self.t % 90 == 0 {
            let n = self.t / 90;
            self.b.room = n * 3;
            self.difficulty = 100;
            self.enter(n, 3);
            for (i, p) in self.pilots.iter_mut().enumerate() {
                p.h.hp = p.h.max;
                p.h.craft = (i as i32 + n) % 3;
                for k in 0..15 {
                    p.h.install((n as usize + i) % 9 * 15 + k);
                }
            }
        }
        for (i, p) in self.pilots.iter_mut().enumerate() {
            let e = self.foes.iter().find(|e| e.hp > 0);
            p.input.x = e.map_or(800, |e| e.pos.0 as i64);
            p.input.y = e.map_or(200, |e| e.pos.1 as i64);
            p.input.value = CONFIRM
                | 4
                | if self.t % 90 == 0 {
                    CAST
                } else if self.t % 24 < 20 {
                    SHOOT
                } else {
                    0
                };
            if self.t % 70 == i as i32 {
                p.input.value |= ROLL;
            }
        }
        self.advance();
        self.publish()
    }
}
// Losing a ship takes its whole fall. Recovery answers once, from the wreck,
// and a squadmate can only reach a ship that is already down.
extend Sortie {
    update casualty_checks() {
        for craft in 0..3 {
            let h = ~self.pilots[0].h;
            let kept = (h.craft, h.rank[2]);
            h.craft = craft;
            h.rank[2] = 5;
            h.spare = 1;
            h.hp = 10000;
            h.guard = 0;
            let landing = h.landing();
            self.pilots[0].fast = 5;
            self.hurt(0, 30000, 1);
            assert(self.pilots[0].h.hp == 0 && self.pilots[0].h.fall == 1);
            assert(!self.pilots[0].active() && self.pilots[0].settling());
            // More fire at a falling ship changes nothing.
            self.hurt(0, 30000, 1);
            assert(self.pilots[0].h.fall == 1);
            for _ in 1..landing + RECOVERY_WAIT - 1 {
                self.casualties();
                assert(self.pilots[0].h.hp == 0 && self.pilots[0].h.spare == 1);
                let q = self.pilots[0].pos();
                assert(q.0 > WEST && q.0 < EAST && q.1 > NORTH && q.1 < SOUTH);
            }
            self.casualties();
            assert(self.pilots[0].h.hp == 5000 && self.pilots[0].h.spare == 0);
            assert(self.pilots[0].h.rebuild == REBUILD && !self.pilots[0].active());
            for _ in 0..REBUILD {
                assert(self.pilots[0].settling());
                self.casualties();
            }
            assert(self.pilots[0].active() && self.pilots[0].h.guard == 75);
            // Recovery is spent. The next loss burns out for good.
            self.pilots[0].h.guard = 0;
            self.hurt(0, 30000, 1);
            for _ in 0..landing + EMBERS {
                self.casualties();
            }
            assert(self.pilots[0].h.hp == 0 && !self.pilots[0].settling());
            if self.pilots.len() > 1 {
                self.pilots[1].h.x = self.pilots[0].h.x;
                self.pilots[1].h.y = self.pilots[0].h.y;
                self.pilots[1].input.value = HELD;
                self.pilots[0].h.fall = landing - 1;
                for _ in 0..90 {
                    self.rescue();
                }
                assert(self.pilots[0].h.revive == 0 && self.pilots[0].h.hp == 0);
                self.pilots[0].h.fall = landing;
                for _ in 0..60 {
                    self.rescue();
                }
                assert(self.pilots[0].h.hp == 3333 && self.pilots[0].h.rebuild == REBUILD);
                self.pilots[1].input.value = 0;
            }
            let h = ~self.pilots[0].h;
            h.craft = kept.0;
            h.rank[2] = kept.1;
            h.rebuild = 0;
            h.fall = 0;
            h.revive = 0;
        }
    }
}
// The whole loop, with the garrison still firing. The run stays in flight
// until the wreck has burned, or until Recovery puts the pilot back in it.
fn loss(craft: i32, spare: i32) {
    let mut s = Box::new(Sortie { difficulty: 100, pace: 100, ..Default::default() });
    s.pilots.push(Pilot {
        h: PilotLog { hp: 10000, max: 10000, craft, spare, rank: [0, 0, spare, 0, 0, 0], ..Default::default() },
        ..Default::default()
    });
    s.enter(0, 14);
    s.pilots[0].h.guard = 0;
    s.pilots[0].input.value = CONFIRM;
    s.hurt(0, 30000, 1);
    let end = s.pilots[0].h.landing() + EMBERS;
    if spare == 0 {
        for _ in 1..end - 1 {
            s.advance();
            assert(s.b.phase == FLIGHT && s.pilots[0].h.hp == 0);
        }
        s.advance();
        assert(s.b.phase == DEFEAT);
    } else {
        for _ in 0..end - EMBERS + RECOVERY_WAIT + REBUILD {
            s.advance();
            assert(s.b.phase == FLIGHT);
        }
        assert(s.pilots[0].active() && s.pilots[0].h.hp == 3000 && s.pilots[0].h.guard > 60);
    }
}
