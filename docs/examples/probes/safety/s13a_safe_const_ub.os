// docs\examples\probes\safety\s13a_safe_const_ub.os
// PROBE: constant /0, %0 and oversize shift are errors inside `safe`
// ASKS: are there errors for the three lines in main?

function main() => int {
    safe {
        let a: int = 10 / 0;
        let b: int = 10 % 0;
        let c: int = 1 << 32;
        let d: int = -2147483648 / -1;
        let e: int = 1 << -1;
    }
    return 0;
}
