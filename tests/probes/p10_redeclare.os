module Console = import "standard/1/Console.os";
// Same-scope redeclaration. EXPECT: a compile error. Record what happens.
function main() => int {
    let x: int = 1;
    let x: int = 2;
    Console.println(x);
    return 0;
}
