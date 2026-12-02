// Check with:  & $Os --emit-ir -O 2 v1_volatile_ir.os
// Expect: `store volatile` / `load volatile` for x and g, and the repeated x stores NOT merged.
volatile let g: u32 = 0;

function poke(n: u32) => u32 {
    volatile let x: u32 = 1;
    x = x + n;
    x = x + n;          // optimizer must keep both stores and both loads
    g = g + 1;
    return x;
}

let r: u32 = poke(2);
