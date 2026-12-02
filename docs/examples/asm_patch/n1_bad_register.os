// EXPECT: semantic error: unknown register 'zzz' in asm constraint (not an LLVM abort)
function f(v: int) => void { asm("nop" : : "{zzz}"(v)); }
