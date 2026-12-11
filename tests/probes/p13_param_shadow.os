// EXPECT exactly 2 errors, nothing runs:
//  "Variable 'n' is already declared in this scope (as a parameter)"   at `let n` in f
//  "Variable 'k' is already declared in this scope (as a parameter)"   at `let k` in g (second parameter)
module Console = import "standard/1/Console.os";

function f(n: int) => int {
    let n: int = 5;
    return n;
}

function g(a: int, k: int) => int {
    let k = 1;
    return a + k;
}

function main() => int {
    Console.println(f(1));
    return 0;
}
