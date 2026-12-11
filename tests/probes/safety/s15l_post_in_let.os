// PROBE: postfix ++ value in a let initializer only
// ASKS: y = x++ gives 4, x becomes 5 (exit 0)
// EXPECT-EXIT: 0
function main() => int {
    let x: int = 4;
    let y: int = x++;
    if (y == 4 && x == 5) { return 0; }
    return 1;
}
