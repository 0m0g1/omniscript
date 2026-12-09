// PROBE: postfix ++ value in an if condition
// ASKS: (x++ == 4) true, x becomes 5 (exit 0)
// EXPECT-EXIT: 0
function main() => int {
    let x: int = 4;
    if (x++ == 4) {
        if (x == 5) { return 0; }
        return 2;
    }
    return 1;
}
