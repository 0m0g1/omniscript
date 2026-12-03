// t17a_postfix_baseline.os
// Known-working baseline (p14, t06d). If this fails, the harness is broken.
module Console = import "standard/1/Console.os";

function add(a: int, b: int) => int { return a + b; }
function mul(a: int, b: int) => int { return a * b; }

let T: (fn(int, int) => int)[2];

function main() => int {
    T[0] = add;
    T[1] = mul;
    let r0: int = T[0](3, 4);   // expect 7
    let r1: int = T[1](3, 4);   // expect 12
    if (r0 == 7)  { Console.println("postfix T[0](3,4)=7 ok"); } else { Console.println("postfix T[0] FAIL"); }
    if (r1 == 12) { Console.println("postfix T[1](3,4)=12 ok"); } else { Console.println("postfix T[1] FAIL"); }
    return 0;
}