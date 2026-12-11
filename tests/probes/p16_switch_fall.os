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
function f(x: int) => int {
    let r: int = 0;
    switch (x) {
        case 1: r = r + 1;
        case 2: r = r + 10; break;
        case 3: case 4: r = r + 100; break;
        default: r = r + 1000;
    }
    return r;
}
function main() => int {
    check("fall-through (C: 11, no fall-through: 1)", f(1), 11);
    check("case 2", f(2), 10);
    check("stacked labels 3", f(3), 100);
    check("stacked labels 4", f(4), 100);
    check("default", f(9), 1000);
    return 0;
}
