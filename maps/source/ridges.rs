// Survey the two flanks of each Skyline arena for the lockstep simulation.
// Canvas terrain queries are available only to the local view, so sample the
// baked heightfield here and share the resulting integer contours with peers.
use mc_map::{edit::EditMap, MapFile, CELL_SIZE_M};
use std::path::Path;
include!("../../bundles/overdrive/scripts/skyline.mc");

fn main() {
    let file = MapFile::open(Path::new("maps/skyline.mcmap")).unwrap();
    file.verify().unwrap();
    let map = EditMap::load(&file).unwrap();
    let pitch = CELL_SIZE_M as f32;
    let stride = map.info.size_cells().0 as usize + 1;
    let height = |x: f32, y: f32| {
        let (x, y) = (x / pitch, y / pitch);
        let i = y as usize * stride + x as usize;
        let h = |j: usize| map.info.sample_to_height(map.samples()[j]).to_f32();
        let row = |j: usize| h(j) + (h(j + 1) - h(j)) * x.fract();
        row(i) + (row(i + stride) - row(i)) * y.fract() - map.info.water_level.to_f32()
    };
    println!("// Generated from maps/skyline.mcmap by maps/source/ridges.rs.");
    println!("// Depth in arena points from the west and east walls, north to south.");
    println!(
        "const RIDGE_DEPTH: [[[i32; {RIDGE_POINTS}]; 2]; {}] = [",
        COORDS.len()
    );
    for (i, [cx, cy]) in COORDS.into_iter().enumerate() {
        let unit = UNIT_CM[i] as f32 / 100.;
        println!("    [");
        for side in [-1., 1.] {
            let depths: [i32; RIDGE_POINTS] = std::array::from_fn(|j| {
                let y = cy as f32
                    + ((SOUTH - NORTH) as f32 * (0.5 - j as f32 / (RIDGE_POINTS - 1) as f32))
                        * unit;
                let z = |d: f32| {
                    height(
                        cx as f32 + side * ((EAST - WEST) as f32 * 0.5 * unit - d),
                        y,
                    )
                };
                // Only the steep bank connected to the wall counts. Stop at
                // the foot of the rock, before flat lots, beach or open water.
                // Follow the lower flank of high ridges and keep a 10 m
                // minimum above sea level on low banks.
                let foot = (z(0.) * 0.5 - 42.).max(10.);
                if z(0.) < 12. {
                    return 0;
                }
                (1..=RIDGE_REACH)
                    .rev()
                    .find(|&depth| {
                        let d = depth as f32 * unit;
                        z(d) >= foot && z(d - pitch) - z(d + pitch) >= 0.6 * pitch
                    })
                    .unwrap_or(0)
            });
            println!("        {depths:?},");
        }
        println!("    ],");
    }
    println!("];");
}
