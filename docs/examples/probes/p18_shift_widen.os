// Shift widening: narrow operands must not lose bits shifted out of their own width.
// Run: os docsxamples\syntax_probe\p18_shift_widen.os   Expected: seven PASS lines.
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

// 1. context type u32 widens a u8 left operand
let b: u8 = 0xAB;
let c: u32 = b << 24;
let want1: i64 = 2868903936;                                // 0xAB000000
check("u8 << 24 into u32", c as i64, want1);

// 2. RGBA from bytes, no manual i64 casts
let r: u8 = 0x12;
let g: u8 = 0x34;
let bl: u8 = 0x56;
let a: u8 = 0xFF;
let rgba: u32 = (a << 24) | (r << 16) | (g << 8) | bl;
let want2: i64 = 4279383126;                                // 0xFF123456
check("rgba pack", rgba as i64, want2);

// 3. no context type: a u16 is promoted to int, like C
let w: u16 = 0xBEEF;
let x = w << 16;
let want3: i64 = 3203334144;                                // 0xBEEF0000
check("u16 << 16 untyped", (x as u32) as i64, want3);

// 4. context type u64 widens a u8
let big: u8 = 200;
let y: u64 = big << 32;
let want4: i64 = 858993459200;
check("u8 << 32 into u64", y as i64, want4);

// 5. regression: u32 stays u32 and still wraps
let z: u32 = 0xFFFFFFFF;
let t: u32 = z << 4;
let want5: i64 = 4294967280;                                // 0xFFFFFFF0
check("u32 wraps", t as i64, want5);

// 6. regression: logical right shift on unsigned
let h: u32 = 0x80000000;
let s: u32 = h >> 31;
check("u32 >> 31", s as i64, 1);

// 7. regression: literal shift
let lit: int = 1 << 7;
check("1 << 7", lit as i64, 128);
