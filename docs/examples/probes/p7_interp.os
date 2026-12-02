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
function main() => int {
    let n: int = 42;
    let h: i64 = 255;
    Console.println(`n = ${n}`);
    let s = `h = ${h} ok`;
    Console.println(s);
    Console.println(`expr = ${n + 1}`);
    Console.println(`str = ${"x"}`);
    Console.println("expect: n = 42 / h = 255 ok / expr = 43 / str = x");
    return 0;
}
