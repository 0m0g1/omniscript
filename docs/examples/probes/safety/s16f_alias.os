// EXPECT-EXIT: 1
// EXPECT-ERR: would outlive
safe function f() => int* {
 let x: int = 1;
 let q: int* = &x;
 return q;
}
function main() => int { return 0; }
