// EXPECT: error: asm input 0 must be an integer or a pointer
struct P { a: int; b: int; }
function f(p: P) => void { asm("nop" : : "r"(p)); }
