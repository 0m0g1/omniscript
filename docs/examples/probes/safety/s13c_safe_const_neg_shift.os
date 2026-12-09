// PROBE: negative constant shift count inside safe
// ASKS: one error "Shift count -1 is out of range for a 32-bit integer"
// EXPECT-NOT-OUT: ran
function main() => int {
    safe {
        let a: int = 1 << -1;
    }
    println("ran");
    return 0;
}
