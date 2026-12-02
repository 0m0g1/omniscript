// EXPECT: compile error about "not a compile-time constant"
let n: int = 8;
static_assert(n == 8, "n is a runtime variable");
