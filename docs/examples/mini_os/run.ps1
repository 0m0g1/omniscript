# 1. Compile to an object file
& $os --target windows --entry efi_main --emit-object -O 0 -o "$dir\hello_os.obj" "$dir\hello_os.os"

# 2. Check there is no U ___chkstk_ms / __chkstk and efi_main is plain
llvm-nm "$dir\hello_os.obj"

# 3. Link as a UEFI app (silent = success)
lld-link /subsystem:efi_application /entry:efi_main /nodefaultlib "/out:$dir\BOOTX64.EFI" "$dir\hello_os.obj"

# 4. Put it where UEFI looks for a default boot file
New-Item -ItemType Directory -Force "$dir\esp\EFI\BOOT" | Out-Null
Copy-Item "$dir\BOOTX64.EFI" "$dir\esp\EFI\BOOT\" -Force

# 5. Boot it in QEMU
& "C:\Program Files\qemu\qemu-system-x86_64.exe" `
  -drive "if=pflash,format=raw,readonly=on,file=C:\Program Files\qemu\share\edk2-x86_64-code.fd" `
  -drive "format=raw,file=fat:rw:$dir\esp" -net none -m 128