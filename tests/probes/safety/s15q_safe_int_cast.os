// PROBE: int to pointer cast alone in safe
// EXPECT-ERR: not allowed inside
function main() => int {
    safe { let q: int* = 4096 as int*; }
    return 0;
}
