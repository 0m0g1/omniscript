// PROBE: K16_struct_method_default
// WHAT: struct method reads a defaulted field
// EXPECT: K16=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct S16 { n: int = 7; get() => int { return this.n; } }

function main() => int {
    let s: S16;
    let v: i64 = s.get();
    R("K16", v);
    return 0;
}
