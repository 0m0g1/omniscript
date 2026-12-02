// EXPECT: runs; prints add=42 seven=7 inc=10 load=41
module Console = import "standard/1/Console.os";

function add_asm(a: int, b: int) => int {
    return asm("mov $0, $1; add $0, $2" : "=&r"(int) : "r"(a), "r"(b));
}
function seven() => u8 {
    return asm("mov al, 7" : "={al}"(u8));
}
function inc(n: int) => int {
    return asm("mov eax, ecx; add eax, 1" : "={eax}"(int) : "{ecx}"(n));
}
function load32(p: int*) => int {
    return asm("mov eax, [$1]" : "={eax}"(int) : "r"(p));
}

function main() => int {
    let x: int = 41;
    Console.println(`add=${add_asm(40, 2)}`);
    Console.println(`seven=${seven() as int}`);
    Console.println(`inc=${inc(9)}`);
    Console.println(`load=${load32(&x)}`);
    return 0;
}
