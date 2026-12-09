// EXPECT-EXIT: 0
safe function f() => int {
 let x: int = 7;
 let q: int* = null;
 let pp: int** = &q;
 *pp = &x;
 return *q;
}
function main() => int { return f() - 7; }
