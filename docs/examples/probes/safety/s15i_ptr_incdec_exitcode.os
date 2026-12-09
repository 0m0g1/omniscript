// PROBE: p++ / --p step by element size, no console (isolates the `console` resolve failure seen in s15f)
// ASKS: does p++ outside safe walk an int array? 2 + 3*10 + 2*100 = 232
// EXPECT-EXIT: 232
let a: int[3] = [1, 2, 3];
function main() => int {
    let p: int* = &a[0];
    let s: int = 0;
    p++;
    s += *p;
    p++;
    s += *p * 10;
    --p;
    s += *p * 100;
    return s;
}
