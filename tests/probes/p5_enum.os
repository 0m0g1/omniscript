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
enum Op { Nop, Add = 5, Sub }
function f(o: Op) => int {
    switch (o) {
        case Op.Add: return 1;
        case Op.Sub: return 2;
        default: return 0;
    }
    return 0;
}
function main() => int {
    check("explicit value", Op.Add as int, 5);
    check("auto-increment after explicit", Op.Sub as int, 6);
    check("switch on enum", f(Op.Sub), 2);
    let o: Op = Op.Add;
    let r: i64 = 0;
    if (o == Op.Add) { r = 1; }
    check("enum ==", r, 1);
    return 0;
}
