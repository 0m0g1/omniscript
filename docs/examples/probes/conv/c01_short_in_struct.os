// PROBE: c01 - short form inside the struct
// ASKS: does 'can as i64 { }' inside a struct run when written as 'm as i64'?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 42
module Console = import "standard/1/Console.os";

struct Meters {
    v: i64;
    can as i64 { return this.v; }
}

function main() => int {
    let m: Meters;
    m.v = 42;
    let n = m as i64;
    if (n == 42) { Console.println("OK 42"); }
    return 0;
}
