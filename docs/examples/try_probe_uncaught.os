// Uncaught throw. Run, then check: $LASTEXITCODE (guide: ends silently, exit code unchecked).
module Console = import "standard/1/Console.os";
function main() => int {
    Console.println("before");
    throw "uncaught";
    Console.println("after (should not print)");
    return 0;
}
