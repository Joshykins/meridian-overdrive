use super::*;

fn solo(balance: u32) -> Run {
    let mut run = Run::new(&ModeInput::default(), 0, false, balance);
    run.status.phase = REFIT;
    run.log.artifacts = STARTERS;
    run.fit();
    run
}

#[test]
fn legacy_xp_preserves_each_rank_and_interpolates_between_them() {
    for old in 0..=2500 {
        assert_eq!(attunement(legacy_clears(old)), 1 + (old / 500).min(4));
    }
    assert_eq!(legacy_clears(250), 6);
    assert_eq!(legacy_clears(1750), 96);
    assert_eq!(legacy_clears(u32::MAX), MAX_XP);
}

#[test]
fn upgrades_scale_and_stay_bounded_without_spending_lifetime_points() {
    let mut r = solo(100_000);
    for (i, &action) in REFIT_ACTIONS.iter().enumerate() {
        let mut last = 0;
        for rank in 1..=REFIT_CAPS[i] {
            let cost = r.log.costs[i];
            let before = r.deck.balance;
            assert!(cost > last);
            assert!(r.refit(action));
            assert_eq!(r.log.ranks[i], rank);
            assert_eq!(r.deck.balance, before - cost);
            last = cost;
        }
        assert!(!r.refit(action));
        assert_eq!(r.log.costs[i], 0);
    }
    assert_eq!(r.progress.renown, 100_000);
    assert!((40_000..60_000).contains(&(100_000 - r.deck.balance)));
    assert_eq!(r.deck.ranks, [8, 6, 10, 4]);
    assert_eq!(r.gear.hull, 16);
    assert_eq!(r.gear.dash, 60);
    assert_eq!(r.gear.boost, 50);
    assert_eq!(r.gear.rescue_hull, 6);
    assert_eq!((r.gear.cycle_cut, r.gear.special_cut), (30, 30));
    assert_eq!((r.pickup_bonus(), r.repair_bonus()), (72, 4));
    assert!(!r.refit(i64::MAX));
}

#[test]
fn unlocks_follow_the_challenges_and_only_carried_relics_level() {
    let mut r = solo(0);
    for &action in &ARTIFACT_ACTIONS[2..] {
        assert!(!r.refit(action));
    }
    assert!(r.refit(ARTIFACT + 1));
    r.refit(LAUNCH);
    r.reward(1_000);
    assert_eq!(r.log.earned, 1_000);
    assert_eq!(r.log.experience, [0; 8]);
    r.encounter_cleared();
    assert_eq!(r.log.artifacts, 0b111);
    assert_eq!(r.log.new_artifacts, 1 << 2);
    r.status.grazes = 25;
    r.mission.links = HALO | STORM;
    for guardian in [1, campaign::INTERCEPTOR, OBLIVION] {
        r.status.boss = guardian;
        r.encounter_cleared();
    }
    assert_eq!(r.log.new_artifacts, !STARTERS);
    assert_eq!(r.log.artifacts, u8::MAX);
    for n in 5..=140 {
        r.encounter_cleared();
        assert_eq!(r.gear.shell, attunement(n));
    }
    assert_eq!(r.deck.experience, [0, MAX_XP]);
    assert_eq!(r.log.experience, [0, MAX_XP, 0, 0, 0, 0, 0, 0]);
    assert_eq!(r.deck.balance, 1_000);
    assert!(!r.refit(ARTIFACT_ACTIONS[2]));
}

#[test]
fn switching_artifacts_removes_old_bonuses_and_changing_rank_keeps_purchases() {
    let mut r = solo(1_000);
    r.log.artifacts = u8::MAX;
    r.log.experience = [MAX_XP; 8];
    assert!(r.refit(REFIT_ACTIONS[5]));
    for action in ARTIFACT_ACTIONS {
        assert!(r.refit(action));
        let g = &r.gear;
        let bonuses = [
            g.spark,
            g.shell,
            g.agility,
            g.slow,
            g.protection,
            g.special_cut - 5,
            g.cycle_cut,
        ];
        assert_eq!(
            bonuses.iter().filter(|&&v| v > 0).count(),
            usize::from(action != ARTIFACT_ACTIONS[5])
        );
    }
    assert!(r.refit(ARTIFACT_ACTIONS[5]));
    r.refit(LAUNCH);
    assert_eq!(r.log.start_xp, MAX_XP);
    r.encounter_cleared();
    assert_eq!(r.log.earned, 40);
    assert_eq!(r.gear.special_cut, 5);
}

#[test]
fn practice_and_multiplayer_never_change_the_career() {
    for input in [
        ModeInput {
            map: "practice".into(),
            players: 1,
            ..Default::default()
        },
        ModeInput {
            players: 2,
            ..Default::default()
        },
    ] {
        let mut r = Run::new(&input, 0, false, 0);
        r.status.boss = OBLIVION;
        r.reward(300);
        r.encounter_cleared();
        assert_eq!(r.progress.renown, 0);
        assert_eq!(r.log.experience, [0; 8]);
        assert_eq!(r.log.artifacts, 0);
    }
}

#[test]
fn campaign_awards_seventeen_clears_even_if_every_cache_is_missed() {
    // Nine sectors, three airfields, five guardians. Earlier combat
    // checkpoints, waiting on rewards and tower breaks do not grant XP.
    for collect in [true, false] {
        let mut r = solo(0);
        r.refit(LAUNCH);
        for _ in 0..15000 {
            if r.status.phase == WON {
                break;
            }
            if r.status.phase == CHOICE {
                r.choose(0);
            } else if r.warp.is_some() {
                r.step();
            } else if r.progress.midwave == EXITING {
                r.pilots[0].pos = Point::at(600, 265);
                r.pilots[0].input.value = ENTER_GATE;
                r.step();
                r.pilots[0].input.value = 0;
            } else if let Some(cache) = r.drops.cache {
                r.pilots[0].pos = if collect { cache } else { Point::at(30, 620) };
                r.step();
            } else if r.status.remaining != 0 {
                r.step();
            } else {
                r.hp = 0;
                r.mission.done = r.mission.goal;
                r.resolve();
            }
        }
        assert_eq!(r.status.phase, WON);
        assert_eq!(r.log.experience[0], 17);
        assert_eq!(r.gear.spark, 2);
        assert_eq!(r.log.earned, 3 * 10 + 5 * 25);
        assert_eq!(r.log.picks, if collect { 34 } else { 0 });
        assert_eq!(r.log.missed, if collect { 0 } else { 34 });
    }
}
