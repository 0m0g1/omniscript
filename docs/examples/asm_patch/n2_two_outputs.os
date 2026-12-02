// EXPECT: error: asm supports at most one output in this version
function f() => void { asm("nop" : "={al}"(u8), "={bl}"(u8)); }
