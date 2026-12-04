// PROBE: Z03_interp_u8
// WHAT: interpolate a u8 200 variable
// EXPECT: TEXT 200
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
    let s = `${x}`;
    Console.println(s);
    return 0;
}
