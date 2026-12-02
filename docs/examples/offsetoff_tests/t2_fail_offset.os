// EXPECT: compile error "static_assert failed" with message "b must be at offset 9" and a span
struct P { a: u8; b: u64; c: u8; }
static_assert(offsetof(P, b) == 9, "b must be at offset 9");
