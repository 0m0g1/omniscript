// PROBE: INT_MIN / -1 as a constant inside safe
// ASKS: one error "Minimum integer divided by -1 overflows"
// EXPECT-NOT-OUT: ran
function main() => int {
    safe {
        let a: int = -2147483648 / -1;
    }
    println("ran");
    return 0;
}
