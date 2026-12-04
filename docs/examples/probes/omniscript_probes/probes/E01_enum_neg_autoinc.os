// PROBE: E01_enum_neg_autoinc
// WHAT: enum { A = -5, B, C }: B should be -4
// EXPECT: E01=-4
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

enum E01 { A = -5, B, C }

function main() => int {
    let v: i64 = E01.B as int;
    R("E01", v);
    return 0;
}
