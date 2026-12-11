// PROBE: C03_enum_negative
// WHAT: enum value `-1` (guide: compile error)
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

enum E03 { A = -1, B }

function main() => int {
    let v: i64 = E03.B as int;
    R("C03", v);
    return 0;
}
