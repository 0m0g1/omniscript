// PROBE: E04_enum_hex
// WHAT: enum { A = 0x10, B }: B is 17
// EXPECT: E04=17
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

enum E04 { A = 0x10, B }

function main() => int {
    let v: i64 = E04.B as int;
    R("E04", v);
    return 0;
}
