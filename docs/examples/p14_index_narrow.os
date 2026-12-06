module Console = import "standard/1/Console.os";
// EXPECT: exactly 1 warning (300 does not fit in UInt8, wraps to 44) on arr[1] = 300.
// Prints 44 / 7 / 70000 (float printing may show 70000.0).
function main() => int {
    let arr: u8[2];
    arr[0] = 7;
    arr[1] = 300;
    let fa: float[1];
    fa[0] = 70000;
    Console.println(arr[1]);
    Console.println(arr[0]);
    Console.println(fa[0]);
    return 0;
}
