// PROBE: c10 - the hook inside a bigger expression and as an argument
// ASKS: does '(m as i64) + 1' and 'f(m as i64)' work (the cast is probed on a clone, so side effects must not double)?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 43
// EXPECT-OUT: calls=1
module Console = import "standard/1/Console.os";

let calls: i64 = 0;

struct Meters {
    v: i64;
    can as i64 { calls = calls + 1; return this.v; }
}

function show(x: i64) => void {
    if (x == 43) { Console.println("OK 43"); }
}

function main() => int {
    let m: Meters;
    m.v = 42;
    show((m as i64) + 1);
    if (calls == 1) { Console.println("calls=1"); }
    return 0;
}
