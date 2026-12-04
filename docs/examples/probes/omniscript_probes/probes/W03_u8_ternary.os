// PROBE: W03_u8_ternary
// WHAT: c ? u8 200 : 0 into i64
// EXPECT: W03=200
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u8 = 200;
    let c: bool = true;
    let v: i64 = c ? x : 0;
    R("W03", v);
    return 0;
}
