module Console = import "standard/1/Console.os";
function apply(g: closure(int) => int, v: int) => int { return g(v); }
function main() => int {
    let k = 10;
    Console.println(apply((x: int) => int { return x + k; }, 5));
    return 0;
}
