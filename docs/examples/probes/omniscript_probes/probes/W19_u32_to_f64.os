// PROBE: W19_u32_to_f64
// WHAT: u32 4e9 -> f64
// EXPECT: W19=4000000000
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u32 = 4000000000;
    let d: f64 = x;
    let v: i64 = d as i64;
    R("W19", v);
    return 0;
}
