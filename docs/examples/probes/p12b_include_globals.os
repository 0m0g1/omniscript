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
include "docs/examples/probes/m12_mod.os";
function main() => int {
    check("included global", COUNTER, 7);
    bump();
    check("included fn mutates", COUNTER, 8);
    return 0;
}
