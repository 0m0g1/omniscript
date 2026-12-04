// PROBE: Q03_cast_i16_lt_40000
// WHAT: (y as int) < 40000 with i16 1000
// EXPECT: Q03=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let y: i16 = 1000;
    let r: i64 = 0;
    if ((y as int) < 40000) { r = 1; }
    R("Q03", r);
    return 0;
}
