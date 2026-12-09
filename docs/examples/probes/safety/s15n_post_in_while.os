// PROBE: postfix ++ value in a while condition
// ASKS: while (w++ < 3) runs 3 times, w ends at 4 (exit 0). Was an IR verify failure: icmp slt ptr %w, i32 3
// EXPECT-EXIT: 0
function main() => int {
    let w: int = 0;
    let c: int = 0;
    while (w++ < 3) { c += 1; }
    if (c == 3 && w == 4) { return 0; }
    return 1;
}
