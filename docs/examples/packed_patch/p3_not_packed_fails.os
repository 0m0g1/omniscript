// EXPECT: compile error "static_assert failed": without `packed` the size is 24, not 10
struct P { a: u8; b: u64; c: u8; }
static_assert(sizeof(P) == 10, "P should be 10 bytes");
