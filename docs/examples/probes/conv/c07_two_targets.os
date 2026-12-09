// PROBE: c07 - two conversions on one type
// ASKS: can one type have 'can as i64' and 'can as f64' and does each cast pick its own?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK both
module Console = import "standard/1/Console.os";

struct Meters {
    v: i64;
    can as i64 { return this.v; }
    can as f64 { return 2.5; }
}

function main() => int {
    let m: Meters;
    m.v = 7;
    let a = m as i64;
    let b = m as f64;
    if (a == 7 && b == 2.5) { Console.println("OK both"); }
    return 0;
}
