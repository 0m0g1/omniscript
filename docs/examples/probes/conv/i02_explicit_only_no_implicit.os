// PROBE: i02 - a plain 'can as' is NOT used on its own
// ASKS: is f(m) an error when Meters only has 'can as i64' (no 'implicit')?
// EXPECT-ERR: Meters
module Console = import "standard/1/Console.os";

struct Meters {
    v: i64;
    can as i64 { return this.v; }
}

function f(x: i64) => void { }

function main() => int {
    let m: Meters;
    f(m);
    Console.println("should not run");
    return 0;
}
