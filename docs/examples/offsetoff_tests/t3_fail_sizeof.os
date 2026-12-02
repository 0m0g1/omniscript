// EXPECT: compile error "static_assert failed" (no message form)
struct P { a: u8; b: u64; c: u8; }
static_assert(sizeof(P) == 16);
