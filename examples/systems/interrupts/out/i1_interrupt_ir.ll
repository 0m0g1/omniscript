; ModuleID = 'C:\dev\omniscript\omniscript\docs\examples\interrupts\i1_interrupt_ir.os'
source_filename = "C:\\dev\\omniscript\\omniscript\\docs\\examples\\interrupts\\i1_interrupt_ir.os"
target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-windows-gnu"

@a = internal global i64 ptrtoint (ptr @"timer_isr(Void*)" to i64)
@b = internal global i64 ptrtoint (ptr @"pf_isr(Void*,UInt64)" to i64)

; Function Attrs: optsize
define i32 @__top_level__() #0 {
entry:
  ret i32 0
}

; Function Attrs: noredzone
define x86_intrcc void @"timer_isr(Void*)"(ptr byval({ i64, i64, i64, i64, i64 }) %frame) #1 {
entry:
  %frame.addr = alloca ptr, align 8
  store ptr %frame, ptr %frame.addr, align 8
  call void asm sideeffect inteldialect "nop", "~{memory}"()
  ret void
}

; Function Attrs: noredzone
define x86_intrcc void @"pf_isr(Void*,UInt64)"(ptr byval({ i64, i64, i64, i64, i64 }) %frame, i64 %code) #1 {
entry:
  %code.addr = alloca i64, align 8
  %frame.addr = alloca ptr, align 8
  store ptr %frame, ptr %frame.addr, align 8
  store i64 %code, ptr %code.addr, align 8
  call void asm sideeffect inteldialect "nop", "~{memory}"()
  ret void
}

define i32 @main() {
entry:
  %0 = call i32 @_setmode(i32 0, i32 32768)
  %1 = call i32 @_setmode(i32 1, i32 32768)
  %2 = call i32 @_setmode(i32 2, i32 32768)
  %3 = call i32 @__top_level__()
  ret i32 %3
}

declare i32 @_setmode(i32, i32)

attributes #0 = { optsize }
attributes #1 = { noredzone }

!llvm.module.flags = !{!0, !1, !2, !3}

!0 = !{i32 2, !"source.file", !"C:\\dev\\omniscript\\omniscript\\docs\\examples\\interrupts\\i1_interrupt_ir.os"}
!1 = !{i32 2, !"language.standard", !"latest"}
!2 = !{i32 2, !"compile.mode", !"aot"}
!3 = !{i32 2, !"safety.level", i32 0}
