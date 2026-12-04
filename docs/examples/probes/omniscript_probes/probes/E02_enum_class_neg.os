// PROBE: E02_enum_class_neg
// WHAT: enum class { A = -1 }
// EXPECT: E02=-1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

enum class E02 { A = -1 }

function main() => int {
    let v: i64 = E02.A as int;
    R("E02", v);
    return 0;
}
