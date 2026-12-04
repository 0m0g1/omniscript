// PROBE: R04_ternary_u8_int
// WHAT: c ? u8 : int variable into i64
// EXPECT: R04=200
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


function main() => int {
    let c: bool = true;
    let a: u8 = 200;
    let n: int = 0;
    let v: i64 = c ? a : n;
    R("R04", v);
    return 0;
}
