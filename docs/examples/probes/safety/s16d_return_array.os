// EXPECT-ERR: outlive
safe function f() => int* {
    let a: int[3];
    return a;
}
function main() => int { return 0; }
