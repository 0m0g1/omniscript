// EXPECT-EXIT: 1
// EXPECT-ERR: would outlive
safe function f(c: int) => int* {
 let x: int = 1;
 let y: int = 2;
 return c != 0 ? &x : &y;
}
function main() => int { return 0; }
