// PROBE: A03_u8_plus_int_var
// WHAT: u8 200 + int variable 100
// EXPECT: A03=300
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


function main() => int {
    let a: u8 = 200;
    let n: int = 100;
    let c: int = a + n;
    let v: i64 = c;
    R("A03", v);
    return 0;
}
