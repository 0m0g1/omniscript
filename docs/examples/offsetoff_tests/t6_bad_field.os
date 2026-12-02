// EXPECT: compile error for unknown field (not a crash)
struct P { a: u8; b: u64; }
let o: int = offsetof(P, nope);
