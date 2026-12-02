module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R8: single fn pointer as a struct field, called through the field (p.fn(v) per guide).
function inc(x: int) => int { return x + 1; }
struct Ops { f: fn(int) => int; }
function main() => int {
    let o: Ops;
    o.f = inc;
    check("o.f(5)", o.f(5) as i64, 6);
    return 0;
}
