// Diagnostic: which form of "return the asm value" works? EXPECT v1=5 and v2=6.
module Console = import "standard/1/Console.os";

function v1() => int {
    let r: int = asm("mov eax, 5" : "={eax}"(int));
    return r;
}
function v2() => int {
    return asm("mov eax, 6" : "={eax}"(int));
}

function main() => int {
    Console.println(`v1=${v1()}`);
    Console.println(`v2=${v2()}`);
    return 0;
}
