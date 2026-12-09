// PROBE: p++ inside safe is an error
// ASKS: ++ on a pointer in safe errors
// EXPECT-ERR: Pointer arithmetic is not allowed
let a: int[3] = [1, 2, 3];
function main() => int {
    safe {
        let p: int* = &a[0];
        p++;
    }
    return 0;
}
