// EXPECT-EXIT: 1
// EXPECT-ERR: would outlive
safe function f(out: int**) => void {
 let x: int = 1;
 let q: int* = &x;
 *out = q;
}
function main() => int { return 0; }
