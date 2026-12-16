use super::*;

#[test]
fn every_offered_boon_has_four_grades_that_match_the_logbook() {
    for (i, (boon, cap)) in POOLS.into_iter().flatten().enumerate() {
        let id = boon as u8;
        assert_eq!(usize::from(id), i + 1);
        assert_eq!(boon_value(id, 0, 3), 0);
        for rank in 1..=cap.min(4) as u8 {
            for tier in 1..=3 {
                let previous = boon_value(id, rank, tier - 1);
                let actual = boon_value(id, rank, tier);
                if matches!(boon, Tribute | RoyalGuard | RepairPulse) {
                    assert!(actual < previous, "expected shorter cooldown for {id}");
                } else {
                    assert!(actual > previous, "missing upgrade for {id}");
                }
                assert_ne!(boon_detail(id, rank, tier), boon_detail(id, rank, tier - 1));
            }
        }
    }
}

#[test]
fn rarity_distribution_and_promotion_are_deterministic() {
    let histogram = |wave, boss, base, held| {
        let mut bins = [0; 4];
        for roll in 0..100 {
            bins[rarity(roll, wave, boss, base, held) as usize] += 1;
        }
        bins
    };
    assert_eq!(histogram(1, false, false, 0), [65, 30, 5, 0]);
    assert_eq!(histogram(2, false, false, 0), [50, 40, 10, 0]);
    assert_eq!(histogram(3, false, false, 0), [35, 50, 15, 0]);
    assert_eq!(histogram(3, false, true, 0), [0, 65, 35, 0]);
    assert_eq!(histogram(1, true, false, 0), [0, 45, 35, 20]);
    assert_eq!(histogram(1, false, false, 1), [0, 95, 5, 0]);
    assert_eq!(histogram(1, false, false, 2), [0, 0, 0, 100]);
    let rows = |seed| {
        let mut r = Run::new(&ModeInput::default(), 0, false, 0);
        r.tune("seed", seed);
        (0..20)
            .map(|_| {
                r.draft();
                r.log.offers
            })
            .collect::<Vec<_>>()
    };
    assert_eq!(rows(55), rows(55));
    assert_ne!(rows(55), rows(56));
}

#[test]
fn epic_repeat_offers_heroic_at_rank_two_and_applies_real_upgrade() {
    let mut r = Run::new(&ModeInput::default(), 0, false, 0);
    r.status.phase = CHOICE;
    r.status.choices[0] = Bulkhead as u8;
    r.log.offers[0] = 2;
    r.choose(0);
    assert_eq!(r.gear.capacity(), 11);
    assert_eq!(r.log.rarities[Bulkhead as usize], 2);
    for _ in 0..500 {
        r.draft();
        if r.status.choices[0] == Bulkhead as u8 {
            assert_eq!(r.log.offers[0], 3);
            assert_eq!(r.mission.offers[0], 2);
            r.choose(0);
            assert_eq!(r.gear.capacity(), 13);
            assert_eq!(r.log.rarities[Bulkhead as usize], 3);
            assert_eq!(r.gear.level(Bulkhead), 2);
            assert_eq!(r.log.legends, 0);
            return;
        }
    }
    panic!("seed never offered the repeat");
}

#[test]
fn higher_grades_expand_shield_reach_and_shorten_drone_recharge() {
    for tier in 0..=3 {
        let mut r = Run::new(&ModeInput::default(), 0, false, 0);
        for boon in [ShockFront, RoyalGuard] {
            r.gear.levels[boon as usize] = 1;
            r.gear.rarities[boon as usize] = tier;
        }
        let origin = r.pilots[0].pos;
        for x in [83, 98, 113, 128] {
            r.hostile.push(Shot::new(
                origin.offset(Point::at(x, 0)),
                Angle::ZERO,
                0,
                ROSE,
            ));
        }
        r.pilots[0].input.value = DASH | LEFT;
        r.fly();
        assert_eq!(r.friendly.len(), 1 + usize::from(tier));
        r.pilots[0].input.value = 0;
        r.pilots[0].thrust = 0;
        let guard = r.pilots[0].satellite(r.age + 1);
        r.hostile.push(Shot::new(guard, Angle::ZERO, 0, ROSE));
        r.step();
        assert_eq!(r.pilots[0].guard, 90 - 12 * u32::from(tier));
    }
}

#[test]
fn duos_are_rare_mixed_offers_and_passing_does_not_activate_them() {
    let mut r = Run::new(&ModeInput::default(), 0, false, 0);
    r.tune("seed", 72);
    r.gear.levels[ChainLightning as usize] = 3;
    assert_eq!(r.gear.eligible_pairs(), 0);
    r.gear.levels[Schism as usize] = 1;
    assert_eq!(r.gear.eligible_pairs(), STORM);
    r.route = 1;
    r.drops.collected = 2;
    for _ in 0..100 {
        r.draft();
        assert!(r.status.choices.iter().all(|&id| id < FIRST_DUO));
    }
    r.drops.collected = 3;
    let mut offers = 0;
    for _ in 0..1200 {
        r.draft();
        if let Some(slot) = r.status.choices.iter().position(|&id| id == FIRST_DUO) {
            offers += 1;
            assert_eq!(r.mission.offers[slot], 1);
        }
    }
    assert!((70..=130).contains(&offers), "{offers} offers");
    r.status.choices = [FIRST_DUO, 16, 25];
    r.choose(1);
    assert_eq!(r.mission.links, 0);
    assert_eq!(r.log.picks, 1);
    assert_ne!(r.gear.eligible_pairs() & STORM, 0);
}
