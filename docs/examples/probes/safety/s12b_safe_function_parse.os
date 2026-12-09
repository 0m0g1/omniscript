// docs\examples\probes\safety\s12b_safe_function_parse.os
// PROBE: `safe function` parses and runs; `safe` stays an ordinary name elsewhere
// ASKS: does a clean safe function compile and run, and is `safe` still usable as a variable?
// EXPECT-EXIT: 0
// EXPECT-OUT: 42

module Console = import "standard/1/Console.os";

safe function add(a: int, b: int) => int {
    let r: int = a + b;
    return r;
}

function main() => int {
    let safe: int = 40;             // plain identifier
    safe = safe + 0;
    safe {
        let x: int = add(safe, 2);
        Console.println(x);
    }
    return 0;
}
