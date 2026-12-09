// PROBE: statement and expression forms of ++/-- on int, plus a for loop and a while condition
// ASKS: regression check after the unary fix
// EXPECT-EXIT: 0
function main() => int {
    let i: int = 0;
    i++;
    i++;
    --i;
    if (i != 1) { return 1; }
    let n: int = 0;
    for (let k: int = 0; k < 5; k++) { n += 1; }
    if (n != 5) { return 2; }
    let w: int = 0;
    let c: int = 0;
    while (w++ < 3) { c += 1; }
    if (c != 3 || w != 4) { return 3; }
    let d: int = 5;
    let e: int = d--;
    if (e != 5 || d != 4) { return 4; }
    return 0;
}
