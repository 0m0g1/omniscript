// EXPECT: compiles (do NOT run: port I/O and cr3 are privileged). Check IR with --emit-ir:
//   call i8 asm sideeffect inteldialect "in al, dx", "={al},{dx},~{memory}"(i16 ...)
//   call void asm sideeffect inteldialect "out dx, al", "{al},{dx},~{memory}"(i8 ..., i16 ...)
function outb(port: u16, val: u8) => void {
    asm("out dx, al" : : "{al}"(val), "{dx}"(port));
}
function inb(port: u16) => u8 {
    return asm("in al, dx" : "={al}"(u8) : "{dx}"(port));
}
function read_cr3() => u64 {
    return asm("mov $0, cr3" : "=r"(u64));
}
function outb_block(port: u16, val: u8) => void {
    asm { code: "out dx, al"; in al: val; in dx: port; clobber memory; };
}
