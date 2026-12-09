// EXPECT-EXIT: 1
// EXPECT-ERR: would outlive
function id(p: int*) => int* { return p; }
safe function f() => int* {
 let x: int = 1;
 return id(&x);
}
function main() => int { return 0; }
