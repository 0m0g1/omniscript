module Console = import "standard/1/Console.os";
// EXPECT: 2 then 1 if blocks scope locals (shadowing). A redeclaration error means they do not.
function main() => int {
    let x: int = 1;
    { let x: int = 2; Console.println(x); }
    Console.println(x);
    return 0;
}
