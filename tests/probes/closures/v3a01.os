module Console = import "standard/1/Console.os";
function main() => int {
    let f = (x: int) => int { return x + 1; };
    Console.println(f(3));
    return 0;
}
