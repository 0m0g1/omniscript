module Console = import "standard/1/Console.os";
function main() => int {
    let k = 10;
    function addk(x: int) => int { return x + k; }
    let p: fn(int) => int = addk;
    return 0;
}
