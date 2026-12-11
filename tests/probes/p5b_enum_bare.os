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
enum Mode { Idle, Run }
function main() => int {
    let x: int = Run;
    check("plain enum bare name (C-style unscoped)", x, 1);
    return 0;
}
