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
    let v: int = 4;
    let z: int = 0;
    let r: i64 = 0;
    if (v & 4) { r = 1; }
    check("if (int expr)", r, 1);
    r = 0;
    if (!z) { r = 1; }
    check("!int", r, 1);
    r = 0;
    if (v) { r = 1; }
    check("if (int var)", r, 1);
    let t: i64 = v ? 7 : 9;
    check("ternary int cond", t, 7);
    r = 0;
    if ((v & 4) && !z) { r = 1; }
    check("int && int", r, 1);
    return 0;
}
