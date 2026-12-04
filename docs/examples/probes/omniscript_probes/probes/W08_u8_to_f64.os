// PROBE: W08_u8_to_f64
// WHAT: u8 200 -> f64
// EXPECT: W08=200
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
    let d: f64 = x;
    let v: i64 = d as i64;
    R("W08", v);
    return 0;
}
