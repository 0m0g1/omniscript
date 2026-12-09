// PROBE: value of postfix/prefix ++ used as an expression (int)
// ASKS: C semantics: y = x++ gives the old value (4), z = ++x gives the new one (6)
// EXPECT-EXIT: 0
// (before the fix: y=5, z=5 -> exit 12)
function main() => int {
    let x: int = 4;
    let y: int = x++;
    let z: int = ++x;
    if (y == 4 && z == 6 && x == 6) { return 0; }
    if (y == 5 && z == 5) { return 12; }   // the old inverted behaviour
    return 13;
}
