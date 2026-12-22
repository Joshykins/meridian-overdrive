fn value(input: @ModeInput, key: @str) -> i64 {
    input.values.0.get(key).copied().unwrap_or(0)
}
fn career(input: @ModeInput) -> HostResult<Career> {
    let bank = Bank::new("self", "career", 1);
    let read = |k| bank.get(k).map(|n| n.clamp(0, 1_000_000_000) as i32);
    let mut c = Career {
        salvage: read("salvage")?,
        fleet: read("fleet")? & 7,
        ranks: Career::read(bank.get("upgrades")?).unwrap_or_default(),
    };
    if !bank.flag("migrated")? {
        let earned = read("renown")?;
        let spent = read("spent")?;
        let mut refund = 0;
        for (k, base) in ["hull", "drive", "power", "rescue", "loader", "reactor", "tractor", "patch"]
            .into_iter()
            .zip([35, 80, 120, 500, 115, 135, 65, 170])
        {
            for n in 0..read(k)?.min(10) {
                refund += base * (n + 1) + 50 * n * (n - 1);
            }
        }
        // Refund paid refits once. Old saves without a spend ledger use the
        // recorded ranks. Never add both the ledger and the same purchases.
        // Lifetime renown already includes spending. Some recorded ranks
        // came from free thresholds, so a missing ledger sets a floor only.
        c.salvage = earned.max(if spent > 0 { spent } else { refund });
        for k in ["spark", "shell", "vane", "lens", "aegis", "ledger", "coil", "talon"] {
            c.salvage += read(k)?.min(500);
        }
        if c.salvage > 0
            || read("best")? > 0
            || read("clear")? > 0
            || read("artifacts")? > 3
            || read("twin")? > 0
        {
            c.fleet = 7;
        }
        bank.set_flag("migrated", true)?;
    }
    let buy = value(input, "buy");
    if (1..=9).contains(@buy) {
        c.buy(buy as usize - 1);
    }
    let run = value(input, "flight");
    if run > 0 {
        let before = if bank.get("lastflight")? == run { read("paid")? } else { 0 };
        let total = value(input, "total").clamp(0, 1200) as i32;
        if total > before {
            c.salvage = c.salvage.saturating_add(total - before);
            bank.set("lastflight", run)?;
            bank.set("paid", total.into())?;
        }
    }
    bank.set("salvage", c.salvage.into())?;
    bank.set("fleet", c.fleet.into())?;
    bank.set("upgrades", c.pack())?;
    bank.save()?;
    Ok(c)
}
fn open(input: @ModeInput) -> HostResult<Option<Box<Sortie>>> {
    if input.map == "hangar" {
        host::view_record(HANGAR, @career(input)?)?;
        return Ok(None);
    }
    let seed = value(input, "seed") as u32;
    let mut s = Box::new(Sortie {
        seed,
        difficulty: value(input, "threat").clamp(50, 200) as i32,
        pace: value(input, "pace").clamp(50, 200) as i32,
        preview: value(input, "preview") == 1,
        ..Default::default()
    });
    s.b.seed = seed;
    s.b.pressure = value(input, "pressure").clamp(0, MAX_PRESSURE as i64) as i32;
    s.difficulty = s.difficulty * (100 + 20 * s.b.pressure) / 100;
    s.pace = s.pace * (100 + 12 * s.b.pressure) / 100;
    for i in 0..input.players.clamp(1, 4) {
        let setup = value(input, @format("seat{i}"));
        let rank = Career::read(setup >> 2).ok_or(api::HostError::BadArg)?;
        let craft = (setup & 3) as i32;
        if craft > 2 {
            return Err(api::HostError::BadArg);
        }
        let max = 10000 + 200 * rank[1];
        s.pilots.push(Pilot {
            seed: seed.wrapping_add((i as u32 + 1) * 19283),
            h: PilotLog {
                rank,
                hp: max,
                max,
                craft,
                offers: [-1; 3],
                credits: 10 * rank[4],
                rerolls: rank[5],
                spare: i32::from(rank[2] > 0),
                ..Default::default()
            },
            ..Default::default()
        });
    }
    s.b.room = value(input, "room").clamp(0, 29) as i32;
    s.b.trail[s.b.room as usize] = 2;
    s.b.branches[s.b.room as usize] = 2;
    s.enter(value(input, "mission").clamp(0, 9) as i32, (seed % 9) as i32);
    if s.preview {
        s.b.phase = PREVIEW;
    }
    s.publish()?;
    Ok(Some(s))
}
