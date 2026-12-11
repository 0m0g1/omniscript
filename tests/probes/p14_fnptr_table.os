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
function dbl(x: int) => int { return x * 2; }
function inc(x: int) => int { return x + 1; }
let T: (fn(int) => int)[2];
function main() => int {
    T[0] = dbl;
    T[1] = inc;
    check("fnptr table [0]", T[0](4), 8);
    check("fnptr table [1]", T[1](4), 5);
    let k: int = 1;
    check("fnptr dynamic index", T[k](10), 11);
    return 0;
}
