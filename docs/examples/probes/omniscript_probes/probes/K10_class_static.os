// PROBE: K10_class_static
// WHAT: `public static` method called as Class.f()
// EXPECT: K10=5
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
    let v: i64 = S10.f();
    R("K10", v);
    return 0;
}
