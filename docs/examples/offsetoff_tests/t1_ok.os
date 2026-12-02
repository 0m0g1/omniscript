// EXPECT: compiles and runs, prints the values below
module Console = import "standard/1/Console.os";

struct P { a: u8; b: u64; c: u8; }
struct Q { x: int; y: int; z: i64; }

static_assert(offsetof(P, a) == 0);
static_assert(offsetof(P, b) == 8, "b must be at offset 8");
static_assert(offsetof(P, c) == 16, "c must be at offset 16");
static_assert(sizeof(P) == 24, "P size");
static_assert(offsetof(Q, z) == 8);
static_assert(sizeof(Q) == 16);
static_assert(1 + 1 == 2, "plain constant expression");

let ob: int = offsetof(P, b);
let oc: int = offsetof(P, c);
let oz: int = offsetof(Q, z);

function main() => int {
    Console.println(`offsetof(P,b) = ${ob}`);   // 8
    Console.println(`offsetof(P,c) = ${oc}`);   // 16
    Console.println(`offsetof(Q,z) = ${oz}`);   // 8
    Console.println(`sizeof(P)     = ${sizeof(P)}`); // 24
    return 0;
}
