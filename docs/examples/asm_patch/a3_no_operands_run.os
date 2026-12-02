// EXPECT: runs; prints ok=5 (old no-operand form and the att dialect still work)
module Console = import "standard/1/Console.os";

function five() => int {
    return asm att("movl $$5, %eax" : "={eax}"(int));
}

function main() => int {
    asm("nop");
    asm att("nop");
    Console.println(`ok=${five()}`);
    return 0;
}
