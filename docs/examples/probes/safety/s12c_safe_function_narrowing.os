// docs\examples\probes\safety\s12c_safe_function_narrowing.os
// PROBE: a whole `safe function` body is checked
// ASKS: does narrowing inside a `safe function` error while the same body in a plain function warns?
// EXPECT-ERR: Implicit narrowing

safe function bad(n: i64) => int {
    let c: i32 = n;                 // ERR
    return c;
}

function main() => int { return 0; }
