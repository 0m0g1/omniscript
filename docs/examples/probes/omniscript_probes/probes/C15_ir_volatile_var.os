// PROBE: C15_ir_volatile_var
// WHAT: IR at -O 2 for a volatile variable should contain volatile load/store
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
    let x: volatile u32 = 7;
    x = x + 1;
    let v: i64 = x;
    R("C15", v);
    return 0;
}
