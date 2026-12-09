// EXPECT-ERR: outlive
safe function f(out: int**) => int {
    let x: int = 1;
    *out = &x;
    return 0;
}
function main() => int { return 0; }
