// EXPECT:
// 3
// 9
// 4
// 7
// done
// (reassigning a parameter and shadowing it in an inner block / for loop stay legal; no errors)
module Console = import "standard/1/Console.os";

function f(n: int) => int {
    n = n + 2;                         // reassign: legal
    return n;
}

function g(n: int) => int {
    let r: int = 0;
    { let n: int = 9; r = n; }         // inner block shadows the parameter: legal
    return r;
}

function h(i: int) => int {
    let t: int = 0;
    for (let i: int = 0; i < 4; i = i + 1) { t = i + 1; }   // loop variable in its own scope: legal
    return t;
}

function k(x: int) => int {
    let y: int = x;                    // different name: legal
    return y;
}

function main() => int {
    Console.println(f(1));
    Console.println(g(1));
    Console.println(h(1));
    Console.println(k(7));
    Console.println("done");
    return 0;
}
