// PROBE: E03_enum_auto_after_5
// WHAT: enum { A = 5, B }: B is 6
// EXPECT: E03=6
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

enum E03 { A = 5, B }

function main() => int {
    let v: i64 = E03.B as int;
    R("E03", v);
    return 0;
}
