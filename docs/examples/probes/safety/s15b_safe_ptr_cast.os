// PROBE: pointer casts are an error inside safe
// ASKS: ptr->ptr and int->ptr casts error in safe
// EXPECT-ERR: is not allowed inside `safe`
let x: int = 5;
function main() => int {
    safe {
        let p: int* = &x;
        let c: char* = p as char*;
        let q: int* = 4096 as int*;
    }
    return 0;
}
