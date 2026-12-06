// EXPECT exactly 2 syntax errors, nothing runs:
//  1. "The value of a match expression must be a variable or a field"   (line of `match (f(1))`)
//  2. "A match expression needs a default arm"                          (line of `match (v) { 1 => 2 }`)
module Console = import "standard/1/Console.os";

function f(x: int) => int { return x; }

function main() => int {
    let a: int = match (f(1)) { 1 => 2, _ => 3 };
    let v: int = 1;
    let b: int = match (v) { 1 => 2 };
    return 0;
}
