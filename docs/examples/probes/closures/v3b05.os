module Console = import "standard/1/Console.os";
function main() => int {
    let c: closure(int) => int = (x: int) => int { return x + 1; };
    Console.println(c(3));
    return 0;
}
