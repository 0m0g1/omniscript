// PROBE: prefix ++/-- value forms
// ASKS: z = ++x gives 5, then w = --x gives 4 (exit 0)
// EXPECT-EXIT: 0
function main() => int {
    let x: int = 4;
    let z: int = ++x;
    let w: int = --x;
    if (z == 5 && w == 4 && x == 4) { return 0; }
    return 1;
}
