module Console = import "standard/1/Console.os";
// EXPECT: ONE error (y not declared), count line says 1.
function main() => int {
    { let y: int = 5; }
    let z: int = y;
    return 0;
}