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
const BASE: int = 0x100;
const TWICE: int = BASE * 2;
let G1: i64 = BASE + 4;
let G2: i64;
let GA: u8[8];
function main() => int {
    check("const from const", TWICE, 512);
    check("global init expr using const", G1, 260);
    check("global scalar zero-init", G2, 0);
    check("global array zero-init", GA[7], 0);
    let LA: u8[8];
    check("local array zero-init (info)", LA[3], 0);
    let ls: i64;
    check("local scalar zero-init (info)", ls, 0);
    return 0;
}
