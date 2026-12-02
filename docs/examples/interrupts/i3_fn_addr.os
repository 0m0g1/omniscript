// EXPECT: compiles; a plain function's address becomes ptrtoint (needed to fill IDT entries).
function handler() => void {
    asm("nop");
}
let a: u64 = handler as u64;
