module Console = import "standard/1/Console.os";
function mk() => closure(int) => int {
    function inc(x: int) => int { return x + 1; }
    return inc;
}
function main() => int { return 0; }
