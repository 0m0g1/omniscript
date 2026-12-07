module Console = import "standard/1/Console.os";
function apply(g: closure(int) => int, v: int) => int { return g(v); }
function main() => int {
    Console.println(apply((x: int) => int { return x * 2; }, 4));
    return 0;
}
