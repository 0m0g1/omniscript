// tests/probes/closures/move03_stack_closure_cannot_return.os
// EXPECT: compile error "Closure 'addK' captures variables of 'bad(int)' and cannot escape it" (no move), exit != 0
module Console = import "standard/1/Console.os";
function bad(k: int) => closure(int) => int {
    function addK(x: int) => int { return x + k; }
    return addK;
}
function main() => int {
    let c: closure(int) => int = bad(1);
    Console.println(c(1));
    return 0;
}
