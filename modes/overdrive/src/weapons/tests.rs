use super::*;

fn flight(fighter: usize) -> Run {
    let mut r = Run::new(&ModeInput::default(), 0, false, 0);
    r.gear.airframe = fighter;
    r.gear.weapon = fighter;
    r.begin();
    r
}

fn take(r: &mut Run, boon: boons::Boon) {
    r.draft();
    let i = (boon as usize - 1) / 12;
    r.status.choices[i] = boon as u8;
    r.log.offers[i] = 0;
    r.choose(i);
}

#[test]
fn assist_and_legacy_button_never_fire() {
    for fighter in 0..3 {
        let mut r = flight(fighter);
        r.pilots[0].input.value = AUTO | 256;
        for _ in 0..60 {
            r.fly();
        }
        assert!(r.friendly.is_empty() && r.arcs.is_empty());
        assert_eq!(r.pilots[0].volleys, 0);
    }
}

fn release(r: &mut Run, key: i64) {
    if r.pilots[0].released == PRIMARY {
        r.pilots[0].input.value = AUTO;
        r.fly();
    }
    r.pilots[0].input.value = AUTO | key;
    for _ in 0..40 {
        r.fly();
        r.pilots[0].input.value = AUTO;
        if key == DASH || r.pilots[0].released != 0 {
            assert!(key == DASH || r.pilots[0].released == key);
            return;
        }
    }
    panic!("attack did not release")
}

#[test]
fn shrike_plants_reloads_and_sweeps_a_piercing_beam() {
    let mut r = flight(0);
    r.pilots[0].input.value = PRIMARY | RIGHT;
    for _ in 0..61 {
        r.fly();
    }
    assert_eq!(r.pilots[0].pos.0, 600 * UNIT);
    assert_eq!(r.pilots[0].volleys, 16);
    assert_eq!(r.pilots[0].cycle.reload, 45);
    r.fly();
    assert!(r.pilots[0].pos.0 > 600 * UNIT);
    r.stronghold();
    for e in &mut r.enemies {
        e.pos = Point::at(600, 0);
    }
    release(&mut r, SPECIAL);
    assert!(r.pulses.is_empty());
    r.frame();
    assert!(r
        .sprites
        .iter()
        .any(|s| s.kind == AEB_FX && s.strength == AEB_DURATION));
    for _ in 0..6 {
        r.pilots[0].input.value = RIGHT | AUTO;
        r.fly();
    }
    r.frame();
    let ray = r.sprites.iter().find(|s| s.kind == AEB_FX).unwrap();
    assert_eq!(ray.x as i32, r.pilots[0].pos.0 / UNIT);
    assert!(ray.x > 600);
    assert!(r
        .enemies
        .iter()
        .filter(|e| e.kind == TURRET)
        .all(|e| e.hp == 0));
    assert!(r
        .enemies
        .iter()
        .filter(|e| e.kind == BASE)
        .all(|e| e.hp == e.max_hp));
}

#[test]
fn reprisal_third_round_pierces_without_moving_the_ship_and_special_reverses() {
    let mut r = flight(1);
    for count in [1, 3, 4] {
        release(&mut r, PRIMARY);
        assert_eq!(r.friendly.len(), count);
    }
    assert!(r.friendly.last().unwrap().pierce);
    for _ in 0..6 {
        r.fly();
        assert_eq!(
            (r.pilots[0].pos.0, r.pilots[0].pos.1),
            (600 * UNIT, 620 * UNIT)
        );
    }
    release(&mut r, SPECIAL);
    let y = r.pilots[0].pos.1;
    r.fly();
    assert!(r.pilots[0].pos.1 > y);
    assert_eq!(r.pulses.len(), 1);
}

#[test]
fn pilum_can_hold_fire_while_charging_then_release_a_partial_or_full_swarm() {
    let mut r = flight(2);
    r.pilots[0].input.value = PRIMARY | RIGHT | AUTO;
    for _ in 0..48 {
        r.fly();
    }
    assert_eq!(r.pilots[0].volleys, 4);
    assert_eq!(r.pilots[0].orbs, 3);
    assert!(r
        .friendly
        .iter()
        .all(|b| b.kind == DISC && b.shot.tint == PILUM_RED));
    assert!(r.friendly.last().unwrap().finisher);
    assert_eq!(r.pilots[0].pos.1, 620 * UNIT);
    r.friendly.clear();
    release(&mut r, SPECIAL);
    assert_eq!(r.pilots[0].orbs, 0);
    assert_eq!(r.friendly.len(), 3);
    assert!(r
        .friendly
        .iter()
        .all(|b| b.kind == SEEKER && b.shot.tint == PILUM_RED));
    r.friendly.clear();
    for _ in 0..500 {
        r.fly();
    }
    assert_eq!(r.pilots[0].orbs, CARILLON_CAP);
    r.boss(1);
    r.core = Point::at(190, 350);
    release(&mut r, SPECIAL);
    assert_eq!(r.friendly.len(), usize::from(CARILLON_CAP));
    r.core = Point::at(700, 140);
    for _ in 0..100 {
        r.projectiles();
    }
    assert_eq!(r.hp, r.max_hp - 132 * u32::from(CARILLON_CAP));
    assert!(r.friendly.is_empty());
}

