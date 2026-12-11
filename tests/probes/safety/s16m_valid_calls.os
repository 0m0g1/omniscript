// EXPECT-EXIT: 0
safe function bump(p: int*) => void { *p = *p + 1; }
safe function pass(p: int*) => int* { return p; }
safe function f() => int {
 let x: int = 1;
 let p: int* = &x;
 bump(p);
 let q: int* = pass(p);
 return *q + x;
}
function main() => int { return f() - 4; }
