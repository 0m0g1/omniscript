// PROBE: Y10_static_via_instance
// WHAT: `public static` method called on an instance
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


class S10 { public static f() => int { return 5; } }
function main() => int {
    let s: S10;
    let v: i64 = s.f();
    R("Y10", v);
    return 0;
}