#[test]
fn starburst_travels_with_the_special_and_bursts_once_per_cast() {
    for fighter in 0..3 {
        let mut r = flight(fighter);
        take(&mut r, Starburst);
        let count = r.gear.value(Starburst) as usize;
        assert!(count > 0);
        release(&mut r, SPECIAL);
        assert_eq!(r.friendly.iter().filter(|b| b.kind == BOLT).count(), count);
        assert_eq!(
            r.friendly.iter().filter(|b| b.kind == SEEKER).count(),
            if fighter == 2 { 2 } else { 0 }
        );
    }
}

#[test]
fn q_buffers_during_recoil_and_has_priority_over_light() {
    for fighter in 0..3 {
        let mut r = flight(fighter);
        release(&mut r, PRIMARY);
        release(&mut r, SPECIAL);
        assert!(r.pilots[0].special > 0);
        let mut r = flight(fighter);
        r.pilots[0].input.value = PRIMARY | SPECIAL;
        for _ in 0..if fighter == 0 { AEB_CHARGE + 1 } else { 13 } {
            r.fly();
        }
        assert_eq!(r.pilots[0].volleys, 0);
        assert!(r.pilots[0].special > 0);
    }
}

#[test]
fn all_six_pairs_require_their_specific_units() {
    for (bit, (a, b)) in BOON_PAIRS.into_iter().enumerate() {
        let mut r = flight(0);
        for i in [a, b] {
            let id = i * 4 + 4;
            r.draft();
            r.status.choices[i / 3] = id as u8;
            r.choose(i / 3);
            assert_eq!(r.mission.links, 0);
        }
        let id = FIRST_DUO + bit as u8;
        for _ in 0..200 {
            r.draft();
            if let Some(slot) = r.status.choices.iter().position(|&card| card == id) {
                assert_eq!(r.mission.links, 0);
                r.choose(slot);
                break;
            }
        }
        assert_eq!(r.mission.links, 1 << bit);
        assert_eq!(r.log.picks, 3);
        assert_eq!(r.progress.ranks.iter().sum::<u8>(), 2);
        assert_eq!(r.log.legends, 0);
        assert!(r.bursts.iter().any(|b| b.3 == CACHE && b.4 == id));
        for _ in 0..100 {
            r.draft();
            assert!(!r.status.choices.contains(&id));
        }
    }
}

#[test]
fn primary_chain_hops_once_per_target_and_does_not_pass_a_locked_hangar() {
    let mut r = flight(0);
    r.status.wave = 3;
    r.stronghold();
    r.enemies.truncate(4);
    assert_eq!(r.enemies.len(), 4);
    for (i, e) in r.enemies.iter_mut().enumerate() {
        e.pos = Point::at(600 + i as i32 * 82, 500);
        e.kind = if i == 1 { BASE } else { TURRET };
        e.hp = 120;
        e.max_hp = 120;
    }
    r.mission.target = TURRET;
    r.gear.levels[ChainLightning as usize] = 3;
    r.pilots[0].input.value = AUTO | PRIMARY;
    r.fly();
    assert_eq!(
        r.enemies.iter().map(|e| e.hp).collect::<Vec<_>>(),
        [105, 120, 108, 108]
    );
    assert_eq!(r.arcs.len(), 3);
    let source = r.arcs[0].0.x;
    let chain = r.arcs[1].0.x;
    r.pilots[0].input.value = RIGHT;
    r.fly();
    assert!(r.arcs[0].0.x > source);
    assert_eq!(r.arcs[0].0.x, (r.pilots[0].pos.0 / UNIT) as i16);
    assert_eq!(r.arcs[1].0.x, chain);
}

