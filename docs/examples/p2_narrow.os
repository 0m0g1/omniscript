module Console = import "standard/1/Console.os";
// Record the exact warning text for each line. Values EXPECT: 705032704 / 44 / -56
function main() => int {
    let big: i64 = 5000000000;
    let n: i32 = big;
    let b: u8 = 300;
    let c: i8 = 200;
    Console.println(n as i64);
    Console.println(b as i64);
    Console.println(c as i64);
    return 0;
}
