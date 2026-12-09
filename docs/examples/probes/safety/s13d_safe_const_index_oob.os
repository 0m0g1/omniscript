// PROBE: constant index past the end of a fixed array inside safe
// ASKS: one error "Constant index 3 is out of bounds for an array of 3 elements"
// EXPECT-NOT-OUT: ran
module Console = import "standard/1/Console.os";

function main() => int {
    safe {
        let a: int[3];
        let x: int = a[3];
    }
    Console.println("ran");
    return 0;
}