#[test]
fn testudo_reflects_on_three_controls_live_wire_doubles_power() {
    for (key, boon) in [(DASH, ShockFront), (PRIMARY, Parry), (SPECIAL, MirrorDome)] {
        let mut r = flight(0);
        take(&mut r, boon);
        take(&mut r, ChainLightning);
        r.draft();
        r.status.choices[0] = FIRST_DUO + 3;
        r.choose(0);
        if key == PRIMARY {
            r.pilots[0].cycle.spent = 15;
        }
        let pos = r.pilots[0].pos.offset(Point::at(-50, 0));
        r.hostile.push(Shot::new(pos, Angle::ZERO, 30, ROSE));
        release(&mut r, key);
        assert!(r.hostile.is_empty());
        assert_eq!(r.friendly.len(), 1);
        assert!(r.friendly[0].shot.delta.0 < 0);
        assert_eq!(r.friendly[0].power, 2 * r.gear.power());
        assert_eq!(r.friendly[0].shot.tint, PATRON_COLORS[2]);
        assert!(r.bursts.iter().any(|b| b.3 == BLOCK_FX));
    }
}

#[test]
fn cooldown_pairs_consume_one_graze_and_one_dash() {
    let mut r = flight(0);
    for boon in [Mandate, GravityWell, Slipstream, Sanctuary] {
        take(&mut r, boon);
    }
    for pair in [4, 5] {
        r.draft();
        r.status.choices[0] = FIRST_DUO + pair;
        r.choose(0);
    }
    r.pilots[0].special = 180;
    r.pilots[0].shield = 0;
    let pos = r.pilots[0].pos.offset(Point::at(-15, 0));
    r.hostile.push(Shot::new(pos, Angle::ZERO, 0, ROSE));
    r.step();
    assert_eq!(r.pilots[0].special, 119);
    r.step();
    assert_eq!(r.pilots[0].special, 118);
    r.pilots[0].input.value = DASH | RIGHT;
    r.step();
    assert_eq!(r.pilots[0].special, 27);
    r.step();
    assert_eq!(r.pilots[0].special, 26);
}

#[test]
fn special_repair_second_ring_and_focused_upgrades() {
    let mut r = flight(1);
    for boon in [RepairPulse, Echo, Amplifier, HeavyImpact, Barrage] {
        take(&mut r, boon);
    }
    r.pilots[0].hp = 1;
    release(&mut r, SPECIAL);
    assert_eq!(r.pilots[0].hp, 2);
    assert_eq!(r.pulses.len(), 1);
    assert!(r.friendly.is_empty());
    for _ in 0..15 {
        r.fly();
    }
    assert_eq!(r.friendly.len(), 16);
    assert!(r.pilots[0].patch > 0);
    r.friendly.clear();
    for _ in 0..3 {
        release(&mut r, PRIMARY);
    }
    assert_eq!(r.friendly.len(), 6);
    assert!(r.friendly[3].power > 140);
}

#[test]
fn kit_dashes_have_distinct_handling() {
    for i in 0..3 {
        let mut r = flight(i);
        r.pilots[0].shield = 0;
        r.pilots[0].input.value = DASH | RIGHT;
        r.fly();
        assert_eq!(r.pilots[0].dash, [96, 120, 120][i]);
        assert_eq!(r.pilots[0].shield, [18, 24, 18][i]);
        r.pilots[0].input.value = UP;
        r.fly();
        assert_eq!(r.pilots[0].pos.1 < 620 * UNIT, i == 2);
    }
}

#[test]
fn finisher_feedback_tracks_the_modified_cycle_through_buffered_fire() {
    for w in 0..3 {
        for cut in [0, 50] {
            let mut r = flight(w);
            r.gear.cycle_cut = cut;
            let pilot = &mut r.pilots[0];
            pilot.input.value = PRIMARY | AUTO;
            let held = [61, 27, 43][w];
            for _ in 0..held {
                r.fly();
            }
            let feedback = |r: &mut Run| {
                r.frame();
                r.sprites.iter().find(|s| s.kind == REARM_FX).copied()
            };
            let start = feedback(&mut r).unwrap();
            assert_eq!(start.tint, WEAPON_TINT[w]);
            assert_eq!(start.strength, 0);
            assert!(r.pilots[0].cycle.finisher);
            let ticks = match w {
                0 => r.gear.cycle_time(45),
                1 => r.gear.cycle_time(25),
                _ => r.gear.cycle_time(17),
            };
            assert_eq!(u32::from(start.radius), ticks);
            for t in 1..=ticks {
                r.pilots[0].input.value = PRIMARY;
                r.fly();
                let mark = feedback(&mut r).unwrap();
                assert_eq!(u32::from(mark.radius), ticks - t);
                assert_eq!(u32::from(mark.strength), 100 * t / ticks);
                assert_eq!(r.pilots[0].released == PRIMARY, t == ticks);
            }
            r.fly();
            assert!(feedback(&mut r).is_none());
        }
    }
}

