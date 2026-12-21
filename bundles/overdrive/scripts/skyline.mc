// Shared with the Skyline terrain survey. The simulation uses arena points.
// The map and the flight camera use metres.
const RIDGE_REACH: i32 = 340;
const RIDGE_POINTS: usize = 49;
const UNIT_CM: [i32; 13] = [32, 32, 40, 40, 40, 40, 32, 32, 24, 28, 28, 32, 32];
const WEST: i32 = -400;
const EAST: i32 = 2000;
const NORTH: i32 = -400;
const SOUTH: i32 = 1520;
const COORDS: [[i32; 2]; 13] = [
    [800, 1200], [800, 2360],
    [1600, 6704], [1600, 7240],
    [2400, 10512], [2400, 11176],
    [800, 2656], [800, 2928],
    [3200, 13488], [3200, 13488],
    [2184, 1472],
    [1600, 5360], [2400, 9400],
];
