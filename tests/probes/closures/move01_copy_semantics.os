module Console = import "standard/1/Console.os";
module A = import "standard/1/Arena.os";
function makeAdder(a: A.Arena*, k: int) => closure(int) => int {
    move(a) function addK(x: int) => int { return x + k; }
    return addK;
}
function main() => int {
    let ar: A.Arena;
    let a: A.Arena* = &ar;
    let add10: closure(int) => int = makeAdder(a, 10);
    Console.println(add10(5));
    return 0;
}