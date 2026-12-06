// EXPECT values (one per line, in this order):
// 44        let u8 = 300
// 44        argument 300 to a u8 parameter
// 44        return 300 from a u8 function
// 44        struct field initialised with 300
// 44        array element assigned 300
// 44        ternary branch 300
// 255       hex 0x1FF into u8
// 44        const u8 = 300
// -56       i8 = 100 + 100
// 16777216  double 16777217.0 into float
// -294967296 u32 4000000000 into int
// 3         float 3.7 into int
// 44        int variable 300 into u8
// 705032704 i64 5000000000 into int (control: known to warn)
// EXPECT warnings: every line marked W below should print one warning on stderr naming that line.
// Paste the full output; I only need to know which W lines printed no warning and the exact warning texts.
module Console = import "standard/1/Console.os";

struct S { a: u8 = 0; }
const KC: u8 = 300;                                  // W const
function pu(a: u8) => int { return a as int; }
function ru() => u8 { return 300; }                  // W return

function main() => int {
    let a: u8 = 300;                                 // W let
    Console.println(a as int);
    Console.println(pu(300));                        // W argument
    Console.println(ru() as int);
    let s: S = { a: 300 };                           // W field
    Console.println(s.a as int);
    let arr: u8[2];
    arr[1] = 300;                                    // W array element
    Console.println(arr[1] as int);
    let t: u8 = true ? 300 : 1;                      // W ternary
    Console.println(t as int);
    let h: u8 = 0x1FF;                               // W hex
    Console.println(h as int);
    Console.println(KC as int);
    let f: i8 = 100 + 100;                           // W folded sum
    Console.println(f as int);

    let d: double = 16777217.0;
    let fl: float = d;                               // W double to float
    Console.println(fl as int);
    let u: u32 = 4000000000;
    let i: int = u;                                  // W u32 to int
    Console.println(i);
    let ff: float = 3.7;
    let ii: int = ff;                                // W float to int
    Console.println(ii);
    let n: int = 300;
    let b: u8 = n;                                   // W int to u8
    Console.println(b as int);
    let big: i64 = 5000000000;
    let sm: int = big;                               // W i64 to int
    Console.println(sm);
    return 0;
}
