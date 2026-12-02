; ModuleID = 'C:\dev\omniscript\omniscript\docs\examples\interrupts\i2_naked_ir.os'
source_filename = "C:\\dev\\omniscript\\omniscript\\docs\\examples\\interrupts\\i2_naked_ir.os"
target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-windows-gnu"

@a = internal global i64 ptrtoint (ptr @"stub()" to i64)

; Function Attrs: optsize
define i32 @__top_level__() #0 {
entry:
  ret i32 0
}

; Function Attrs: naked
define void @"stub()"() #1 {
entry:
  call void asm sideeffect inteldialect "iretq", "~{memory}"()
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
attributes #1 = { naked }

!llvm.module.flags = !{!0, !1, !2, !3}

!0 = !{i32 2, !"source.file", !"C:\\dev\\omniscript\\omniscript\\docs\\examples\\interrupts\\i2_naked_ir.os"}
!1 = !{i32 2, !"language.standard", !"latest"}
!2 = !{i32 2, !"compile.mode", !"aot"}
!3 = !{i32 2, !"safety.level", i32 0}
