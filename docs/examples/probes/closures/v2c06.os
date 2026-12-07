module Console = import "standard/1/Console.os";
function make() => int {
    let k = 10;
    function addk(x: int) => int { return x + k; }
    let c: closure(int) => int = addk;
    return 0;
}
function main() => int {
    return make();
}
