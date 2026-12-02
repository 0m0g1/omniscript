// EXPECT: IR has a function with cc "x86_intrcc" (both ISRs), taking the frame byval.
// Never call an interrupt function directly; taking its address is what forces it to be generated.
interrupt function timer_isr(frame: void*) {
    asm("nop");
}
interrupt function pf_isr(frame: void*, code: u64) {
    asm("nop");
}
let a: u64 = timer_isr as u64;
let b: u64 = pf_isr as u64;
