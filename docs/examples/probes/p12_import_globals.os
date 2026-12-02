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
module M = import "docs/examples/probes/m12_mod.os";
function main() => int {
    check("read imported global", M.COUNTER, 7);
    M.COUNTER = 20;
    check("write imported global", M.COUNTER, 20);
    M.bump();
    check("imported fn sees write", M.COUNTER, 21);
    return 0;
}
