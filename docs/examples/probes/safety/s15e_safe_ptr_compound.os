// PROBE: compound pointer forms inside safe
// ASKS: do `p += 1` and `p++` error in safe? (they may bypass the binary-expression path)
// EXPECT-ERR: Pointer arithmetic
let a: int[3] = [1, 2, 3];
function main() => int {
    safe {
        let p: int* = &a[0];
        p += 1;
    }
    return 0;
}
