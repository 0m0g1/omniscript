module Console = import "standard/1/Console.os";
// Run, then $LASTEXITCODE. Current: prints "before", exit 0. Wanted: message on stderr + non-zero.
function main() => int {
    Console.println("before");
    throw "boom";
    return 0;
}
