// k_neg_packed_generic.os - MUST FAIL to compile: packed generic structs are unsupported (guide 12e).
// A clear error message = PASS. Compiling silently = report it.
// .\bin\Release-windows-x86_64\Osengine.exe --target uefi --dry examples\systems\mini_os\tests\k_neg_packed_generic.os
packed struct Box<T> {
    tag: u8;
    v: T;
}
function efi_main(image: void*, systab: void*) => u64 {
    let b: Box<u64>;
    b.v = 1;
    return 0;
}
