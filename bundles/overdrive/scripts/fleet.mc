// The blue-water map leaves the southern centre free for the opening
// formation. Warships follow their own circuits, with room between berths.
extend Sortie {
    update fleet() {
        let tier = self.b.region;
        let flagship = if tier == 0 { DESTROYER } else if tier < 3 { CRUISER } else { CARRIER };
        self.spawn(flagship, Pos(800, 245), true, None);
        for side in [-1, 1] {
            self.spawn(DESTROYER, Pos(800 + side * 560, 460), true, None);
            self.spawn(BOAT, Pos(800 + side * 270, 680), false, None);
            self.spawn(CORVETTE, Pos(800 + side * 925, 700), false, None);
            if tier > 0 {
                self.spawn(CORVETTE, Pos(800 + side * 310, -95), false, None);
            }
            if tier >= 3 {
                self.spawn(CRUISER, Pos(800 + side * 820, 65), true, None);
            }
        }
        let wings = 2 + tier + self.b.pressure * 2 + i32::from(self.pilots.len() > 1)
            + if self.b.reward == 19 { 3 } else { 0 };
        self.escort(wings, true);
    }
    update patrol_ship(j: usize) {
        let e = ~self.foes[j];
        let side = if e.home.0 < 800 { 1 } else { -1 };
        let speed = match e.kind {
            BOAT | CORVETTE => 360,
            DESTROYER => 265,
            _ => 155,
        };
        let d = Angle((self.b.age * speed * side) as u16);
        let x = d.sin().0 as i32 * 105;
        let y = d.cos().0 as i32 * 71;
        e.pos = Pos(e.home.0 + x / 65536, e.home.1 + y / 65536);
        e.course = Pos(0, 0).aim(Pos(side * d.cos().0 as i32 * 105, -side * d.sin().0 as i32 * 71));
    }
    // A broadside run keeps the centreline level, so the fitted weapons,
    // scorch marks, shot origins and collision shape translate together.
    update flagship() {
        let e = ~self.foes[0];
        let stage = self.b.stage;
        let crossed = stage < 3 && e.hp <= e.max * (3 - stage) / 3;
        e.course = (e.course + 78 + stage * 53) & 65535;
        let x = Angle(e.course as u16).sin().0 as i32 * 212 / 65536;
        let y = Angle((e.course * 2) as u16).sin().0 as i32 * 96 / 65536;
        let origin = Pos(e.home.0 + x, e.home.1 + y);
        for gun in ~self.foes {
            if matches(gun.kind, CAPITAL | BATTERY) {
                gun.pos = Pos(gun.home.0 + x, gun.home.1 + y);
            }
        }
        if !crossed {
            return;
        }
        self.b.stage += 1;
        let mut surge = origin.glyph(64, 220, 0xff9257);
        surge.aux = self.b.stage;
        self.fx.push(surge);
        // Lead with the new pattern after a readable wind-up. Surviving
        // deck guns keep their own clock and destroyed ones stay dark.
        self.foes[0].cd = 28;
        self.foes[0].alarm = 0;
        let count = self.b.stage + self.b.pressure + i32::from(self.pilots.len() > 1);
        if self.b.region == 3 {
            for side in [-1, 1] {
                let ship = if stage == 1 { CORVETTE } else { DESTROYER };
                let q = Pos(800 + side * 965, if stage == 1 { -175 } else { 1250 });
                if self.pilots.iter().all(|p| !p.active() || !p.pos().near(q, 280)) {
                    self.spawn(ship, q, false, None);
                }
            }
        }
        self.escort(count, false);
    }
    query broadside(a: i32, k: i32, count: i32, salvo: i32) -> i32 {
        let stage = self.b.stage;
        match self.b.region {
            // Dominion cuts a second, counter-rotating spiral at the breach.
            0 => k * 65536 / count + salvo * if stage >= 2 && k % 2 == 1 { -1800 } else { 1800 },
            // Resolute splits its aimed fan across the two flanks.
            1 => a + (k - count / 2) * 950
                + if stage > 1 && k % 2 == 0 { 32768 } else { 0 },
            // Eclipse alternates the gaps, then launches opposed crescents.
            2 => if stage == 3 {
                a + (k - count / 2) * 690 + k % 2 * 32768
            } else {
                k * 65536 / count + if salvo % 2 == 0 { 1300 } else { -1300 }
            },
            // Leviathan fires perpendicular to the keel from both rails.
            3 => 16384 + (k - count / 2) * 900 + k % 2 * 32768 + (salvo % 3 - 1) * 1850,
            // Crownfall stitches rotating rings with aimed lances.
            _ => if stage == 3 && salvo % 2 == 0 {
                a + (k - count / 2) * 1100
            } else {
                k * 65536 / count + salvo * 2400 + stage * 1200
            },
        }
    }
    update lanes(salvo: i32) {
        let stage = self.b.stage;
        if stage < 2 || (stage == 2 && salvo % 2 == 0) {
            return;
        }
        let lead = self.foes[0].aim;
        let step = if self.b.region == 2 { 190 } else { 280 };
        for k in 0..stage {
            let lane = (k + 1) / 2 * if k % 2 == 1 { -1 } else { 1 };
            let x = lead.0 + lane * step;
            if (WEST..EAST).contains(@x) {
                self.zone(5, 0, Pos(x, 560), 54, if stage == 3 { 34 } else { 45 }, 0);
            }
        }
    }
}
