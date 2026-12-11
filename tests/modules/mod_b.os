let M32: int = 2;
let BUF: u8[4096];

function bump() => void { M32 = M32 + 10; M32 = M32 + 100; }
function read() => int { return M32; }
function viaPointer() => int { let p: int* = &M32; return p[0]; }
function fill(v: int) => void { for (let i: int = 0; i < 4096; i = i + 1) { BUF[i] = v as u8; } }
function first() => int { return BUF[0]; }
function shadow() => int { let M32: int = 7; M32 = M32 + 1; return M32; }
