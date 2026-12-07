module Console = import "standard/1/Console.os";
function f(x: int) => int { return x + 1; }
function g(x: int) => int { return x * 10; }
function main() => int {
    let c: closure(int) => int = f;
    c = g;
    Console.println(c(3));
    return 0;
}
