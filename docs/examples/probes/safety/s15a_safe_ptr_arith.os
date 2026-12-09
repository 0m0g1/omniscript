// PROBE: pointer arithmetic is an error inside safe
// ASKS: does `p + 1` / `p - 1` inside safe error, and the same outside safe run?
// EXPECT-ERR: Pointer arithmetic is not allowed
let a: int[3] = [1, 2, 3];
function main() => int {
    safe {
        let p: int* = &a[0];
        let q: int* = p + 1;
        let r: int* = p - 1;
    }
    return 0;
}
