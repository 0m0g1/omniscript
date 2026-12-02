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
struct Buf { n: int = 3; }
function f(b: Buf&) => int { return b.n; }
function main() => int {
    let b: Buf;
    check("T& param, f(b)", f(b), 3);
    return 0;
}
