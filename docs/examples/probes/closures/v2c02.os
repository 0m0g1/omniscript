module Console = import "standard/1/Console.os";
function main() => int {
    let k = 10;
    function addk(x: int) => int { return x + k; }
    let c: closure(int) => int = addk;
    Console.println(c(3));
    return 0;
}
