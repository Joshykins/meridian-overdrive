//! Author the Streets and Biome layers of the existing Skyline terrain with
//! Meridian's editor. Every other layer stays as surveyed. Run from the game
//! root with an input map and a separate output path. The result can be
//! opened and edited in the range without this authoring tool.
use mc_map::{
    edit::{
        biome::Texture,
        streets::{lay, pave, Way, WayKind},
        EditMap, Layer,
    },
    Ground, MapFile, Road,
};
use std::path::Path;

fn climates(map: &mut EditMap) {
    let regions = ["tropical/mix", "desert/mix", "polar/mix", "volcanic/mix"]
        .map(|name| Texture::parse(name).unwrap().id());
    let (width, height) = Layer::Biome.dims(&map.info);
    let step = Layer::Biome.pitch();
    map.biome.clear();
    Layer::Biome.initialize(map);
    for row in 0..height {
        let y = row as f32 * step;
        let district = (row as usize * 4 / (height - 1) as usize).min(3);
        // Fade across the unplayed waters between the districts. Leave
        // distant terrain on the host map's natural coastal palette.
        let dy = (y - (district as f32 + 0.5) * 4096.).abs();
        let fade = ((2048. - dy) / 260.).clamp(0., 1.);
        for col in 0..width {
            let dx = (col as f32 * step - 800. * (district + 1) as f32).abs();
            let amount = fade * ((1140. - dx) / 320.).clamp(0., 1.);
            let i = 2 * (row * width + col) as usize;
            if amount > 0. {
                map.biome[i] = regions[district];
                map.biome[i + 1] = (255. * amount).round() as u8;
            }
        }
    }
}

fn district(map: &mut EditMap, at: [f32; 2], lot: f32, kind: WayKind) {
    // Take the roads between the flight grid's 160-point blocks. The town
    // renderer lays the actual quadrangles and gardens around surviving lots.
    let p = |x: f32, y: f32| [at[0] + lot * x, at[1] + lot * y];
    let mut road = |kind: WayKind, width: f32, path: &[(f32, f32)]| {
        let points = path.iter().map(|&(x, y)| p(x, y)).collect();
        lay(
            map,
            &Way {
                points,
                kind,
                width,
                walk: 2.,
                net: false,
            },
        );
    };
    match kind {
        WayKind::Avenue => {
            // Reef's waterfront spine and two offset quays.
            road(kind, 17., &[(0., -4.5), (0., 4.5)]);
            road(
                WayKind::Street,
                9.,
                &[(-3., -2.5), (-3., 1.5), (3., 1.5), (3., 3.5)],
            );
            road(WayKind::Street, 9., &[(-3., -1.5), (3., -1.5), (3., 1.5)]);
            road(WayKind::Street, 8., &[(-3., -2.5), (0., -2.5)]);
        }
        WayKind::Causeway => {
            // A fortified approach on the caldera island, with an open centre.
            road(
                kind,
                13.,
                &[(-3., -2.5), (-3., 2.5), (3., 2.5), (3., -2.5), (-3., -2.5)],
            );
            road(kind, 14., &[(0., -4.), (0., -2.5)]);
            road(kind, 14., &[(0., 2.5), (0., 4.)]);
        }
        WayKind::Rail => {
            road(kind, 6., &[(-3., -3.5), (-3., 3.5)]);
            road(WayKind::Street, 11., &[(1., -3.5), (1., 3.5)]);
            for y in [-1.5, 2.5] {
                road(WayKind::Street, 10., &[(-3., y), (3., y)]);
            }
        }
        _ => {
            road(kind, 11., &[(-2., -3.5), (-2., 2.5), (2., 2.5), (2., -3.5)]);
            road(kind, 10., &[(-2., -1.5), (2., -1.5)]);
        }
    }
    // Native planted squares, service court and market landing strip.
    let mut court = |ground, x: f32, y: f32, w: f32, h: f32| {
        let area = vec![
            p(x - w, y - h),
            p(x + w, y - h),
            p(x + w, y + h),
            p(x - w, y + h),
        ];
        pave(map, &[area], ground, &|_| true);
    };
    if kind == WayKind::Avenue {
        court(Ground::Lawn, -1.55, -0.5, 1.24, 0.8);
        court(Ground::Lawn, 1.5, 2.2, 1.15, 0.48);
        court(Ground::Yard, -1.5, 2.1, 1.15, 0.44);
    } else if kind == WayKind::Rail {
        court(Ground::Yard, -2., 0.5, 0.55, 1.7);
    }
    court(
        if kind == WayKind::Causeway {
            Ground::Alloy
        } else {
            Ground::Apron
        },
        0.,
        0.,
        2.85,
        0.33,
    );
}

fn main() {
    let args: Vec<_> = std::env::args_os().collect();
    assert!(
        args.len() == 3 && args[1] != args[2],
        "districts input.mcmap output.mcmap"
    );
    let file = MapFile::open(Path::new(&args[1])).unwrap();
    file.verify().unwrap();
    let mut map = EditMap::load(&file).unwrap();
    assert_eq!(map.info.size_cells(), (512, 2048));
    climates(&mut map);
    map.streets.clear();
    district(&mut map, [800., 1200.], 51.2, WayKind::Avenue);
    district(&mut map, [1600., 5360.], 51.2, WayKind::Rail);
    district(&mut map, [2400., 9400.], 51.2, WayKind::Street);
    district(&mut map, [3200., 13488.], 38.4, WayKind::Causeway);
    assert!(map
        .streets
        .chunks_exact(4)
        .all(|p| p[2] & 15 != Road::Airfield as u8));
    let id = map.save(Path::new(&args[2])).unwrap();
    println!("Skyline {id:016x}");
}
