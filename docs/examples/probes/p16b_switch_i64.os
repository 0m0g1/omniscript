module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    Console.print(name);
    if (got == want) {
        Console.println(" ok");
    } else {
        Console.println(" FAIL got:");
        Console.println(got);
        Console.println("want:");
        Console.println(want);
    }
}
let B: u8[2];
function g(v: i64) => int {
    switch (v) {
        case 0x12: return 1;
        case 0x80010000: return 2;
        default: return 0;
    }
    return 0;
}
function h(b: u8) => int {
    switch (b) {
        case 0x12: return 1;
        default: return 0;
    }
    return 0;
}
function main() => int {
    check("switch i64 small", g(0x12), 1);
    check("switch i64 0x80010000", g(0x80010000), 2);
    check("switch i64 default", g(5), 0);
    B[0] = 0x12;
    check("switch u8", h(B[0]), 1);
    return 0;
}
