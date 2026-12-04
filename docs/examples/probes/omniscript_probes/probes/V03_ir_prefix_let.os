// PROBE: V03_ir_prefix_let
// WHAT: IR -O 2: `volatile let x` (accepted in round 1)
// EXPECT: IR
// MODE: ir
// GREP: load volatile
// GREP: store volatile
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    volatile let x: u32 = 7;
    x = x + 1;
    let v: i64 = x;
    R("V03", v);
    return 0;
}
