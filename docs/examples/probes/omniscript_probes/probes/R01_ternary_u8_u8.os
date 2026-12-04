// PROBE: R01_ternary_u8_u8
// WHAT: c ? u8 : u8 into u8 (isolates W03)
// EXPECT: R01=200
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
    let d: u8 = 100;
    let r: u8 = c ? a : d;
    let v: i64 = r as i64;
    R("R01", v);
    return 0;
}
