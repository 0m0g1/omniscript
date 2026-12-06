module Console = import "standard/1/Console.os";
// Run, then $LASTEXITCODE. EXPECT 7 if main's return value becomes the exit code. Record the real value.
function main() => int {
    Console.println("exit test");
    return 7;
}
