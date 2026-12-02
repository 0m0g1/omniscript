module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// Enum semantics: ==, != , as int, explicit values. Each line is independent info.
enum Op { Add, Sub, Mul }
enum Code { A = 5, B = 7 }
function main() => int {
    let o: Op = Op.Mul;
    if (o == Op.Mul) { check("enum == member", 1, 1); } else { check("enum == member", 0, 1); }
    if (o != Op.Add) { check("enum != member", 1, 1); } else { check("enum != member", 0, 1); }
    check("Op.Mul as int", Op.Mul as int, 2);
    check("explicit value Code.B", Code.B as int, 7);
    return 0;
}
