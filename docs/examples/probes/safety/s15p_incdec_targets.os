// PROBE: ++ on elements, fields, in an index, after if
// EXPECT-EXIT: 0
struct S { n: int; }
function main() => int {
    let a: int[3];
    let s: S;
    let i: int = 0;
    a[0]++;
    if (a[0] != 1) { return 1; }
    let y: int = a[0]++;
    if (y != 1) { return 2; }
    if (a[0] != 2) { return 3; }
    s.n++;
    if (s.n != 1) { return 4; }
    let z: int = s.n++;
    if (z != 1) { return 5; }
    if (s.n != 2) { return 6; }
    a[i++] = 7;
    if (i != 1) { return 7; }
    if (a[0] != 7) { return 8; }
    if (i < 5) i++;
    if (i != 2) { return 9; }
    return 0;
}
