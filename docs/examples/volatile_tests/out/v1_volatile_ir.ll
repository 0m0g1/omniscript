; ModuleID = 'C:\dev\omniscript\omniscript\docs\examples\volatile_tests\v1_volatile_ir.os'
source_filename = "C:\\dev\\omniscript\\omniscript\\docs\\examples\\volatile_tests\\v1_volatile_ir.os"
target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-windows-gnu"

@g = internal global i32 0

; Function Attrs: nofree norecurse nosync nounwind memory(readwrite, argmem: none, target_mem: none)
define noundef i32 @__top_level__() local_unnamed_addr #0 {
entry:
  %x.i = alloca i32, align 4
  call void @llvm.lifetime.start.p0(ptr nonnull %x.i)
  store volatile i32 1, ptr %x.i, align 4
  %x.i.0.x.i.0.x.i.0.x.0.x.0.x.0.x.val.i = load volatile i32, ptr %x.i, align 4
  %addtmp.i = add i32 %x.i.0.x.i.0.x.i.0.x.0.x.0.x.0.x.val.i, 2
  store volatile i32 %addtmp.i, ptr %x.i, align 4
  %x.i.0.x.i.0.x.i.0.x.0.x.0.x.0.x.val1.i = load volatile i32, ptr %x.i, align 4
  %addtmp3.i = add i32 %x.i.0.x.i.0.x.i.0.x.0.x.0.x.0.x.val1.i, 2
  store volatile i32 %addtmp3.i, ptr %x.i, align 4
  %g.val.i = load volatile i32, ptr @g, align 4
  %addtmp4.i = add i32 %g.val.i, 1
  store volatile i32 %addtmp4.i, ptr @g, align 4
  %x.i.0.x.i.0.x.i.0.x.0.x.0.x.0.x.val5.i = load volatile i32, ptr %x.i, align 4
  call void @llvm.lifetime.end.p0(ptr nonnull %x.i)
  ret i32 0
}

; Function Attrs: nofree norecurse nosync nounwind memory(readwrite, argmem: none, target_mem: none)
define i32 @"poke(UInt32)"(i32 %n) local_unnamed_addr #0 {
entry:
  %x = alloca i32, align 4
  store volatile i32 1, ptr %x, align 4
  %x.0.x.0.x.0.x.0.x.val = load volatile i32, ptr %x, align 4
  %addtmp = add i32 %x.0.x.0.x.0.x.0.x.val, %n
  store volatile i32 %addtmp, ptr %x, align 4
  %x.0.x.0.x.0.x.0.x.val1 = load volatile i32, ptr %x, align 4
  %addtmp3 = add i32 %x.0.x.0.x.0.x.0.x.val1, %n
  store volatile i32 %addtmp3, ptr %x, align 4
  %g.val = load volatile i32, ptr @g, align 4
  %addtmp4 = add i32 %g.val, 1
  store volatile i32 %addtmp4, ptr @g, align 4
  %x.0.x.0.x.0.x.0.x.val5 = load volatile i32, ptr %x, align 4
  ret i32 %x.0.x.0.x.0.x.0.x.val5
}

define noundef i32 @main() local_unnamed_addr {
entry:
  %x.i.i = alloca i32, align 4
  %0 = tail call i32 @_setmode(i32 0, i32 32768)
  %1 = tail call i32 @_setmode(i32 1, i32 32768)
  %2 = tail call i32 @_setmode(i32 2, i32 32768)
  call void @llvm.lifetime.start.p0(ptr nonnull %x.i.i)
  store volatile i32 1, ptr %x.i.i, align 4
  %x.i.i.0.x.i.i.0.x.i.i.0.x.i.0.x.i.0.x.0.x.0.x.0.x.val.i.i = load volatile i32, ptr %x.i.i, align 4
  %addtmp.i.i = add i32 %x.i.i.0.x.i.i.0.x.i.i.0.x.i.0.x.i.0.x.0.x.0.x.0.x.val.i.i, 2
  store volatile i32 %addtmp.i.i, ptr %x.i.i, align 4
  %x.i.i.0.x.i.i.0.x.i.i.0.x.i.0.x.i.0.x.0.x.0.x.0.x.val1.i.i = load volatile i32, ptr %x.i.i, align 4
  %addtmp3.i.i = add i32 %x.i.i.0.x.i.i.0.x.i.i.0.x.i.0.x.i.0.x.0.x.0.x.0.x.val1.i.i, 2
  store volatile i32 %addtmp3.i.i, ptr %x.i.i, align 4
  %g.val.i.i = load volatile i32, ptr @g, align 4
  %addtmp4.i.i = add i32 %g.val.i.i, 1
  store volatile i32 %addtmp4.i.i, ptr @g, align 4
  %x.i.i.0.x.i.i.0.x.i.i.0.x.i.0.x.i.0.x.0.x.0.x.0.x.val5.i.i = load volatile i32, ptr %x.i.i, align 4
  call void @llvm.lifetime.end.p0(ptr nonnull %x.i.i)
  ret i32 0
}

declare i32 @_setmode(i32, i32) local_unnamed_addr

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.start.p0(ptr captures(none)) #1

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.end.p0(ptr captures(none)) #1

attributes #0 = { nofree norecurse nosync nounwind memory(readwrite, argmem: none, target_mem: none) }
attributes #1 = { nocallback nofree nosync nounwind willreturn memory(argmem: readwrite) }

!llvm.module.flags = !{!0, !1, !2, !3}

!0 = !{i32 2, !"source.file", !"C:\\dev\\omniscript\\omniscript\\docs\\examples\\volatile_tests\\v1_volatile_ir.os"}
!1 = !{i32 2, !"language.standard", !"latest"}
!2 = !{i32 2, !"compile.mode", !"aot"}
!3 = !{i32 2, !"safety.level", i32 0}
