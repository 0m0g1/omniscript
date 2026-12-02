; ModuleID = 'C:\dev\omniscript\omniscript\docs\examples\align_tests\a1_global_align.os'
source_filename = "C:\\dev\\omniscript\\omniscript\\docs\\examples\\align_tests\\a1_global_align.os"
target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-windows-gnu"

@PAGE = internal global [4096 x i8] zeroinitializer, align 4096
@r = internal global i32 0

; Function Attrs: optsize
define i32 @__top_level__() #0 {
entry:
  %0 = call i32 @"touch()"()
  store i32 %0, ptr @r, align 4
  ret i32 0
}

define i32 @"touch()"() {
entry:
  store i8 7, ptr @PAGE, align 1
  %load.index = load i8, ptr @PAGE, align 1
  %int.cast = zext i8 %load.index to i32
  ret i32 %int.cast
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

!llvm.module.flags = !{!0, !1, !2, !3}

!0 = !{i32 2, !"source.file", !"C:\\dev\\omniscript\\omniscript\\docs\\examples\\align_tests\\a1_global_align.os"}
!1 = !{i32 2, !"language.standard", !"latest"}
!2 = !{i32 2, !"compile.mode", !"aot"}
!3 = !{i32 2, !"safety.level", i32 0}
