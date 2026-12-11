// PROBE: p += 1 inside safe is an error (was silent: compound node had no span)
// ASKS: compound pointer arithmetic in safe errors
// EXPECT-ERR: Pointer arithmetic is not allowed
let a: int[3] = [1, 2, 3];
function main() => int {
    safe {
        let p: int* = &a[0];
        p += 1;
    }
    return 0;
}
