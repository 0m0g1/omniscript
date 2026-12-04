// mem.os - bump allocator over one block of firmware pages (main.os allocates the block and calls memInit).
// HOW TO EXPAND: memFree for the last allocation (stack discipline), a free-list, per-app arenas.

let MEM_BASE: u64 = 0;
let MEM_SIZE: u64 = 0;
let MEM_USED: u64 = 0;

function memInit(base: u64, size: u64) => void {
    MEM_BASE = base;
    MEM_SIZE = size;
    MEM_USED = 0;
}

// Returns the address of `bytes` zero-not-guaranteed bytes (16-aligned), or 0 when the pool is full.
function memAlloc(bytes: int) => u64 {
    let sz: u64 = (((bytes + 15) / 16) * 16) as u64;
    if (MEM_USED + sz > MEM_SIZE) {
        return 0;
    }
    let a: u64 = MEM_BASE + MEM_USED;
    MEM_USED = MEM_USED + sz;
    return a;
}

function memReset() => void {
    MEM_USED = 0;
}

function memUsedKB() => int {
    return (MEM_USED / 1024) as int;
}

function memTotalKB() => int {
    return (MEM_SIZE / 1024) as int;
}
