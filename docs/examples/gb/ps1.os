// ps1.os  PlayStation 1 core for OmniScript. This is the file a front end imports or includes.
// It has no main(); run ps1_test.os for the self test.
// Include order matters (no hoisting).
module Console = import "standard/1/Console.os";
module Str = import "standard/1/String.os";
module IO = import "standard/1/IO.os";

include "ps1/ps1_mem.os";        // constants, memory, CPU state, helpers
include "ps1/ps1_irq.os";        // irqRaise
include "ps1/ps1_gpu.os";        // dotDiv, gp0Write, gp1Write
include "ps1/ps1_timers.os";     // needs dotDiv
include "ps1/ps1_spu.os";
include "ps1/ps1_pad.os";
include "ps1/ps1_cdrom.os";
include "ps1/ps1_dma.os";        // needs gpu, spu, cdrom
include "ps1/ps1_gte.os";
include "ps1/ps1_bus.os";        // needs every device; declares KSEGM and CACHE_CTL
include "ps1/ps1_cpu.os";        // needs bus and gte
include "ps1/ps1_loader.os";
include "ps1/ps1_main.os";
