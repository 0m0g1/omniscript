module Console = import "standard/1/Console.os";
// EXPECT: ONE compile error (y not declared) if blocks scope locals; prints 5 if they do not.
function main() => int {
    { let y: int = 5; }
    Console.println(y);
    return 0;
}
