// PROBE: W22_i8_minus1_as_u8
// WHAT: control: (i8 -1 as u8) as i64 is 255
// EXPECT: W22=255
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: i8 = -1;
    let v: i64 = (x as u8) as i64;
    R("W22", v);
    return 0;
}
