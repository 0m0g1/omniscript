// PROBE: same constructs outside safe still compile and run; safe deref/addr-of is fine
// ASKS: no false errors
// EXPECT-OUT: 2
module Console = import "standard/1/Console.os";

let a: int[3] = [1, 2, 3];
function main() => int {
    let p: int* = &a[0];
    let q: int* = p + 1;
    safe {
        let r: int* = &a[1];
        let v: int = *r;
    }
    Console.log(*q);
    return 0;
}
