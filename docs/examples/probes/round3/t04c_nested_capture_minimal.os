// t04c_nested_capture_minimal.os
// Closer (negative): minimal nested-capture case.
// Expected: compile OK, runtime error "Variable 'base' not found in scope", exit 1.
// If it ever passes, the closures gap is closed and p8/t04a can be re-examined.
module Console = import "standard/1/Console.os";

function outer() => int {
    let base: int = 10;
    let inner = function() => int { return base + 1; };
    return inner();
}

function main() => int {
    let r: int = outer();
    Console.println(r);   // unreachable if capture fails
    return 0;
}