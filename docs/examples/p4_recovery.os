module Console = import "standard/1/Console.os";
// EXPECT: exactly 1 syntax error (the stray ") {" line), no follow-on errors.
function main() => int {
    try {
        ) { let q: int = 1; }
        Console.println("ok");
    } catch (e: int) { }
    return 0;
}
