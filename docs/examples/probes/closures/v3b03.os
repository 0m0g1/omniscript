module Console = import "standard/1/Console.os";
function main() => int {
    let k = 10;
    let c: closure(int) => int = (x: int) => x + k;
    Console.println(c(5));
    return 0;
}
