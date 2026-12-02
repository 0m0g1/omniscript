module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    Console.print(name);
    if (got == want) {
        Console.println(" ok");
    } else {
        Console.println(" FAIL got:");
        Console.println(got);
        Console.println("want:");
        Console.println(want);
    }
}
let A: i64[4];
struct S { f: i64 = 1; }
function main() => int {
    check("global array zero-init", A[3], 0);
    let x: i64 = 1;
    x |= 6;  check("|=", x, 7);
    x &= 5;  check("&=", x, 5);
    x ^= 1;  check("^=", x, 4);
    x <<= 3; check("<<=", x, 32);
    x >>= 2; check(">>=", x, 8);
    A[1] = 3; A[1] |= 4; check("array elem |=", A[1], 7);
    A[2] += 5;           check("array elem +=", A[2], 5);
    A[2] <<= 1;          check("array elem <<=", A[2], 10);
    let s: S;
    s.f |= 6; check("field |=", s.f, 7);
    let i: int = 0;
    i++; i++; check("++", i, 2);
    i--; check("--", i, 1);
    return 0;
}
