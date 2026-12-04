// k_neg_align.os - MUST FAIL to compile: align(3) is not a power of two (guide 12e says syntax error).
// .\bin\Release-windows-x86_64\Osengine.exe --target uefi --dry docs\examples\probes\k_neg_align.os
let BAD: u8[16] align(3);
function efi_main(image: void*, systab: void*) => u64 {
    BAD[0] = 1 as u8;
    return 0;
}
