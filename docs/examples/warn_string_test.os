// docs/examples/warn_string_test.os
// Expected compiler WARNINGS (the program still builds and runs):
//   line A: Integer literal 200 does not fit in 'i8' ... wraps to -56
//   line B: Integer literal 300 does not fit in 'u8' ... wraps to 44
//   line C: Implicit narrowing of 'big' from 'i64' to 'i32' ...
//   line D: Implicit narrowing of 'f' from 'f64' to 'i32' ...
// No warning for: in-range literals, `-128` into i8, explicit `as`, widening.
// Expected output:  "multiple lines but joined"  then  "Dear Bo," / "Your order" / "- tea"  then the uncaught message, exit code 1.

module Console = import "standard/1/Console.os";

function main() => int {
    let a: i8 = 200;                 // A
    let b: u8 = 300;                 // B
    let ok1: i8 = 100;
    let ok2: i8 = -128;
    let ok3: u8 = 255;
    let big: i64 = 5;
    let c: i32 = big;                // C
    let f: f64 = 2.5;
    let d: i32 = f;                  // D
    let e: i32 = big as i32;         // explicit: no warning
    let w: i64 = c;                  // widening: no warning

    let s = "multiple lines
             but joined";
    Console.println(s);

    let who = "Bo";
    let t = r`Dear ${who},
        Your order
        - tea`;
    Console.println(t);

    let who2 = "Bo";
    Console.println(`${who2}`);        // Bo
    Console.println(`x${who2}`);       // xBo
    Console.println(`${who2}x`);       // Box

    throw 7;                         // nothing catches this: message on stderr, exit code 1
    return 0;
}
