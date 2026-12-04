// PROBE: Q01_cast_i8_lt_200
// WHAT: (x as int) < 200 with i8 100 (BUG-003 workaround)
// EXPECT: Q01=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: i8 = 100;
    let r: i64 = 0;
    if ((x as int) < 200) { r = 1; }
    R("Q01", r);
    return 0;
}
