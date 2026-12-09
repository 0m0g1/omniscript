// docs\examples\probes\safety\s12d_safe_match_missing.os
// PROBE: a statement match over an enum that misses members is an error inside `safe`, silent outside
// ASKS: does the compiler list the missing members (Green, Blue) for `inSafe` and stay quiet for `outside`?
// EXPECT-ERR: not exhaustive: missing Green, Blue

module Console = import "standard/1/Console.os";

enum Color { Red, Green, Blue }

function inSafe(c: Color) => int {
    safe {
        match (c) {
            Color.Red => Console.println("red")
        }
    }
    return 0;
}

function outside(c: Color) => int {
    match (c) {
        Color.Red => Console.println("red")
    }
    return 0;
}

function main() => int { return 0; }
