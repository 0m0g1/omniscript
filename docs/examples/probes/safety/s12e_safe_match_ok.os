// docs\examples\probes\safety\s12e_safe_match_ok.os
// PROBE: exhaustive enum matches and matches with `_` are accepted inside `safe`
// ASKS: no false positives: all members named, `_` arm, bare enumerators of a plain enum, a local enum variable
// EXPECT-EXIT: 0
// EXPECT-OUT: green
// EXPECT-OUT: other
// EXPECT-OUT: run

module Console = import "standard/1/Console.os";

enum Color { Red, Green, Blue }
enum Mode { Idle, Run }

safe function name(c: Color) => int {
    match (c) {
        Color.Red => Console.println("red")
        Color.Green => Console.println("green")
        Color.Blue => Console.println("blue")
    }
    return 0;
}

function main() => int {
    safe {
        let c: Color = Color.Green;
        match (c) {
            Color.Red, Color.Blue => Console.println("rb")
            Color.Green => Console.println("green")
        }
        match (c) {
            Color.Red => Console.println("red")
            _ => Console.println("other")
        }
        let m: Mode = Mode.Run;
        match (m) {
            Idle => Console.println("idle")
            Run => Console.println("run")
        }
    }
    return 0;
}
