module Console = import "standard/1/Console.os";
// BUG-007: record the three values. (233 / 233 / 233 would mean fixed.)
function main() => int {
    let c: char = 233;
    let d: char = 'A';
    let e: u8 = 233;
    Console.println(c as i64);
    Console.println(d as i64);
    Console.println(e as i64);
    return 0;
}
