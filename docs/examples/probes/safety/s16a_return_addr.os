// EXPECT-ERR: outlive
safe function f() => int* {
    let x: int = 1;
    return &x;
}
function main() => int { return 0; }
