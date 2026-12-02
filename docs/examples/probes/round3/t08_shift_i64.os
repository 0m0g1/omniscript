module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R2 corrected expectations: cast to i64 BEFORE the shift. All must pass.
function main() => int {
    let u: u8 = 0x81;
    let a: i64 = (u as i64) << 24;
    check("i64 var = (u8 as i64) << 24", a, 2164260864);
    let b: i64 = (u as i64) << 24 | 0x100;
    check("i64 | shifted", b, 2164261120);
    let c: int = (u as int) << 24;
    check("int shift stays 32-bit", c as i64, -2130706432);
    return 0;
}
