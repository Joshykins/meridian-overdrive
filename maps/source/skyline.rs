//! Skyline's four flight districts have level aprons for the anchored structures.
use super::{Pad, Terrain};
use crate::format::{Ground, Road, StreetSample};
use crate::noise::smoothstep;

/// Reef, mesa, glacier and caldera in map metres. The flight camera and
/// lobby markers follow these same locations.
pub const SKYLINE_AIRFIELDS: [[i32; 2]; 4] =
    [[800, 1200], [1600, 5296], [2400, 9392], [3200, 13488]];

impl Terrain {
    pub(super) fn setup_skyline(&mut self) {
        self.start_outer = 390.0;
        for (x, y) in [(2900.0, 656.0), (3600.0, 15728.0)] {
            let (x, y) = self.snap((x, y));
            self.starts.push((x, y));
            self.pads.push(Pad {
                x,
                y,
                core: 290.0,
                outer: self.start_outer,
                height: 32.0,
            });
            for dx in [-180.0, 180.0] {
                self.ore.push(self.ore_field(x + dx, y, 64.0));
            }
        }
    }

    // Each leg opens on water. A northbound road connects the hardstands,
    // with a different surface and plan for each district.
    pub(super) fn skyline_streets(&self, x0: f64, y0: f64) -> Vec<u8> {
        let n = crate::TILE_SAMPLES as usize;
        let mut out = Vec::with_capacity(n * n * 4);
        for j in 0..n {
            for i in 0..n {
                let x = x0 + i as f64 * crate::CELL_SIZE_M as f64;
                let y = y0 + j as f64 * crate::CELL_SIZE_M as f64;
                out.extend(airfield(x, y).bytes());
            }
        }
        out
    }

    pub(super) fn natural_skyline(&self, x: f64, y: f64) -> f64 {
        let east = x - 2048.0;
        let bend = 475.0 * (y / 524.0).sin() + 175.0 * (y / 235.0).sin();
        let shore = (east - bend).abs() + 130.0 * self.coast.fbm(x / 320.0, y / 320.0, 4, 0.5);
        let width = 85.0 + 365.0 * (1.0 - smoothstep(1400.0, 5400.0, y));
        let river = smoothstep(width - 90.0, width + 145.0, shore);
        let folds = self.mtn.fbm(x / 470.0, y / 620.0, 5, 0.5).abs();
        let ridge = smoothstep(370.0, 1680.0, east.abs() + 390.0 * folds);
        let high = smoothstep(4700.0, 9400.0, y);
        let shelf = 23.0 + high * 92.0 + 47.0 * self.cont.fbm(x / 680.0, y / 690.0, 4, 0.5);
        let h = shelf + ridge * (345.0 - 265.0 * folds);
        let hills =
            -38.0 + river * (38.0 + h.max(6.0)) + 7.0 * self.crag.fbm(x / 110.0, y / 110.0, 3, 0.5);
        let (leg, u, v) = district(x, y);
        let inlet = 42.0 * self.coast.fbm(x / 120.0, y / 120.0, 3, 0.5);
        let bank = (u.abs() - 213.0).max(v.abs() - 363.0);
        let island = 4.0 - 20.0 * smoothstep(0.0, 70.0, bank + inlet);
        let meander = u - 104.0 * (y / 185.0).sin();
        let approach = smoothstep(540.0, 760.0, v) * (1.0 - smoothstep(2050.0, 2270.0, v));
        let banks = match leg {
            // Tidal reef, a cut through terraced red rock, fractured ice shelves.
            0 => 20.0 * smoothstep(62.0, 134.0, meander.abs() + inlet),
            1 => 20.0 + 3.0 * smoothstep(70.0, 112.0, meander.abs() + inlet),
            2 => 20.0 * smoothstep(8.0, 38.0, (meander + inlet * 2.4).abs()),
            _ => 0.0,
        };
        let strip = if leg == 3 {
            4.0 - 24.0 * smoothstep(202.0, 225.0, u.hypot(v) + inlet * 0.4)
        } else {
            island + banks * approach
        };
        let edge = smoothstep(255.0, 540.0, u.abs())
            .max(1.0 - smoothstep(-1180.0, -960.0, v))
            .max(smoothstep(2700.0, 2890.0, v));
        strip + (hills - strip) * edge
    }
}

// Four equal northbound districts. Keep origins in sync with skyline_surface in streets.wgsl.
fn district(x: f64, y: f64) -> (usize, f64, f64) {
    let leg = ((y / 4096.0) as usize).min(3);
    let [cx, cy] = SKYLINE_AIRFIELDS[leg];
    (leg, x - f64::from(cx), y - f64::from(cy))
}

pub(super) fn on_airfield(x: f64, y: f64) -> bool {
    let (_, u, _) = district(x, y);
    u.abs() < 198.0
}

fn airfield(x: f64, y: f64) -> StreetSample {
    let (leg, u, _) = district(x, y);
    if u.abs() > 480.0 {
        return StreetSample::NATURAL;
    }
    StreetSample {
        offset: 128,
        half: 4,
        road: Road::Airfield,
        junction: false,
        walk: leg as u8,
        ground: Ground::Natural,
        battered: 0,
    }
}
