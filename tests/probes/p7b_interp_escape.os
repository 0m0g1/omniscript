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
    let n: int = 1;
    Console.println(`literal: \${n}`);
    Console.println("expect: literal: ${n}");
    return 0;
}
