# Omniscript: how to run tools/tools\scripts

Run everything from the repo root (`C:\dev\omniscript\omniscript`) in PowerShell.

## 1. Run a normal script

```powershell
.\bin\Release-windows-x86_64\Osengine.exe examples/programs/gb/emu.os
```

The path is the compiler binary, then the script. A debug build (`make config=debug`) puts the binary in a Debug folder instead of `Release-windows-x86_64`, so adjust the path.

## 2. Optional: set shortcuts for the session

These are just shortcuts, typed once per PowerShell window.

```powershell
$os  = ".\bin\Release-windows-x86_64\Osengine.exe"
$dir = "examples\systems\mini_os"

& $os examples/programs/gb/emu.os        # same as step 1
```

## 3. Build a UEFI app (the mini OS)

A UEFI app is compiled to an object, linked, and booted in QEMU, instead of being run directly.

```powershell
# a) Compile to an object file
& $os --target windows --entry efi_main --emit-object -O 0 -o "$dir\hello_os.obj" "$dir\hello_os.os"

# b) Check symbols. efi_main should be plain, with no U ___chkstk_ms / __chkstk
llvm-nm "$dir\hello_os.obj"

# c) Link as a UEFI app (no output means success)
lld-link /subsystem:efi_application /entry:efi_main /nodefaultlib "/out:$dir\BOOTX64.EFI" "$dir\hello_os.obj"

# d) Put it where UEFI looks for the default boot file
New-Item -ItemType Directory -Force "$dir\esp\EFI\BOOT" | Out-Null
Copy-Item "$dir\BOOTX64.EFI" "$dir\esp\EFI\BOOT\" -Force

# e) Boot it in QEMU
& "C:\Program Files\qemu\qemu-system-x86_64.exe" `
  -drive "if=pflash,format=raw,readonly=on,file=C:\Program Files\qemu\share\edk2-x86_64-code.fd" `
  -drive "format=raw,file=fat:rw:$dir\esp" -net none -m 128
```

To build another UEFI script, change `hello_os` in steps a, c and d to your file name. Keep `--entry efi_main` as long as your entry function is called `efi_main`.

## 4. Using QEMU

- Click inside the QEMU window to type. Press **Ctrl+Alt+G** to release the mouse.
- All output appears in the QEMU window, not in PowerShell.
- Close the window to stop it.
- If you land at a `Shell>` prompt instead of your program, type `fs0:` and then `EFI\BOOT\BOOTX64.EFI`.

## 5. Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `U ___chkstk_ms` in `llvm-nm`, or link error `undefined symbol: ___chkstk_ms` | Compiler built without the `no-stack-arg-probe` patch in `LLVMAOTBackend.cpp`. Rebuild the compiler. |
| `lld-link` prints nothing | That is success. Check with `Test-Path "$dir\BOOTX64.EFI"`. |
| `$dir` is blank and paths look like `\hello_os.obj` | Set it again: `$dir = "examples\systems\mini_os"`. |
| `qemu` is not recognized | The program is `qemu-system-x86_64`. Use the full path shown above if it is not on PATH. |
| Popup about a missing DLL (e.g. `libnfs-14.dll`) | Broken QEMU install. Reinstall it. |
| Black screen, hang or reboot loop | App crashed. Usually a wrong struct offset in the UEFI structs. |
