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
function main(argc: int, argv: char**) => int {
    Console.println("argc:");
    Console.println(argc as i64);
    let i: int = 0;
    while (i < argc) {
        Console.println(argv[i]);
        i = i + 1;
    }
    return 0;
}
