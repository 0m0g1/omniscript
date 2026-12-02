// EXPECT: compiles and runs; prints the offsets below
module Console = import "standard/1/Console.os";

packed struct Idtr { limit: u16; base: u64; }
struct Padded { limit: u16; base: u64; }
packed struct P { a: u8; b: u64; c: u8; }

static_assert(sizeof(Idtr) == 10, "Idtr must be 10 bytes");
static_assert(offsetof(Idtr, base) == 2, "base follows limit directly");
static_assert(sizeof(Padded) == 16, "plain struct still pads");
static_assert(offsetof(P, b) == 1);
static_assert(offsetof(P, c) == 9);
static_assert(sizeof(P) == 10);

function main() => int {
    Console.println(`Idtr=${sizeof(Idtr)} Padded=${sizeof(Padded)} P.c=${offsetof(P, c)}`);   // 10 16 9
    return 0;
}
