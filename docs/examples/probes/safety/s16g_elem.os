// EXPECT-EXIT: 1
// EXPECT-ERR: would outlive
safe function f() => int* {
 let a: int[3];
 return &a[1];
}
function main() => int { return 0; }
