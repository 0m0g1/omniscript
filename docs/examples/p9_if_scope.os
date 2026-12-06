module Console = import "standard/1/Console.os";
// Do normal bodies scope correctly? EXPECT: 2 / d-if / 1 / end
// (If this is right, bare blocks should be lowered the same way as an if/while body.)
function main() => int {
    let x: int = 1;
    if (true) {
        let x: int = 2;
        defer Console.println("d-if");
        Console.println(x);
    }
    Console.println(x);
    Console.println("end");
    return 0;
}
