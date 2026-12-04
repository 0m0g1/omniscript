// PROBE: C02_enum_shift_value
// WHAT: enum value `1 << 2` (guide: compile error)
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

enum F02 { A = 1 << 2, B }

function main() => int {
    let v: i64 = F02.B as int;
    R("C02", v);
    return 0;
}
