// PROBE: K14_class_default_ctor
// WHAT: `constructor() = default;` keeps field defaults
// EXPECT: K14=3
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class D14 { public n: int = 3; constructor() = default; }

function main() => int {
    let d: D14;
    let v: i64 = d.n;
    R("K14", v);
    return 0;
}
