module Console = import "standard/1/Console.os";
// EXPECT (patch 2 applied): 3217031680 / 3217031684 / 3217031680 / 7 / 3
function main() => int {
    let a = 3217031168 + 512;
    Console.println(a);
    let off: i32 = 4;
    let vec: i64 = 3217031168 + 512 + (off as i64);
    Console.println(vec);
    const K: i64 = 3217031168;
    Console.println(K + 512);
    Console.println(3 + 4);
    let s = 1 + 2;
    Console.println(s);
    return 0;
}
