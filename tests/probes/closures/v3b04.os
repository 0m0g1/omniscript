module Console = import "standard/1/Console.os";
function main() => int {
    let f = (x: int) => x + 1;
    Console.println(f(3));
    return 0;
}
