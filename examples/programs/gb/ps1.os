// ps1.os  PlayStation 1 core, imported by emu.os as `module PS1 = import "ps1.os";` (public API at the end of ps1/ps1_main.os). `include` is a textual paste with no hoisting, so this order is the dependency order:
// gpu before timers (dotDiv) and dma (gp0Write); spu / pad / cdrom before dma and bus; gte before cpu; bus last before cpu.
module Console = import "standard/1/Console.os";
module Str = import "standard/1/String.os";
module IO = import "standard/1/IO.os";           // IO.File: BIOS / EXE reads (ps1_loader) and CD images (ps1_cdrom)

include "ps1/ps1_mem.os";
include "ps1/ps1_irq.os";
include "ps1/ps1_gpu.os";
include "ps1/ps1_timers.os";
include "ps1/ps1_spu.os";
include "ps1/ps1_pad.os";
include "ps1/ps1_cdrom.os";
include "ps1/ps1_mdec.os";
include "ps1/ps1_dma.os";
include "ps1/ps1_gte.os";
include "ps1/ps1_bus.os";
include "ps1/ps1_cpu.os";
include "ps1/ps1_loader.os";
include "ps1/ps1_main.os";
include "ps1/ps1_state.os";

// File types this core opens (";" separated, lower case). The front end finds games with this list (emu/cores.os).
function ps1Extensions() => char* { return ".psexe;.psx;.exe;.bin;.iso"; }
