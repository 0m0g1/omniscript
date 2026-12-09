// PROBE: valid constant indexes and a non-constant index inside safe, plus OOB outside safe
// ASKS: compiles and runs with no error; prints 7
// EXPECT-OUT: 7
module Console = import "standard/1/Console.os";

function main() => int {
    let a: int[3];
    a[0] = 7;
    safe {
        let b: int[3];
        b[2] = 1;
        let i: int = 1;
        b[i] = 2;
    }
    let z: int = a[3];
    Console.println(a[0]);
    return 0;
}
