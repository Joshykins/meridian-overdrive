// FlightLog indices and actions shared by the refit screen and arena guest.
// The original four purchases, two artifacts, Pressure and launch keep IDs 1–10.
const REFIT_ACTIONS: [i64; 8] = [1, 2, 3, 4, 11, 12, 13, 14];
const ARTIFACT_ACTIONS: [i64; 8] = [5, 6, 15, 16, 17, 18, 19, 20];
const REFIT_NAMES: [@str; 8] = [
    "Airframe",
    "Afterburner",
    "Amplifier",
    "Recovery",
    "Autoloader",
    "Reactor",
    "Tractor beam",
    "Repair kit",
];
const REFIT_CAPS: [u8; 8] = [8, 6, 10, 4, 6, 6, 6, 4];
const ARTIFACT_NAMES: [@str; 8] = [
    "Stormglass",
    "Tide shell",
    "Drift vane",
    "Stasis lens",
    "Aegis core",
    "Flight ledger",
    "Eclipse coil",
    "Iron talon",
];

// Cumulative sector, airfield and guardian clears while equipped.
const ATTUNEMENT: [u32; 5] = [0, 12, 36, 72, 120];

fn attunement(clears: u32) -> u32 {
    ATTUNEMENT.partition_point(|@threshold| threshold <= clears) as u32
}
