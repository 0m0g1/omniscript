// EXPECT-ERR: outlive
struct H { p: int*; }
safe function f() => H {
    let x: int = 1;
    let h: H;
    h.p = &x;
    return h;
}
function main() => int { return 0; }
