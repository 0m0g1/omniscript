// Pointer arithmetic. Run like p18. Expected: six PASS lines.
// If a line errors instead, paste the exact message (type-check vs IR error tells which file).
module Console = import "standard/1/Console.os";

function check(name: char*, got: i64, want: i64) => void {
    if (got == want) {
        Console.print("PASS ");
        Console.println(name);
    } else {
        Console.print("FAIL ");
        Console.println(name);
        Console.print("  got:  ");
        Console.println(got);
        Console.print("  want: ");
        Console.println(want);
    }
}

let a: int[4];
a[0] = 10;
a[1] = 20;
a[2] = 30;
a[3] = 40;
let p: int* = &a[0];

let q: int* = p + 2;
check("p + 2", q[0] as i64, 30);

let r: int* = q - 1;
check("q - 1", r[0] as i64, 20);

let s: int* = 3 + p;
check("3 + p", s[0] as i64, 40);

check("q - p (elements)", q - p, 2);

let n: i64 = 1;
let t: int* = p + n;                 // non-literal i64 offset
check("p + n (i64)", t[0] as i64, 20);

let k: u8 = 2;
let u: int* = p + k;                 // narrow unsigned offset
check("p + k (u8)", u[0] as i64, 30);
