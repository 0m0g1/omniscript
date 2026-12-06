module Console = import "standard/1/Console.os";
function main() => int {
    let c: fn(int) => int = (x: int) => x * 2;
    Console.println(c(4));
    return 0;
}
