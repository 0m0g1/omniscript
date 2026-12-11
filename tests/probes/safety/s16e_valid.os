// EXPECT-EXIT: 0
struct H { p: int*; }
safe function same(p: int*) => int* { return p; }
safe function wrap(p: int*) => H {
    let h: H;
    h.p = p;
    return h;
}
safe function local() => int {
    let x: int = 3;
    let p: int* = &x;
    return *p;
}
function main() => int { return 0; }
