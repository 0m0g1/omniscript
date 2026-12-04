// PROBE: R02_ternary_u8_lit
// WHAT: c ? u8 : literal into u8
// EXPECT: R02=200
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
    let r: u8 = c ? a : 0;
    let v: i64 = r as i64;
    R("R02", v);
    return 0;
}
