// t17b_prefix_form.os
// Closes: does the prefix [N]T form work in practice?
// Guide §3 says postfix only; parseType in source accepts prefix [?]; t06a/t06b are
// NAMED "prefix" but the sources weren't inspected, so this settles it.
// If this fails to parse with "[N]fn(..) not accepted" or similar -> §3 is correct, item stays [?].
// If this runs -> §3 must drop "postfix only".
module Console = import "standard/1/Console.os";

function add(a: int, b: int) => int { return a + b; }
function mul(a: int, b: int) => int { return a * b; }

let T: [2]fn(int, int) => int;

function main() => int {
    T[0] = add;
    T[1] = mul;
    let r0: int = T[0](3, 4);   // expect 7
    let r1: int = T[1](3, 4);   // expect 12
    if (r0 == 7)  { Console.println("prefix T[0](3,4)=7 ok"); } else { Console.println("prefix T[0] FAIL"); }
    if (r1 == 12) { Console.println("prefix T[1](3,4)=12 ok"); } else { Console.println("prefix T[1] FAIL"); }
    return 0;
}