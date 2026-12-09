// docs\examples\probes\safety\s12a_safe_narrowing_error.os
// PROBE: narrowing and out-of-range literals inside `safe` are errors; the same code outside `safe` only warns
// ASKS: does `safe { }` parse, and do the 4 lines marked ERR report an error while the 2 marked WARN only warn?
// EXPECT-ERR: does not fit
// EXPECT-NOT-OUT: reached

module Console = import "standard/1/Console.os";

function widen(n: i64) => int {
    safe {
        let a: u8 = 300;            // ERR: literal does not fit in UInt8
        let b: i8 = 100 + 100;      // ERR: constant expression wraps
        let c: i32 = n;             // ERR: implicit narrowing i64 -> i32
        let d: u32 = 4000000000;    // fine (fits u32)
        let e: u32 = 5000000000;    // ERR: literal does not fit
    }
    return 0;
}

function outside(n: i64) => int {
    let a: u8 = 300;                // WARN only
    let c: i32 = n;                 // WARN only
    return 0;
}

function main() => int {
    Console.println("reached");
    return 0;
}