#[test]
fn each_special_uses_its_weapon_colour_from_windup_to_cast() {
    for (w, tint) in WEAPON_TINT.into_iter().enumerate() {
        let mut r = flight(w);
        r.pilots[0].input.value = SPECIAL;
        r.fly();
        r.frame();
        let fx = r.sprites.iter().find(|s| s.kind == ATTACK_FX).unwrap();
        assert_eq!((fx.tint, fx.shield), (tint, 1));
        r.pilots[0].input.value = AUTO;
        for _ in 0..AEB_CHARGE {
            r.fly();
            if r.pilots[0].released == SPECIAL {
                break;
            }
        }
        assert!(r.bursts.iter().any(|b| b.1 == tint && b.3 == CAST_FX));
    }
}

#[test]
fn reprisal_finisher_never_overwrites_a_dash() {
    let mut r = flight(1);
    for _ in 0..2 {
        release(&mut r, PRIMARY);
    }
    r.pilots[0].input.value = AUTO | PRIMARY;
    for _ in 0..12 {
        r.fly();
    }
    r.pilots[0].input.value |= RIGHT | DASH;
    r.fly();
    assert!(r.pilots[0].cycle.finisher);
    assert_eq!(r.pilots[0].thrust, 8);
    assert_eq!(r.pilots[0].recoil, 0);
}

#[test]
fn casimir_sweeps_out_then_hits_once_more_as_the_rim_returns() {
    let mut r = flight(1);
    r.max_hp = 10_000;
    r.hp = r.max_hp;
    r.core = Point::at(600, 120);
    r.pulses
        .push(Pulse::new(Point::at(600, 620), 420, ANTIMATTER));
    let mut hits = vec![];
    let mut prev = 0;
    for tick in 1..=72 {
        let hp = r.hp;
        r.pulses();
        if hp != r.hp {
            hits.push((tick, hp - r.hp));
        }
        r.frame();
        if tick == 72 {
            break;
        }
        let wave = r.sprites.iter().find(|s| s.kind == SURGE_FX).unwrap();
        assert_eq!(wave.tint, ANTIMATTER);
        assert_eq!(wave.shield, u8::from(tick >= 48));
        if tick == 48 {
            assert_eq!((wave.radius, wave.strength), (540, 0));
        }
        assert!(if tick <= 48 {
            wave.radius >= prev
        } else {
            wave.radius < prev
        });
        prev = wave.radius;
    }
    assert_eq!(hits.len(), 2);
    assert_eq!((hits[0].1, hits[1].1), (420, 140));
    assert!(hits[0].0 < 48 && hits[1].0 > 48);
    assert!(r.pulses.is_empty());
}

#[test]
fn stacked_sponsors_keep_separate_rings_and_a_heal_pulse_on_each_fighter() {
    for fighter in 0..3 {
        let mut r = flight(fighter);
        for boon in [Starburst, Echo, RepairPulse, Flare, VaporTrail] {
            take(&mut r, boon);
        }
        r.pilots[0].hp = 1;
        release(&mut r, SPECIAL);
        for _ in 0..15 {
            r.fly();
        }
        release(&mut r, DASH);
        for _ in 0..8 {
            r.fly();
        }
        r.frame();
        let bolts = |color| {
            r.sprites
                .iter()
                .filter(|s| s.kind == BOLT && s.tint == color)
                .count()
        };
        assert_eq!(bolts(PATRON_COLORS[4]), 10);
        assert_eq!(bolts(PATRON_COLORS[7]), 16 + 10);
        assert_eq!(bolts(PATRON_COLORS[6]), 3 * 6);
        assert!(r
            .sprites
            .iter()
            .any(|s| s.kind == BURST && s.shield == REPAIR && s.tint == PATRON_COLORS[1]));
    }
}

#[test]
fn every_sponsors_first_pick_is_visible_and_only_three_apply_marks() {
    for id in 1..FIRST_DUO {
        let mut r = flight(0);
        r.draft();
        r.status.choices[0] = id;
        r.choose(0);
        r.boss(1);
        r.core = Point::at(600, 300);
        r.core_marks.before = r.hp;
        r.pilots[0].input.value = PRIMARY | AUTO;
        r.fly();
        assert!(r.hp < r.max_hp);
        r.attack();
        r.frame();
        let unit = (id - 1) / 4;
        assert_eq!(r.log.levels[id as usize], 1);
        let mark = r.sprites.iter().find(|s| s.kind == MARK_FX);
        match unit {
            3 => assert_eq!(mark.unwrap().strength, SENTENCE_TICKS),
            5 => assert_eq!(mark.unwrap().shield, WEAK_TICKS),
            7 => assert_eq!(mark.unwrap().seat, 1),
            _ => assert!(mark.is_none()),
        }
    }
}
