// EXPECT-EXIT: 1
// EXPECT-ERR: would outlive
let g: int* = null;
safe function f() => void {
 let x: int = 1;
 g = &x;
}
function main() => int { return 0; }
