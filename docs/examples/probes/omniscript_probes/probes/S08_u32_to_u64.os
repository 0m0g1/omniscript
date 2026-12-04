// PROBE: S08_u32_to_u64
// WHAT: u32 4000000000 -> u64 -> i64 via cast
// EXPECT: S08=4000000000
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
    let w: u64 = x;
    let v: i64 = w as i64;
    R("S08", v);
    return 0;
}
