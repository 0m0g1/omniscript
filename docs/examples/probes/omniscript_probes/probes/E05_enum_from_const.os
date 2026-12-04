// PROBE: E05_enum_from_const
// WHAT: enum value from a const (guide: literals only)
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

const K05: int = 4;
enum E05 { A = K05 }

function main() => int {
    let v: i64 = E05.A as int;
    R("E05", v);
    return 0;
}
