module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// Guide open probe: extra script args reach main. Run: os t09_main_args.os alpha beta
// Want argc = 3, argv[1] = alpha, argv[2] = beta.
function main(argc: int, argv: char**) => int {
    Console.println(`argc = ${argc}`);
    if (argc > 1) { Console.println(`argv[1] = ${argv[1]}`); }
    if (argc > 2) { Console.println(`argv[2] = ${argv[2]}`); }
    return 0;
}
