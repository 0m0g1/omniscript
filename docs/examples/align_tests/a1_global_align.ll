; ModuleID = 'docs/examples/align_tests/a1_global_align.os'
source_filename = "docs/examples/align_tests/a1_global_align.os"
target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-windows-gnu"

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(none)
define noundef i32 @__top_level__() local_unnamed_addr #0 {
entry:
  ret i32 0
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(none)
define noundef i32 @"touch()"() local_unnamed_addr #0 {
entry:
  ret i32 7
}

define noundef i32 @main() local_unnamed_addr {
entry:
  %0 = tail call i32 @_setmode(i32 0, i32 32768)
  %1 = tail call i32 @_setmode(i32 1, i32 32768)
  %2 = tail call i32 @_setmode(i32 2, i32 32768)
  ret i32 0
}

declare i32 @_setmode(i32, i32) local_unnamed_addr

attributes #0 = { mustprogress nofree norecurse nosync nounwind willreturn memory(none) }

!llvm.module.flags = !{!0, !1, !2, !3}

!0 = !{i32 2, !"source.file", !"docs/examples/align_tests/a1_global_align.os"}
!1 = !{i32 2, !"language.standard", !"latest"}
!2 = !{i32 2, !"compile.mode", !"aot"}
!3 = !{i32 2, !"safety.level", i32 0}
