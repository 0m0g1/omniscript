// EXPECT: IR has a function with the "naked" attribute and only the asm in its body.
naked function stub() {
    asm("iretq");
}
let a: u64 = stub as u64;
