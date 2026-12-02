// EXPECT: error: An asm block needs a code: "..."; entry
function f(v: int) => void { asm { in dx: v; }; }
