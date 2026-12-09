// EXPECT-EXIT: 1
// EXPECT-ERR: would outlive
function f() => int* {
 let x: int = 1;
 safe {
  return &x;
 }
}
function main() => int { return 0; }
