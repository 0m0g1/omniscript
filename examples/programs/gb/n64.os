// n64.os  Nintendo 64 core for Omni Emu, imported by emu.os (or n64_run.os) as `module N64 = import "n64.os";`
// Public API is at the end of n64/n64_main.os.  `include` is a textual paste with no hoisting, so this order is the dependency order:
//   mem (ALL global state + helpers) -> mi (interrupts) -> tlb -> cp1 -> rdp -> gfx_hle -> audio_hle -> rsp (HLE task runner)
//   -> vi -> ai -> save -> pi -> si_pif -> bus (memory map, calls all of the above) -> cpu (VR4300) -> loader -> main
//
// WORKFLOW: every unfinished feature calls n64Todo("what is missing, in which file"). That sets N64_HALT, prints
//   "n64 STOP at PC=... : <what>" once, and the frame loop stops. Run, read the message, implement that block, run again.
//   n64Note(id, "...") is the same but only prints once and keeps running (used for things that can be ignored for now, e.g. audio).
//
// RSP is emulated at HIGH level (HLE): the CPU starts an RSP task, n64/n64_rsp.os reads the OSTask from DMEM 0xFC0 and runs
// n64/n64_gfx_hle.os (display lists -> RDP) or n64/n64_audio_hle.os (audio list -> PCM) directly. No RSP microcode is executed.
module Console = import "standard/1/Console.os";
module Str = import "standard/1/String.os";
module IO = import "standard/1/IO.os";

include "n64/n64_mem.os";
include "n64/n64_mi.os";
include "n64/n64_tlb.os";
include "n64/n64_cp1.os";
include "n64/n64_rdp.os";
include "n64/n64_gfx_hle.os";
include "n64/n64_audio_hle.os";
include "n64/n64_rsp.os";
include "n64/n64_vi.os";
include "n64/n64_ai.os";
include "n64/n64_save.os";
include "n64/n64_pi.os";
include "n64/n64_si_pif.os";
include "n64/n64_bus.os";
include "n64/n64_cpu.os";
include "n64/n64_loader.os";
include "n64/n64_state.os";
include "n64/n64_main.os";

// File types this core opens (";" separated, lower case). The front end finds games with this list (emu/cores.os).
function n64Extensions() => char* { return ".z64;.n64;.v64"; }
