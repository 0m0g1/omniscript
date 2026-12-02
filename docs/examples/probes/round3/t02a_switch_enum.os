module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R4: switch directly on an enum value.
enum Op { Add, Sub, Mul }
function pick(o: Op) => i64 {
    switch (o) {
        case Op.Add: return 1;
        case Op.Sub: return 2;
        case Op.Mul: return 3;
        default: return 0;
    }
    return 0;
}
function main() => int {
    check("switch enum Add", pick(Op.Add), 1);
    check("switch enum Sub", pick(Op.Sub), 2);
    check("switch enum Mul", pick(Op.Mul), 3);
    return 0;
}
