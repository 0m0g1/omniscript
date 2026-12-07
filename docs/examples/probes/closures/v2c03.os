module Console = import "standard/1/Console.os";
function apply(g: closure(int) => int, v: int) => int { return g(v); }
function f(x: int) => int { return x + 1; }
function main() => int {
    let c: closure(int) => int = f;
    Console.println(apply(c, 3));
    return 0;
}
