// PROBE: W15_u32_gt
// WHAT: u32 4e9 > 2000000000
// EXPECT: W15=1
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
    let r: i64 = 0;
    if (x > 2000000000) { r = 1; }
    R("W15", r);
    return 0;
}
