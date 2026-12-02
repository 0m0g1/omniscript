module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
function main() => int {
    check("1 + 2 << 3 (C 24)", 1 + 2 << 3, 24);
    check("2 * 3 << 1 (12)", 2 * 3 << 1, 12);
    check("1 << 2 * 3 (64)", 1 << 2 * 3, 64);
    check("4 | 1 << 2 (C 4)", 4 | 1 << 2, 4);
    check("1 | 6 ^ 3 & 2 (C 5)", 1 | 6 ^ 3 & 2, 5);
    check("1 ^ 2 & 3 (C 3)", 1 ^ 2 & 3, 3);
    check("6 & 3 | 8 (10)", 6 & 3 | 8, 10);
    check("8 | 6 & 3 (10)", 8 | 6 & 3, 10);
    check("1 + 2 & 3 (3)", 1 + 2 & 3, 3);
    check("5 - 2 - 1 (2)", 5 - 2 - 1, 2);
    check("100 / 10 / 5 (2)", 100 / 10 / 5, 2);
    check("8 >> 1 >> 1 (2)", 8 >> 1 >> 1, 2);
    check("-2 << 1 (-4)", -2 << 1, -4);
    check("~0 & 0xFF (255)", ~0 & 0xFF, 255);
    check("(4 & 1 == 1) is (4&1)==1 -> 0 here", (4 & 1 == 1) as i64, 0);
    check("1 || 0 && 0 (1)", (true || false && false) as i64, 1);
    return 0;
}
