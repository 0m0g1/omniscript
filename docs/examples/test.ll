; ModuleID = 'docs\examples\test.os'
source_filename = "docs\\examples\\test.os"
target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-windows-gnu"

%Str.String = type { ptr, i64, i64, ptr }

$__omni_err_flag = comdat any

@Console.colorSet = internal unnamed_addr global i1 false
@Console.useColor = internal unnamed_addr global i1 true
@__omni_err_flag = linkonce_odr local_unnamed_addr global i8 0, comdat
@utf8str.4 = private unnamed_addr constant [3 x i8] c"%g\00", align 1
@utf8str.5 = private unnamed_addr constant [5 x i8] c"true\00", align 1
@utf8str.6 = private unnamed_addr constant [6 x i8] c"false\00", align 1
@utf8str.7 = private unnamed_addr constant [17 x i8] c"\1B[36m[info]\1B[0m \00", align 1
@utf8str.8 = private unnamed_addr constant [8 x i8] c"[info] \00", align 1
@utf8str.10 = private unnamed_addr constant [17 x i8] c"\1B[33m[warn]\1B[0m \00", align 1
@utf8str.11 = private unnamed_addr constant [8 x i8] c"[warn] \00", align 1
@utf8str.13 = private unnamed_addr constant [18 x i8] c"\1B[31m[error]\1B[0m \00", align 1
@utf8str.14 = private unnamed_addr constant [9 x i8] c"[error] \00", align 1
@utf8str.16 = private unnamed_addr constant [8 x i8] c"\1B[2J\1B[H\00", align 1
@utf8str.17 = private unnamed_addr constant [1 x i8] zeroinitializer, align 1
@utf8str.18 = private unnamed_addr constant [5 x i8] c"%lld\00", align 1
@uncaught.msg.20 = private unnamed_addr constant [59 x i8] c"error: uncaught exception (a throw had no matching catch)\0A\00", align 1

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(none)
define noundef i32 @__top_level__() local_unnamed_addr #0 {
entry:
  ret i32 0
}

; Function Attrs: mustprogress nofree nounwind willreturn allockind("alloc,uninitialized") allocsize(0) memory(inaccessiblemem: readwrite, errnomem: write)
declare noalias noundef ptr @malloc(i64 noundef) local_unnamed_addr #1

; Function Attrs: mustprogress nounwind willreturn allockind("free") memory(argmem: readwrite, inaccessiblemem: readwrite)
declare void @free(ptr allocptr noundef captures(none)) local_unnamed_addr #2

; Function Attrs: mustprogress nounwind willreturn allockind("realloc") allocsize(1) memory(argmem: readwrite, inaccessiblemem: readwrite, errnomem: write)
declare noalias noundef ptr @realloc(ptr allocptr captures(none), i64 noundef) local_unnamed_addr #3

; Function Attrs: mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: read)
declare i32 @memcmp(ptr captures(none), ptr captures(none), i64) local_unnamed_addr #4

; Function Attrs: mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: read)
declare i64 @strlen(ptr captures(none)) local_unnamed_addr #4

; Function Attrs: mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: read)
declare i32 @strcmp(ptr captures(none), ptr captures(none)) local_unnamed_addr #4

; Function Attrs: mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: read)
declare ptr @strstr(ptr, ptr captures(none)) local_unnamed_addr #4

; Function Attrs: mustprogress nocallback nofree nounwind willreturn
declare i64 @strtoll(ptr readonly, ptr captures(none), i32) local_unnamed_addr #5

; Function Attrs: nofree nounwind
declare noundef i32 @snprintf(ptr noalias noundef writeonly captures(none), i64 noundef, ptr noundef readonly captures(none), ...) local_unnamed_addr #6

declare i32 @toupper(i32) local_unnamed_addr

declare i32 @tolower(i32) local_unnamed_addr

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(none)
define i1 @"Str.isSpaceChar(Int32)"(i32 %c) local_unnamed_addr #0 {
entry:
  %eqtmp = icmp eq i32 %c, 32
  %0 = add i32 %c, -9
  %1 = icmp ult i32 %0, 2
  %lortmp9 = or i1 %eqtmp, %1
  %eqtmp14 = icmp eq i32 %c, 13
  %lortmp16 = or i1 %eqtmp14, %lortmp9
  ret i1 %lortmp16
}

declare ptr @__acrt_iob_func(i32) local_unnamed_addr

define ptr @"C.stdin()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 0)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  %common.ret.op = phi ptr [ null, %err.propagate ], [ %0, %entry ]
  ret ptr %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define ptr @"C.stdout()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  %common.ret.op = phi ptr [ null, %err.propagate ], [ %0, %entry ]
  ret ptr %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define ptr @"C.stderr()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 2)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  %common.ret.op = phi ptr [ null, %err.propagate ], [ %0, %entry ]
  ret ptr %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nofree nounwind
declare noundef i32 @fputs(ptr noundef readonly captures(none), ptr noundef captures(none)) local_unnamed_addr #6

; Function Attrs: nofree nounwind
declare noundef i32 @fgetc(ptr noundef captures(none)) local_unnamed_addr #6

; Function Attrs: nofree nounwind
declare noundef i32 @fflush(ptr noundef captures(none)) local_unnamed_addr #6

define void @"Sink.sinkWrite(Int32,Char*)"(i32 %level, ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %getmp = icmp sgt i32 %level, 1
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %getmp, label %then, label %else

then:                                             ; preds = %entry
  br i1 %err.raised.not.i, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont17, %else, %err.cont8, %err.cont4, %err.cont, %then
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont8, %err.cont17
  ret void

err.cont:                                         ; preds = %then
  %1 = tail call i32 @fflush(ptr %0)
  %err.flag1 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not = icmp eq i8 %err.flag1, 0
  br i1 %err.raised2.not, label %err.cont4, label %common.ret.sink.split

err.cont4:                                        ; preds = %err.cont
  %2 = tail call ptr @__acrt_iob_func(i32 2)
  %err.flag.i22 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i23 = icmp eq i8 %err.flag.i22, 0
  br i1 %err.raised.not.i23, label %err.cont8, label %common.ret.sink.split

err.cont8:                                        ; preds = %err.cont4
  %3 = tail call i32 @fputs(ptr %s, ptr %2)
  %err.flag9 = load i8, ptr @__omni_err_flag, align 1
  %err.raised10.not = icmp eq i8 %err.flag9, 0
  br i1 %err.raised10.not, label %common.ret, label %common.ret.sink.split

else:                                             ; preds = %entry
  br i1 %err.raised.not.i, label %err.cont17, label %common.ret.sink.split

err.cont17:                                       ; preds = %else
  %4 = tail call i32 @fputs(ptr %s, ptr %0)
  %err.flag18 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not = icmp eq i8 %err.flag18, 0
  br i1 %err.raised19.not, label %common.ret, label %common.ret.sink.split
}

define void @"Sink.sinkFlush()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont
  ret void

err.cont:                                         ; preds = %entry
  %1 = tail call i32 @fflush(ptr %0)
  %err.flag1 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not = icmp eq i8 %err.flag1, 0
  br i1 %err.raised2.not, label %common.ret, label %common.ret.sink.split
}

define noundef i32 @"Sink.sinkReadChar()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 0)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont
  %common.ret.op = phi i32 [ %1, %err.cont ], [ 0, %common.ret.sink.split ]
  ret i32 %common.ret.op

err.cont:                                         ; preds = %entry
  %1 = tail call i32 @fgetc(ptr %0)
  %err.flag1 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not = icmp eq i8 %err.flag1, 0
  br i1 %err.raised2.not, label %common.ret, label %common.ret.sink.split
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(write, argmem: none, inaccessiblemem: none, target_mem: none)
define void @"Console.setColor(Bool)"(i1 %on) local_unnamed_addr #7 {
entry:
  store i1 true, ptr @Console.colorSet, align 1
  store i1 %on, ptr @Console.useColor, align 1
  ret void
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read, argmem: none, inaccessiblemem: none, target_mem: none)
define i1 @"Console.wantColor()"() local_unnamed_addr #8 {
entry:
  %Console.colorSet.val = load i1, ptr @Console.colorSet, align 1
  %Console.useColor.val = load i1, ptr @Console.useColor, align 1
  %not.Console.colorSet.val = xor i1 %Console.colorSet.val, true
  %common.ret.op = select i1 %not.Console.colorSet.val, i1 true, i1 %Console.useColor.val
  ret i1 %common.ret.op
}

define ptr @"Console.out()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  %common.ret.op = phi ptr [ null, %err.propagate ], [ %0, %entry ]
  ret ptr %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define ptr @"Console.err()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 2)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  %common.ret.op = phi ptr [ null, %err.propagate ], [ %0, %entry ]
  ret ptr %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.print(Char*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont17.i, label %err.propagate

err.cont17.i:                                     ; preds = %entry
  %1 = tail call i32 @fputs(ptr readonly %s, ptr %0)
  %err.flag18.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i = icmp eq i8 %err.flag18.i, 0
  br i1 %err.raised19.not.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %err.cont17.i, %err.propagate
  ret void

err.propagate:                                    ; preds = %err.cont17.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.println(Char*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont17.i, label %common.ret.sink.split

err.cont17.i:                                     ; preds = %entry
  %1 = tail call i32 @fputs(ptr readonly %s, ptr %0)
  %err.flag18.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i = icmp eq i8 %err.flag18.i, 0
  br i1 %err.raised19.not.i, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %err.cont17.i8, %entry, %err.cont17.i
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont17.i8
  ret void

err.cont:                                         ; preds = %err.cont17.i
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6 = icmp eq i8 %err.flag.i.i5, 0
  br i1 %err.raised.not.i.i6, label %err.cont17.i8, label %common.ret.sink.split

err.cont17.i8:                                    ; preds = %err.cont
  %fputc = tail call i32 @fputc(i32 10, ptr %2)
  %err.flag18.i9 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10 = icmp eq i8 %err.flag18.i9, 0
  br i1 %err.raised19.not.i10, label %common.ret, label %common.ret.sink.split
}

define void @"Console.println(Int64)"(i64 %v) local_unnamed_addr {
entry:
  %tmp.i = alloca [32 x i8], align 1
  %s = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %s, i64 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %s, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %s, i8 0, i64 32, i1 false)
  call void @llvm.lifetime.start.p0(ptr nonnull %tmp.i)
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(32) %tmp.i, i8 0, i64 32, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp.i, i64 32, ptr nonnull @utf8str.18, i64 %v)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i.i, label %err.propagate

err.cont.i.i:                                     ; preds = %entry
  %1 = call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %tmp.i)
  %2 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %s, i64 %1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont.i.i.i, label %err.propagate

err.cont.i.i.i:                                   ; preds = %err.cont.i.i
  %.pre = load ptr, ptr %s, align 8
  br i1 %2, label %ifcont.i.i.i, label %err.cont.i

ifcont.i.i.i:                                     ; preds = %err.cont.i.i.i
  %3 = load i64, ptr %.fca.1.gep, align 8
  %ref.index.i.i.i = getelementptr i8, ptr %.pre, i64 %3
  call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i.i, ptr nonnull readonly align 1 %tmp.i, i64 %1, i1 false)
  %err.flag2.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i.i = icmp eq i8 %err.flag2.i.i.i, 0
  br i1 %err.raised3.not.i.i.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i.i", label %err.propagate

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i.i": ; preds = %ifcont.i.i.i
  %4 = getelementptr i8, ptr %.pre, i64 %3
  %index.ptr.i.i.i = getelementptr i8, ptr %4, i64 %1
  store i8 0, ptr %index.ptr.i.i.i, align 1
  %err.flag2.pr.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i = icmp eq i8 %err.flag2.pr.i.i, 0
  br i1 %err.raised3.not.i.i, label %err.cont.i, label %err.propagate

common.ret.sink.split.sink.split:                 ; preds = %err.propagate, %err.propagate3, %then.i.i37
  %.pre.sink = phi ptr [ %6, %err.propagate ], [ %.pre, %then.i.i37 ], [ %.pre, %err.propagate3 ]
  tail call void @free(ptr nonnull %.pre.sink)
  br label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %common.ret.sink.split.sink.split, %err.propagate3, %err.propagate
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %err.cont4, %common.ret.sink.split, %then.i
  ret void

err.propagate:                                    ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i.i", %ifcont.i.i.i, %err.cont.i.i, %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %tmp.i)
  store i8 0, ptr @__omni_err_flag, align 1
  %5 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i = icmp ne ptr %5, null
  %6 = load ptr, ptr %s, align 8
  %netmp.not.i.i = icmp eq ptr %6, null
  %or.cond = select i1 %eqtmp.i.i, i1 true, i1 %netmp.not.i.i
  br i1 %or.cond, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont.i:                                       ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i.i", %err.cont.i.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %tmp.i)
  %eqtmp.i.i10 = icmp eq ptr %.pre, null
  %7 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %err.propagate3

err.cont17.i.i.i:                                 ; preds = %err.cont.i
  %spec.select.i.i = select i1 %eqtmp.i.i10, ptr @utf8str.17, ptr %.pre
  %8 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i.i, ptr %7)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont.i.i14, label %err.propagate3

err.cont.i.i14:                                   ; preds = %err.cont17.i.i.i
  %9 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i.i = icmp eq i8 %err.flag.i.i5.i.i, 0
  br i1 %err.raised.not.i.i6.i.i, label %err.cont17.i8.i.i, label %err.propagate3

err.cont17.i8.i.i:                                ; preds = %err.cont.i.i14
  %fputc.i.i = tail call i32 @fputc(i32 10, ptr %9)
  %err.flag18.i9.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i.i = icmp eq i8 %err.flag18.i9.i.i, 0
  br i1 %err.raised19.not.i10.i.i, label %err.cont4, label %err.propagate3

err.propagate3:                                   ; preds = %err.cont17.i8.i.i, %err.cont.i.i14, %err.cont17.i.i.i, %err.cont.i
  store i8 0, ptr @__omni_err_flag, align 1
  %10 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i15 = icmp ne ptr %10, null
  %brmerge = select i1 %eqtmp.i.i15, i1 true, i1 %eqtmp.i.i10
  br i1 %brmerge, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont4:                                        ; preds = %err.cont17.i8.i.i
  %11 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i = icmp ne ptr %11, null
  %brmerge64 = select i1 %eqtmp.i, i1 true, i1 %eqtmp.i.i10
  br i1 %brmerge64, label %common.ret, label %then.i

then.i:                                           ; preds = %err.cont4
  tail call void @free(ptr nonnull %.pre)
  %err.flag.i27 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i28 = icmp eq i8 %err.flag.i27, 0
  br i1 %err.raised.not.i28, label %common.ret, label %then.i.i37

then.i.i37:                                       ; preds = %then.i
  store i8 0, ptr @__omni_err_flag, align 1
  br label %common.ret.sink.split.sink.split
}

define void @"Console.println(Double)"(double %v) local_unnamed_addr {
entry:
  %b = alloca [64 x i8], align 1
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(64) %b, i8 0, i64 64, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %b, i64 64, ptr nonnull @utf8str.4, double %v)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %err.cont17.i.i, %err.cont.i, %err.cont17.i8.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont17.i8.i
  ret void

err.cont:                                         ; preds = %entry
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %common.ret.sink.split

err.cont17.i.i:                                   ; preds = %err.cont
  %2 = call i32 @fputs(ptr nonnull readonly %b, ptr %1)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont.i, label %common.ret.sink.split

err.cont.i:                                       ; preds = %err.cont17.i.i
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i = icmp eq i8 %err.flag.i.i5.i, 0
  br i1 %err.raised.not.i.i6.i, label %err.cont17.i8.i, label %common.ret.sink.split

err.cont17.i8.i:                                  ; preds = %err.cont.i
  %fputc.i = tail call i32 @fputc(i32 10, ptr %3)
  %err.flag18.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i = icmp eq i8 %err.flag18.i9.i, 0
  br i1 %err.raised19.not.i10.i, label %common.ret, label %common.ret.sink.split
}

define void @"Console.println(Bool)"(i1 %v) local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %v, label %then, label %else

then:                                             ; preds = %entry
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %common.ret.sink.split

err.cont17.i.i:                                   ; preds = %then
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.5, i64 4, i64 1, ptr %0)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont.i, label %common.ret.sink.split

err.cont.i:                                       ; preds = %err.cont17.i.i
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i = icmp eq i8 %err.flag.i.i5.i, 0
  br i1 %err.raised.not.i.i6.i, label %err.cont17.i8.i, label %common.ret.sink.split

err.cont17.i8.i:                                  ; preds = %err.cont.i
  %fputc.i = tail call i32 @fputc(i32 10, ptr %2)
  %err.flag18.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i = icmp eq i8 %err.flag18.i9.i, 0
  br i1 %err.raised19.not.i10.i, label %common.ret, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %else, %err.cont17.i.i8, %err.cont.i11, %err.cont17.i8.i14, %then, %err.cont17.i.i, %err.cont.i, %err.cont17.i8.i
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont17.i8.i14, %err.cont17.i8.i
  ret void

else:                                             ; preds = %entry
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i8, label %common.ret.sink.split

err.cont17.i.i8:                                  ; preds = %else
  %3 = tail call i64 @fwrite(ptr nonnull @utf8str.6, i64 5, i64 1, ptr %0)
  %err.flag18.i.i9 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i10 = icmp eq i8 %err.flag18.i.i9, 0
  br i1 %err.raised19.not.i.i10, label %err.cont.i11, label %common.ret.sink.split

err.cont.i11:                                     ; preds = %err.cont17.i.i8
  %4 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i12 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i13 = icmp eq i8 %err.flag.i.i5.i12, 0
  br i1 %err.raised.not.i.i6.i13, label %err.cont17.i8.i14, label %common.ret.sink.split

err.cont17.i8.i14:                                ; preds = %err.cont.i11
  %fputc.i15 = tail call i32 @fputc(i32 10, ptr %4)
  %err.flag18.i9.i16 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i17 = icmp eq i8 %err.flag18.i9.i16, 0
  br i1 %err.raised19.not.i10.i17, label %common.ret, label %common.ret.sink.split
}

define void @"Console.println(Str.String*)"(ptr nofree readonly captures(none) %v) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %v, align 8
  %eqtmp.i.i = icmp eq ptr %0, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.17, ptr %0
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %entry
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %err.propagate

err.cont17.i.i.i:                                 ; preds = %err.cont.i
  %2 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i.i, ptr %1)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont.i.i, label %err.propagate

err.cont.i.i:                                     ; preds = %err.cont17.i.i.i
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i.i = icmp eq i8 %err.flag.i.i5.i.i, 0
  br i1 %err.raised.not.i.i6.i.i, label %err.cont17.i8.i.i, label %err.propagate

err.cont17.i8.i.i:                                ; preds = %err.cont.i.i
  %fputc.i.i = tail call i32 @fputc(i32 10, ptr %3)
  %err.flag18.i9.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i.i = icmp eq i8 %err.flag18.i9.i.i, 0
  br i1 %err.raised19.not.i10.i.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %err.cont17.i8.i.i, %err.propagate
  ret void

err.propagate:                                    ; preds = %err.cont17.i8.i.i, %err.cont.i.i, %err.cont17.i.i.i, %err.cont.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.print(Int64)"(i64 %v) local_unnamed_addr {
entry:
  %tmp.i = alloca [32 x i8], align 1
  %s = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %s, i64 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %s, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %s, i8 0, i64 32, i1 false)
  call void @llvm.lifetime.start.p0(ptr nonnull %tmp.i)
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(32) %tmp.i, i8 0, i64 32, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp.i, i64 32, ptr nonnull @utf8str.18, i64 %v)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i.i, label %err.propagate

err.cont.i.i:                                     ; preds = %entry
  %1 = call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %tmp.i)
  %2 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %s, i64 %1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont.i.i.i, label %err.propagate

err.cont.i.i.i:                                   ; preds = %err.cont.i.i
  %.pre = load ptr, ptr %s, align 8
  br i1 %2, label %ifcont.i.i.i, label %err.cont.i

ifcont.i.i.i:                                     ; preds = %err.cont.i.i.i
  %3 = load i64, ptr %.fca.1.gep, align 8
  %ref.index.i.i.i = getelementptr i8, ptr %.pre, i64 %3
  call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i.i, ptr nonnull readonly align 1 %tmp.i, i64 %1, i1 false)
  %err.flag2.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i.i = icmp eq i8 %err.flag2.i.i.i, 0
  br i1 %err.raised3.not.i.i.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i.i", label %err.propagate

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i.i": ; preds = %ifcont.i.i.i
  %4 = getelementptr i8, ptr %.pre, i64 %3
  %index.ptr.i.i.i = getelementptr i8, ptr %4, i64 %1
  store i8 0, ptr %index.ptr.i.i.i, align 1
  %err.flag2.pr.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i = icmp eq i8 %err.flag2.pr.i.i, 0
  br i1 %err.raised3.not.i.i, label %err.cont.i, label %err.propagate

common.ret.sink.split.sink.split:                 ; preds = %err.propagate, %err.propagate3, %then.i.i36
  %.pre.sink = phi ptr [ %6, %err.propagate ], [ %.pre, %then.i.i36 ], [ %.pre, %err.propagate3 ]
  tail call void @free(ptr nonnull %.pre.sink)
  br label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %common.ret.sink.split.sink.split, %err.propagate3, %err.propagate
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %err.cont4, %common.ret.sink.split, %then.i
  ret void

err.propagate:                                    ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i.i", %ifcont.i.i.i, %err.cont.i.i, %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %tmp.i)
  store i8 0, ptr @__omni_err_flag, align 1
  %5 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i = icmp ne ptr %5, null
  %6 = load ptr, ptr %s, align 8
  %netmp.not.i.i = icmp eq ptr %6, null
  %or.cond = select i1 %eqtmp.i.i, i1 true, i1 %netmp.not.i.i
  br i1 %or.cond, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont.i:                                       ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i.i", %err.cont.i.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %tmp.i)
  %eqtmp.i.i10 = icmp eq ptr %.pre, null
  %7 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %err.propagate3

err.cont17.i.i.i:                                 ; preds = %err.cont.i
  %spec.select.i.i = select i1 %eqtmp.i.i10, ptr @utf8str.17, ptr %.pre
  %8 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i.i, ptr %7)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont4, label %err.propagate3

err.propagate3:                                   ; preds = %err.cont17.i.i.i, %err.cont.i
  store i8 0, ptr @__omni_err_flag, align 1
  %9 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i14 = icmp ne ptr %9, null
  %brmerge = select i1 %eqtmp.i.i14, i1 true, i1 %eqtmp.i.i10
  br i1 %brmerge, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont4:                                        ; preds = %err.cont17.i.i.i
  %10 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i = icmp ne ptr %10, null
  %brmerge63 = select i1 %eqtmp.i, i1 true, i1 %eqtmp.i.i10
  br i1 %brmerge63, label %common.ret, label %then.i

then.i:                                           ; preds = %err.cont4
  tail call void @free(ptr nonnull %.pre)
  %err.flag.i26 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i27 = icmp eq i8 %err.flag.i26, 0
  br i1 %err.raised.not.i27, label %common.ret, label %then.i.i36

then.i.i36:                                       ; preds = %then.i
  store i8 0, ptr @__omni_err_flag, align 1
  br label %common.ret.sink.split.sink.split
}

define void @"Console.print(Double)"(double %v) local_unnamed_addr {
entry:
  %b = alloca [64 x i8], align 1
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(64) %b, i8 0, i64 64, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %b, i64 64, ptr nonnull @utf8str.4, double %v)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %err.cont17.i.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont17.i.i
  ret void

err.cont:                                         ; preds = %entry
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %common.ret.sink.split

err.cont17.i.i:                                   ; preds = %err.cont
  %2 = call i32 @fputs(ptr nonnull readonly %b, ptr %1)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %common.ret, label %common.ret.sink.split
}

define void @"Console.print(Bool)"(i1 %v) local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %v, label %then, label %else

then:                                             ; preds = %entry
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %common.ret.sink.split

err.cont17.i.i:                                   ; preds = %then
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.5, i64 4, i64 1, ptr %0)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %common.ret, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %else, %err.cont17.i.i8, %then, %err.cont17.i.i
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont17.i.i8, %err.cont17.i.i
  ret void

else:                                             ; preds = %entry
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i8, label %common.ret.sink.split

err.cont17.i.i8:                                  ; preds = %else
  %2 = tail call i64 @fwrite(ptr nonnull @utf8str.6, i64 5, i64 1, ptr %0)
  %err.flag18.i.i9 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i10 = icmp eq i8 %err.flag18.i.i9, 0
  br i1 %err.raised19.not.i.i10, label %common.ret, label %common.ret.sink.split
}

define void @"Console.print(Str.String*)"(ptr nofree readonly captures(none) %v) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %v, align 8
  %eqtmp.i.i = icmp eq ptr %0, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.17, ptr %0
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %entry
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %err.propagate

err.cont17.i.i.i:                                 ; preds = %err.cont.i
  %2 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i.i, ptr %1)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %err.cont17.i.i.i, %err.propagate
  ret void

err.propagate:                                    ; preds = %err.cont17.i.i.i, %err.cont.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.print(Int32)"(i32 %v) local_unnamed_addr {
entry:
  %int.cast = sext i32 %v to i64
  tail call void @"Console.print(Int64)"(i64 %int.cast)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.print(UInt32)"(i32 %v) local_unnamed_addr {
entry:
  %int.cast = zext i32 %v to i64
  tail call void @"Console.print(Int64)"(i64 %int.cast)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.print(UInt64)"(i64 %v) local_unnamed_addr {
entry:
  tail call void @"Console.print(Int64)"(i64 %v)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.print(Float)"(float %v) local_unnamed_addr {
entry:
  %b.i = alloca [64 x i8], align 1
  %fpext = fpext float %v to double
  call void @llvm.lifetime.start.p0(ptr nonnull %b.i)
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(64) %b.i, i8 0, i64 64, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %b.i, i64 64, ptr nonnull @utf8str.4, double %fpext)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %entry
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %err.propagate

err.cont17.i.i.i:                                 ; preds = %err.cont.i
  %2 = call i32 @fputs(ptr nonnull readonly %b.i, ptr %1)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %"Console.print(Double).exit.thread", label %err.propagate

"Console.print(Double).exit.thread":              ; preds = %err.cont17.i.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %b.i)
  br label %common.ret

common.ret:                                       ; preds = %"Console.print(Double).exit.thread", %err.propagate
  ret void

err.propagate:                                    ; preds = %err.cont17.i.i.i, %err.cont.i, %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %b.i)
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.log(Int64)"(i64 %v) local_unnamed_addr {
entry:
  tail call void @"Console.println(Int64)"(i64 %v)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.log(Double)"(double %v) local_unnamed_addr {
entry:
  tail call void @"Console.println(Double)"(double %v)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.log(Bool)"(i1 %v) local_unnamed_addr {
entry:
  tail call void @"Console.println(Bool)"(i1 %v)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.log(Str.String*)"(ptr nofree readonly captures(none) %v) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %v, align 8
  %eqtmp.i.i.i = icmp eq ptr %0, null
  %spec.select.i.i.i = select i1 %eqtmp.i.i.i, ptr @utf8str.17, ptr %0
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont.i.i, label %err.propagate

err.cont.i.i:                                     ; preds = %entry
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i.i, label %err.cont17.i.i.i.i, label %err.propagate

err.cont17.i.i.i.i:                               ; preds = %err.cont.i.i
  %2 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i.i.i, ptr %1)
  %err.flag18.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i.i = icmp eq i8 %err.flag18.i.i.i.i, 0
  br i1 %err.raised19.not.i.i.i.i, label %err.cont.i.i.i, label %err.propagate

err.cont.i.i.i:                                   ; preds = %err.cont17.i.i.i.i
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i.i.i = icmp eq i8 %err.flag.i.i5.i.i.i, 0
  br i1 %err.raised.not.i.i6.i.i.i, label %err.cont17.i8.i.i.i, label %err.propagate

err.cont17.i8.i.i.i:                              ; preds = %err.cont.i.i.i
  %fputc.i.i.i = tail call i32 @fputc(i32 10, ptr %3)
  %err.flag18.i9.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i.i.i = icmp eq i8 %err.flag18.i9.i.i.i, 0
  br i1 %err.raised19.not.i10.i.i.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %err.cont17.i8.i.i.i, %err.propagate
  ret void

err.propagate:                                    ; preds = %err.cont17.i8.i.i.i, %err.cont.i.i.i, %err.cont17.i.i.i.i, %err.cont.i.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.log(Char*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %err.propagate

err.cont17.i.i:                                   ; preds = %entry
  %1 = tail call i32 @fputs(ptr readonly %s, ptr %0)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %err.cont17.i.i
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i = icmp eq i8 %err.flag.i.i5.i, 0
  br i1 %err.raised.not.i.i6.i, label %err.cont17.i8.i, label %err.propagate

err.cont17.i8.i:                                  ; preds = %err.cont.i
  %fputc.i = tail call i32 @fputc(i32 10, ptr %2)
  %err.flag18.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i = icmp eq i8 %err.flag18.i9.i, 0
  br i1 %err.raised19.not.i10.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %err.cont17.i8.i, %err.propagate
  ret void

err.propagate:                                    ; preds = %err.cont17.i8.i, %err.cont.i, %err.cont17.i.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.log(Int32)"(i32 %v) local_unnamed_addr {
entry:
  %int.cast = sext i32 %v to i64
  tail call void @"Console.println(Int64)"(i64 %int.cast)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.log(UInt32)"(i32 %v) local_unnamed_addr {
entry:
  %int.cast = zext i32 %v to i64
  tail call void @"Console.println(Int64)"(i64 %int.cast)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.log(UInt64)"(i64 %v) local_unnamed_addr {
entry:
  tail call void @"Console.println(Int64)"(i64 %v)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.log(Float)"(float %v) local_unnamed_addr {
entry:
  %fpext = fpext float %v to double
  tail call void @"Console.println(Double)"(double %fpext)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define void @"Console.info(Char*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont12, %err.cont17.i34, %ifcont, %err.cont17.i27, %else, %err.cont17.i20, %then, %err.cont17.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont17.i34
  ret void

err.cont:                                         ; preds = %entry
  %Console.colorSet.val.i = load i1, ptr @Console.colorSet, align 1
  %not.Console.colorSet.val.i = xor i1 %Console.colorSet.val.i, true
  %Console.useColor.val.i = load i1, ptr @Console.useColor, align 1
  %common.ret.op.i = select i1 %not.Console.colorSet.val.i, i1 true, i1 %Console.useColor.val.i
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %common.ret.op.i, label %then, label %else

then:                                             ; preds = %err.cont
  br i1 %err.raised.not.i.i, label %err.cont17.i, label %common.ret.sink.split

err.cont17.i:                                     ; preds = %then
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.7, i64 16, i64 1, ptr %0)
  %err.flag18.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i = icmp eq i8 %err.flag18.i, 0
  br i1 %err.raised19.not.i, label %ifcont, label %common.ret.sink.split

else:                                             ; preds = %err.cont
  br i1 %err.raised.not.i.i, label %err.cont17.i20, label %common.ret.sink.split

err.cont17.i20:                                   ; preds = %else
  %2 = tail call i64 @fwrite(ptr nonnull @utf8str.8, i64 7, i64 1, ptr %0)
  %err.flag18.i21 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i22 = icmp eq i8 %err.flag18.i21, 0
  br i1 %err.raised19.not.i22, label %ifcont, label %common.ret.sink.split

ifcont:                                           ; preds = %err.cont17.i20, %err.cont17.i
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i24 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i25 = icmp eq i8 %err.flag.i.i24, 0
  br i1 %err.raised.not.i.i25, label %err.cont17.i27, label %common.ret.sink.split

err.cont17.i27:                                   ; preds = %ifcont
  %4 = tail call i32 @fputs(ptr readonly %s, ptr %3)
  %err.flag18.i28 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i29 = icmp eq i8 %err.flag18.i28, 0
  br i1 %err.raised19.not.i29, label %err.cont12, label %common.ret.sink.split

err.cont12:                                       ; preds = %err.cont17.i27
  %5 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i31 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i32 = icmp eq i8 %err.flag.i.i31, 0
  br i1 %err.raised.not.i.i32, label %err.cont17.i34, label %common.ret.sink.split

err.cont17.i34:                                   ; preds = %err.cont12
  %fputc = tail call i32 @fputc(i32 10, ptr %5)
  %err.flag18.i35 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i36 = icmp eq i8 %err.flag18.i35, 0
  br i1 %err.raised19.not.i36, label %common.ret, label %common.ret.sink.split
}

define void @"Console.warn(Char*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont12, %err.cont.i46, %err.cont4.i49, %err.cont8.i52, %ifcont, %err.cont.i33, %err.cont4.i36, %err.cont8.i39, %else, %err.cont.i20, %err.cont4.i23, %err.cont8.i26, %then, %err.cont.i, %err.cont4.i, %err.cont8.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont8.i52
  ret void

err.cont:                                         ; preds = %entry
  %Console.colorSet.val.i = load i1, ptr @Console.colorSet, align 1
  %not.Console.colorSet.val.i = xor i1 %Console.colorSet.val.i, true
  %Console.useColor.val.i = load i1, ptr @Console.useColor, align 1
  %common.ret.op.i = select i1 %not.Console.colorSet.val.i, i1 true, i1 %Console.useColor.val.i
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %common.ret.op.i, label %then, label %else

then:                                             ; preds = %err.cont
  br i1 %err.raised.not.i.i, label %err.cont.i, label %common.ret.sink.split

err.cont.i:                                       ; preds = %then
  %1 = tail call i32 @fflush(ptr %0)
  %err.flag1.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i = icmp eq i8 %err.flag1.i, 0
  br i1 %err.raised2.not.i, label %err.cont4.i, label %common.ret.sink.split

err.cont4.i:                                      ; preds = %err.cont.i
  %2 = tail call ptr @__acrt_iob_func(i32 2)
  %err.flag.i22.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i23.i = icmp eq i8 %err.flag.i22.i, 0
  br i1 %err.raised.not.i23.i, label %err.cont8.i, label %common.ret.sink.split

err.cont8.i:                                      ; preds = %err.cont4.i
  %3 = tail call i64 @fwrite(ptr nonnull @utf8str.10, i64 16, i64 1, ptr %2)
  %err.flag9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised10.not.i = icmp eq i8 %err.flag9.i, 0
  br i1 %err.raised10.not.i, label %ifcont, label %common.ret.sink.split

else:                                             ; preds = %err.cont
  br i1 %err.raised.not.i.i, label %err.cont.i20, label %common.ret.sink.split

err.cont.i20:                                     ; preds = %else
  %4 = tail call i32 @fflush(ptr %0)
  %err.flag1.i21 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i22 = icmp eq i8 %err.flag1.i21, 0
  br i1 %err.raised2.not.i22, label %err.cont4.i23, label %common.ret.sink.split

err.cont4.i23:                                    ; preds = %err.cont.i20
  %5 = tail call ptr @__acrt_iob_func(i32 2)
  %err.flag.i22.i24 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i23.i25 = icmp eq i8 %err.flag.i22.i24, 0
  br i1 %err.raised.not.i23.i25, label %err.cont8.i26, label %common.ret.sink.split

err.cont8.i26:                                    ; preds = %err.cont4.i23
  %6 = tail call i64 @fwrite(ptr nonnull @utf8str.11, i64 7, i64 1, ptr %5)
  %err.flag9.i27 = load i8, ptr @__omni_err_flag, align 1
  %err.raised10.not.i28 = icmp eq i8 %err.flag9.i27, 0
  br i1 %err.raised10.not.i28, label %ifcont, label %common.ret.sink.split

ifcont:                                           ; preds = %err.cont8.i26, %err.cont8.i
  %7 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i30 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i31 = icmp eq i8 %err.flag.i.i30, 0
  br i1 %err.raised.not.i.i31, label %err.cont.i33, label %common.ret.sink.split

err.cont.i33:                                     ; preds = %ifcont
  %8 = tail call i32 @fflush(ptr %7)
  %err.flag1.i34 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i35 = icmp eq i8 %err.flag1.i34, 0
  br i1 %err.raised2.not.i35, label %err.cont4.i36, label %common.ret.sink.split

err.cont4.i36:                                    ; preds = %err.cont.i33
  %9 = tail call ptr @__acrt_iob_func(i32 2)
  %err.flag.i22.i37 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i23.i38 = icmp eq i8 %err.flag.i22.i37, 0
  br i1 %err.raised.not.i23.i38, label %err.cont8.i39, label %common.ret.sink.split

err.cont8.i39:                                    ; preds = %err.cont4.i36
  %10 = tail call i32 @fputs(ptr readonly %s, ptr %9)
  %err.flag9.i40 = load i8, ptr @__omni_err_flag, align 1
  %err.raised10.not.i41 = icmp eq i8 %err.flag9.i40, 0
  br i1 %err.raised10.not.i41, label %err.cont12, label %common.ret.sink.split

err.cont12:                                       ; preds = %err.cont8.i39
  %11 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i43 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i44 = icmp eq i8 %err.flag.i.i43, 0
  br i1 %err.raised.not.i.i44, label %err.cont.i46, label %common.ret.sink.split

err.cont.i46:                                     ; preds = %err.cont12
  %12 = tail call i32 @fflush(ptr %11)
  %err.flag1.i47 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i48 = icmp eq i8 %err.flag1.i47, 0
  br i1 %err.raised2.not.i48, label %err.cont4.i49, label %common.ret.sink.split

err.cont4.i49:                                    ; preds = %err.cont.i46
  %13 = tail call ptr @__acrt_iob_func(i32 2)
  %err.flag.i22.i50 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i23.i51 = icmp eq i8 %err.flag.i22.i50, 0
  br i1 %err.raised.not.i23.i51, label %err.cont8.i52, label %common.ret.sink.split

err.cont8.i52:                                    ; preds = %err.cont4.i49
  %fputc = tail call i32 @fputc(i32 10, ptr %13)
  %err.flag9.i53 = load i8, ptr @__omni_err_flag, align 1
  %err.raised10.not.i54 = icmp eq i8 %err.flag9.i53, 0
  br i1 %err.raised10.not.i54, label %common.ret, label %common.ret.sink.split
}

define void @"Console.error(Char*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont12, %err.cont.i46, %err.cont4.i49, %err.cont8.i52, %ifcont, %err.cont.i33, %err.cont4.i36, %err.cont8.i39, %else, %err.cont.i20, %err.cont4.i23, %err.cont8.i26, %then, %err.cont.i, %err.cont4.i, %err.cont8.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont8.i52
  ret void

err.cont:                                         ; preds = %entry
  %Console.colorSet.val.i = load i1, ptr @Console.colorSet, align 1
  %not.Console.colorSet.val.i = xor i1 %Console.colorSet.val.i, true
  %Console.useColor.val.i = load i1, ptr @Console.useColor, align 1
  %common.ret.op.i = select i1 %not.Console.colorSet.val.i, i1 true, i1 %Console.useColor.val.i
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %common.ret.op.i, label %then, label %else

then:                                             ; preds = %err.cont
  br i1 %err.raised.not.i.i, label %err.cont.i, label %common.ret.sink.split

err.cont.i:                                       ; preds = %then
  %1 = tail call i32 @fflush(ptr %0)
  %err.flag1.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i = icmp eq i8 %err.flag1.i, 0
  br i1 %err.raised2.not.i, label %err.cont4.i, label %common.ret.sink.split

err.cont4.i:                                      ; preds = %err.cont.i
  %2 = tail call ptr @__acrt_iob_func(i32 2)
  %err.flag.i22.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i23.i = icmp eq i8 %err.flag.i22.i, 0
  br i1 %err.raised.not.i23.i, label %err.cont8.i, label %common.ret.sink.split

err.cont8.i:                                      ; preds = %err.cont4.i
  %3 = tail call i64 @fwrite(ptr nonnull @utf8str.13, i64 17, i64 1, ptr %2)
  %err.flag9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised10.not.i = icmp eq i8 %err.flag9.i, 0
  br i1 %err.raised10.not.i, label %ifcont, label %common.ret.sink.split

else:                                             ; preds = %err.cont
  br i1 %err.raised.not.i.i, label %err.cont.i20, label %common.ret.sink.split

err.cont.i20:                                     ; preds = %else
  %4 = tail call i32 @fflush(ptr %0)
  %err.flag1.i21 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i22 = icmp eq i8 %err.flag1.i21, 0
  br i1 %err.raised2.not.i22, label %err.cont4.i23, label %common.ret.sink.split

err.cont4.i23:                                    ; preds = %err.cont.i20
  %5 = tail call ptr @__acrt_iob_func(i32 2)
  %err.flag.i22.i24 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i23.i25 = icmp eq i8 %err.flag.i22.i24, 0
  br i1 %err.raised.not.i23.i25, label %err.cont8.i26, label %common.ret.sink.split

err.cont8.i26:                                    ; preds = %err.cont4.i23
  %6 = tail call i64 @fwrite(ptr nonnull @utf8str.14, i64 8, i64 1, ptr %5)
  %err.flag9.i27 = load i8, ptr @__omni_err_flag, align 1
  %err.raised10.not.i28 = icmp eq i8 %err.flag9.i27, 0
  br i1 %err.raised10.not.i28, label %ifcont, label %common.ret.sink.split

ifcont:                                           ; preds = %err.cont8.i26, %err.cont8.i
  %7 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i30 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i31 = icmp eq i8 %err.flag.i.i30, 0
  br i1 %err.raised.not.i.i31, label %err.cont.i33, label %common.ret.sink.split

err.cont.i33:                                     ; preds = %ifcont
  %8 = tail call i32 @fflush(ptr %7)
  %err.flag1.i34 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i35 = icmp eq i8 %err.flag1.i34, 0
  br i1 %err.raised2.not.i35, label %err.cont4.i36, label %common.ret.sink.split

err.cont4.i36:                                    ; preds = %err.cont.i33
  %9 = tail call ptr @__acrt_iob_func(i32 2)
  %err.flag.i22.i37 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i23.i38 = icmp eq i8 %err.flag.i22.i37, 0
  br i1 %err.raised.not.i23.i38, label %err.cont8.i39, label %common.ret.sink.split

err.cont8.i39:                                    ; preds = %err.cont4.i36
  %10 = tail call i32 @fputs(ptr readonly %s, ptr %9)
  %err.flag9.i40 = load i8, ptr @__omni_err_flag, align 1
  %err.raised10.not.i41 = icmp eq i8 %err.flag9.i40, 0
  br i1 %err.raised10.not.i41, label %err.cont12, label %common.ret.sink.split

err.cont12:                                       ; preds = %err.cont8.i39
  %11 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i43 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i44 = icmp eq i8 %err.flag.i.i43, 0
  br i1 %err.raised.not.i.i44, label %err.cont.i46, label %common.ret.sink.split

err.cont.i46:                                     ; preds = %err.cont12
  %12 = tail call i32 @fflush(ptr %11)
  %err.flag1.i47 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i48 = icmp eq i8 %err.flag1.i47, 0
  br i1 %err.raised2.not.i48, label %err.cont4.i49, label %common.ret.sink.split

err.cont4.i49:                                    ; preds = %err.cont.i46
  %13 = tail call ptr @__acrt_iob_func(i32 2)
  %err.flag.i22.i50 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i23.i51 = icmp eq i8 %err.flag.i22.i50, 0
  br i1 %err.raised.not.i23.i51, label %err.cont8.i52, label %common.ret.sink.split

err.cont8.i52:                                    ; preds = %err.cont4.i49
  %fputc = tail call i32 @fputc(i32 10, ptr %13)
  %err.flag9.i53 = load i8, ptr @__omni_err_flag, align 1
  %err.raised10.not.i54 = icmp eq i8 %err.flag9.i53, 0
  br i1 %err.raised10.not.i54, label %common.ret, label %common.ret.sink.split
}

define void @"Console.printString(Str.String*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %s, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %err.cont17.i.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont17.i.i
  ret void

err.cont:                                         ; preds = %entry
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %common.ret.sink.split

err.cont17.i.i:                                   ; preds = %err.cont
  %2 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i, ptr %1)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %common.ret, label %common.ret.sink.split
}

define void @"Console.printlnString(Str.String*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %s, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %err.cont17.i.i, %err.cont.i, %err.cont17.i8.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont17.i8.i
  ret void

err.cont:                                         ; preds = %entry
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %common.ret.sink.split

err.cont17.i.i:                                   ; preds = %err.cont
  %2 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i, ptr %1)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont.i, label %common.ret.sink.split

err.cont.i:                                       ; preds = %err.cont17.i.i
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i = icmp eq i8 %err.flag.i.i5.i, 0
  br i1 %err.raised.not.i.i6.i, label %err.cont17.i8.i, label %common.ret.sink.split

err.cont17.i8.i:                                  ; preds = %err.cont.i
  %fputc.i = tail call i32 @fputc(i32 10, ptr %3)
  %err.flag18.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i = icmp eq i8 %err.flag18.i9.i, 0
  br i1 %err.raised19.not.i10.i, label %common.ret, label %common.ret.sink.split
}

define void @"Console.infoString(Str.String*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont
  ret void

err.cont:                                         ; preds = %entry
  %0 = load ptr, ptr %s, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  tail call void @"Console.info(Char*)"(ptr nonnull %spec.select.i)
  %err.flag1 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not = icmp eq i8 %err.flag1, 0
  br i1 %err.raised2.not, label %common.ret, label %common.ret.sink.split
}

define void @"Console.warnString(Str.String*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont
  ret void

err.cont:                                         ; preds = %entry
  %0 = load ptr, ptr %s, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  tail call void @"Console.warn(Char*)"(ptr nonnull %spec.select.i)
  %err.flag1 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not = icmp eq i8 %err.flag1, 0
  br i1 %err.raised2.not, label %common.ret, label %common.ret.sink.split
}

define void @"Console.errorString(Str.String*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont
  ret void

err.cont:                                         ; preds = %entry
  %0 = load ptr, ptr %s, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  tail call void @"Console.error(Char*)"(ptr nonnull %spec.select.i)
  %err.flag1 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not = icmp eq i8 %err.flag1, 0
  br i1 %err.raised2.not, label %common.ret, label %common.ret.sink.split
}

define void @"Console.flush()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %entry
  %1 = tail call i32 @fflush(ptr %0)
  %err.flag1.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i = icmp eq i8 %err.flag1.i, 0
  br i1 %err.raised2.not.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %err.cont.i, %err.propagate
  ret void

err.propagate:                                    ; preds = %err.cont.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define noundef i1 @"Console.readLine(Str.String*)"(ptr nofree captures(none) initializes((8, 16)) %out) local_unnamed_addr {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %out, i64 8
  store i64 0, ptr %0, align 8
  %1 = load ptr, ptr %out, align 8
  %netmp.not.i = icmp eq ptr %1, null
  br i1 %netmp.not.i, label %"Str.String.clear(Str.String*).exit", label %then.i

then.i:                                           ; preds = %entry
  store i8 0, ptr %1, align 1
  br label %"Str.String.clear(Str.String*).exit"

"Str.String.clear(Str.String*).exit":             ; preds = %entry, %then.i
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %while.body.preheader, label %common.ret.sink.split

while.body.preheader:                             ; preds = %"Str.String.clear(Str.String*).exit"
  %2 = tail call ptr @__acrt_iob_func(i32 0)
  %err.flag.i.i68 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i69 = icmp eq i8 %err.flag.i.i68, 0
  br i1 %err.raised.not.i.i69, label %err.cont.i.peel, label %common.ret.sink.split

err.cont.i.peel:                                  ; preds = %while.body.preheader
  %3 = tail call i32 @fgetc(ptr %2)
  %err.flag1.i.peel = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.peel = icmp eq i8 %err.flag1.i.peel, 0
  br i1 %err.raised2.not.i.peel, label %err.cont4.peel, label %common.ret.sink.split

err.cont4.peel:                                   ; preds = %err.cont.i.peel
  %lttmp.peel = icmp sgt i32 %3, -1
  br i1 %lttmp.peel, label %else.peel, label %common.ret

else.peel:                                        ; preds = %err.cont4.peel
  %eqtmp.peel = icmp eq i32 %3, 10
  br i1 %eqtmp.peel, label %ifcont20, label %else8.peel

else8.peel:                                       ; preds = %else.peel
  %int.cast.peel = trunc i32 %3 to i8
  %4 = load i64, ptr %0, align 8
  %addtmp.i.peel = add i64 %4, 1
  %5 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %addtmp.i.peel)
  %err.flag.i.peel = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.peel = icmp eq i8 %err.flag.i.peel, 0
  br i1 %err.raised.not.i.peel, label %err.cont.i39.peel, label %common.ret.sink.split

err.cont.i39.peel:                                ; preds = %else8.peel
  br i1 %5, label %"Str.String.appendChar(Str.String*,Char).exit.peel", label %ifcont15.peel

"Str.String.appendChar(Str.String*,Char).exit.peel": ; preds = %err.cont.i39.peel
  %6 = load ptr, ptr %out, align 8
  %7 = load i64, ptr %0, align 8
  %index.ptr.i.peel = getelementptr i8, ptr %6, i64 %7
  store i8 %int.cast.peel, ptr %index.ptr.i.peel, align 1
  %8 = load i64, ptr %0, align 8
  %addtmp1.i.peel = add i64 %8, 1
  store i64 %addtmp1.i.peel, ptr %0, align 8
  %9 = load ptr, ptr %out, align 8
  %index.ptr2.i.peel = getelementptr i8, ptr %9, i64 %addtmp1.i.peel
  store i8 0, ptr %index.ptr2.i.peel, align 1
  %err.flag11.pr.peel = load i8, ptr @__omni_err_flag, align 1
  %err.raised12.not.peel = icmp eq i8 %err.flag11.pr.peel, 0
  br i1 %err.raised12.not.peel, label %ifcont15.peel, label %common.ret.sink.split

ifcont15.peel:                                    ; preds = %"Str.String.appendChar(Str.String*,Char).exit.peel", %err.cont.i39.peel
  %10 = tail call ptr @__acrt_iob_func(i32 0)
  %err.flag.i.i.peel = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.peel = icmp eq i8 %err.flag.i.i.peel, 0
  br i1 %err.raised.not.i.i.peel, label %err.cont.i, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont.i.peel, %else8.peel, %"Str.String.appendChar(Str.String*,Char).exit.peel", %ifcont15.peel, %err.cont.i, %ifcont15, %"Str.String.appendChar(Str.String*,Char).exit", %else8, %while.body.preheader, %then.i41, %"Str.String.clear(Str.String*).exit"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %err.cont4.peel, %common.ret.sink.split, %ifcont20, %sc.rhs, %then.i41, %while.end
  %common.ret.op = phi i1 [ true, %ifcont20 ], [ true, %then.i41 ], [ true, %sc.rhs ], [ false, %while.end ], [ false, %common.ret.sink.split ], [ false, %err.cont4.peel ]
  ret i1 %common.ret.op

err.cont.i:                                       ; preds = %ifcont15.peel, %ifcont15
  %11 = phi ptr [ %19, %ifcont15 ], [ %10, %ifcont15.peel ]
  %12 = tail call i32 @fgetc(ptr %11)
  %err.flag1.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i = icmp eq i8 %err.flag1.i, 0
  br i1 %err.raised2.not.i, label %err.cont4, label %common.ret.sink.split

err.cont4:                                        ; preds = %err.cont.i
  %lttmp = icmp slt i32 %12, 0
  br i1 %lttmp, label %while.end, label %else

else:                                             ; preds = %err.cont4
  %eqtmp = icmp eq i32 %12, 10
  br i1 %eqtmp, label %ifcont20, label %else8

else8:                                            ; preds = %else
  %int.cast = trunc i32 %12 to i8
  %13 = load i64, ptr %0, align 8
  %addtmp.i = add i64 %13, 1
  %14 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %addtmp.i)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i39, label %common.ret.sink.split

err.cont.i39:                                     ; preds = %else8
  br i1 %14, label %"Str.String.appendChar(Str.String*,Char).exit", label %ifcont15

"Str.String.appendChar(Str.String*,Char).exit":   ; preds = %err.cont.i39
  %15 = load ptr, ptr %out, align 8
  %16 = load i64, ptr %0, align 8
  %index.ptr.i = getelementptr i8, ptr %15, i64 %16
  store i8 %int.cast, ptr %index.ptr.i, align 1
  %17 = load i64, ptr %0, align 8
  %addtmp1.i = add i64 %17, 1
  store i64 %addtmp1.i, ptr %0, align 8
  %18 = load ptr, ptr %out, align 8
  %index.ptr2.i = getelementptr i8, ptr %18, i64 %addtmp1.i
  store i8 0, ptr %index.ptr2.i, align 1
  %err.flag11.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised12.not = icmp eq i8 %err.flag11.pr, 0
  br i1 %err.raised12.not, label %ifcont15, label %common.ret.sink.split

ifcont15:                                         ; preds = %err.cont.i39, %"Str.String.appendChar(Str.String*,Char).exit"
  %19 = tail call ptr @__acrt_iob_func(i32 0)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont.i, label %common.ret.sink.split, !llvm.loop !4

while.end:                                        ; preds = %err.cont4
  br i1 %lttmp.peel, label %ifcont20, label %common.ret

ifcont20:                                         ; preds = %else.peel, %else, %while.end
  %20 = load i64, ptr %0, align 8
  %ugttmp.not = icmp eq i64 %20, 0
  br i1 %ugttmp.not, label %common.ret, label %sc.rhs

sc.rhs:                                           ; preds = %ifcont20
  %21 = load ptr, ptr %out, align 8
  %22 = getelementptr i8, ptr %21, i64 %20
  %index.ptr = getelementptr i8, ptr %22, i64 -1
  %load.index = load i8, ptr %index.ptr, align 1
  %eqtmp24 = icmp eq i8 %load.index, 13
  br i1 %eqtmp24, label %then.i41, label %common.ret

then.i41:                                         ; preds = %sc.rhs
  %subtmp29 = add i64 %20, -1
  store i64 %subtmp29, ptr %0, align 8
  %index.ptr.i42 = getelementptr i8, ptr %21, i64 %subtmp29
  store i8 0, ptr %index.ptr.i42, align 1
  %err.flag30 = load i8, ptr @__omni_err_flag, align 1
  %err.raised31.not = icmp eq i8 %err.flag30, 0
  br i1 %err.raised31.not, label %common.ret, label %common.ret.sink.split
}

define void @"Console.clear()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont17.i, label %err.propagate

err.cont17.i:                                     ; preds = %entry
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.16, i64 7, i64 1, ptr %0)
  %err.flag18.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i = icmp eq i8 %err.flag18.i, 0
  br i1 %err.raised19.not.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %err.cont17.i, %err.propagate
  ret void

err.propagate:                                    ; preds = %err.cont17.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: mustprogress nofree nounwind willreturn memory(readwrite, target_mem: none)
define ptr @"A.Arena.alloc(A.Arena*,UInt64)"(ptr nofree captures(none) %this, i64 %n) local_unnamed_addr #9 {
entry:
  %addtmp = add i64 %n, 15
  %udivtmp34 = and i64 %addtmp, -16
  %0 = load ptr, ptr %this, align 8
  %eqtmp = icmp eq ptr %0, null
  br i1 %eqtmp, label %then, label %sc.rhs

sc.rhs:                                           ; preds = %entry
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %2 = load i64, ptr %1, align 8
  %addtmp1 = add i64 %2, %udivtmp34
  %3 = getelementptr inbounds nuw i8, ptr %this, i64 16
  %4 = load i64, ptr %3, align 8
  %ugttmp = icmp ugt i64 %addtmp1, %4
  br i1 %ugttmp, label %then, label %ifcont17

then:                                             ; preds = %entry, %sc.rhs
  %addtmp3 = add i64 %udivtmp34, 16
  %spec.select = tail call i64 @llvm.umax.i64(i64 %addtmp3, i64 65536)
  %5 = tail call ptr @malloc(i64 %spec.select)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %ifcont17, %then
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %ifcont17, %err.cont
  %common.ret.op = phi ptr [ %inttoptr, %ifcont17 ], [ null, %err.cont ], [ null, %common.ret.sink.split ]
  ret ptr %common.ret.op

err.cont:                                         ; preds = %then
  %eqtmp10 = icmp eq ptr %5, null
  br i1 %eqtmp10, label %common.ret, label %ifcont13

ifcont13:                                         ; preds = %err.cont
  %ptrtoint = ptrtoint ptr %0 to i64
  store i64 %ptrtoint, ptr %5, align 8
  store ptr %5, ptr %this, align 8
  %6 = getelementptr inbounds nuw i8, ptr %this, i64 16
  store i64 %spec.select, ptr %6, align 8
  br label %ifcont17

ifcont17:                                         ; preds = %ifcont13, %sc.rhs
  %addtmp21.pre-phi = phi i64 [ %addtmp3, %ifcont13 ], [ %addtmp1, %sc.rhs ]
  %7 = phi i64 [ 16, %ifcont13 ], [ %2, %sc.rhs ]
  %8 = phi ptr [ %5, %ifcont13 ], [ %0, %sc.rhs ]
  %ptrtoint18 = ptrtoint ptr %8 to i64
  %9 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %addtmp19 = add i64 %7, %ptrtoint18
  %inttoptr = inttoptr i64 %addtmp19 to ptr
  store i64 %addtmp21.pre-phi, ptr %9, align 8
  tail call void @llvm.memset.p0.i64(ptr align 1 %inttoptr, i8 0, i64 %udivtmp34, i1 false)
  %err.flag23 = load i8, ptr @__omni_err_flag, align 1
  %err.raised24.not = icmp eq i8 %err.flag23, 0
  br i1 %err.raised24.not, label %common.ret, label %common.ret.sink.split
}

; Function Attrs: mustprogress nofree nounwind willreturn memory(readwrite, target_mem: none)
define void @"A.Arena.record(A.Arena*,Void*,Void*)"(ptr nofree captures(none) %this, ptr %obj, ptr %fn) local_unnamed_addr #9 {
entry:
  %0 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %0, null
  br i1 %eqtmp.i, label %then.i, label %sc.rhs.i

sc.rhs.i:                                         ; preds = %entry
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %2 = load i64, ptr %1, align 8
  %addtmp1.i = add i64 %2, 32
  %3 = getelementptr inbounds nuw i8, ptr %this, i64 16
  %4 = load i64, ptr %3, align 8
  %ugttmp.i = icmp ugt i64 %addtmp1.i, %4
  br i1 %ugttmp.i, label %then.i, label %ifcont17.i

then.i:                                           ; preds = %sc.rhs.i, %entry
  %5 = tail call dereferenceable_or_null(65536) ptr @malloc(i64 65536)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %then.i
  %eqtmp10.i = icmp eq ptr %5, null
  br i1 %eqtmp10.i, label %common.ret, label %ifcont17.i.thread

ifcont17.i.thread:                                ; preds = %err.cont.i
  %ptrtoint.i = ptrtoint ptr %0 to i64
  store i64 %ptrtoint.i, ptr %5, align 8
  store ptr %5, ptr %this, align 8
  %6 = getelementptr inbounds nuw i8, ptr %this, i64 16
  store i64 65536, ptr %6, align 8
  %ptrtoint18.i18 = ptrtoint ptr %5 to i64
  %7 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %addtmp19.i19 = add i64 %ptrtoint18.i18, 16
  %inttoptr.i20 = inttoptr i64 %addtmp19.i19 to ptr
  store i64 48, ptr %7, align 8
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(32) %inttoptr.i20, i8 0, i64 32, i1 false)
  br label %ifcont

ifcont17.i:                                       ; preds = %sc.rhs.i
  %err.flag23.i.pre = load i8, ptr @__omni_err_flag, align 1
  %8 = icmp eq i8 %err.flag23.i.pre, 0
  %ptrtoint18.i = ptrtoint ptr %0 to i64
  %9 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %addtmp19.i = add i64 %2, %ptrtoint18.i
  %inttoptr.i = inttoptr i64 %addtmp19.i to ptr
  store i64 %addtmp1.i, ptr %9, align 8
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(32) %inttoptr.i, i8 0, i64 32, i1 false)
  br i1 %8, label %ifcont, label %err.propagate

common.ret:                                       ; preds = %err.cont.i, %ifcont, %err.propagate
  ret void

err.propagate:                                    ; preds = %ifcont17.i, %then.i
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

ifcont:                                           ; preds = %ifcont17.i.thread, %ifcont17.i
  %inttoptr.i21 = phi ptr [ %inttoptr.i20, %ifcont17.i.thread ], [ %inttoptr.i, %ifcont17.i ]
  %ptrtoint = ptrtoint ptr %obj to i64
  store i64 %ptrtoint, ptr %inttoptr.i21, align 8
  %index.ptr2 = getelementptr i8, ptr %inttoptr.i21, i64 8
  %ptrtoint3 = ptrtoint ptr %fn to i64
  store i64 %ptrtoint3, ptr %index.ptr2, align 8
  %index.ptr5 = getelementptr i8, ptr %inttoptr.i21, i64 16
  %10 = getelementptr inbounds nuw i8, ptr %this, i64 24
  %11 = load ptr, ptr %10, align 8
  %ptrtoint6 = ptrtoint ptr %11 to i64
  store i64 %ptrtoint6, ptr %index.ptr5, align 8
  store ptr %inttoptr.i21, ptr %10, align 8
  br label %common.ret
}

define void @"A.Arena.destroy(A.Arena*)"(ptr nofree captures(none) %this) local_unnamed_addr {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 24
  %1 = load ptr, ptr %0, align 8
  %netmp.not25 = icmp eq ptr %1, null
  br i1 %netmp.not25, label %while.end, label %while.body

while.body:                                       ; preds = %entry, %err.cont
  %d.026 = phi ptr [ %inttoptr9, %err.cont ], [ %1, %entry ]
  %index.ptr = getelementptr i8, ptr %d.026, i64 8
  %load.index = load i64, ptr %index.ptr, align 8
  %inttoptr = inttoptr i64 %load.index to ptr
  %load.index4 = load i64, ptr %d.026, align 8
  %inttoptr5 = inttoptr i64 %load.index4 to ptr
  tail call void %inttoptr(ptr %inttoptr5), !inline_history !6
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %while.end24, %err.propagate22, %err.propagate
  ret void

err.propagate:                                    ; preds = %while.body
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %while.body
  %index.ptr7 = getelementptr i8, ptr %d.026, i64 16
  %load.index8 = load i64, ptr %index.ptr7, align 8
  %inttoptr9 = inttoptr i64 %load.index8 to ptr
  %netmp.not = icmp eq i64 %load.index8, 0
  br i1 %netmp.not, label %while.end, label %while.body

while.end:                                        ; preds = %err.cont, %entry
  store ptr null, ptr %0, align 8
  %2 = load ptr, ptr %this, align 8
  %netmp11.not27 = icmp eq ptr %2, null
  br i1 %netmp11.not27, label %while.end24, label %while.body13

while.body13:                                     ; preds = %while.end, %err.cont23
  %b.028 = phi ptr [ %inttoptr18, %err.cont23 ], [ %2, %while.end ]
  %load.index17 = load i64, ptr %b.028, align 8
  tail call void @free(ptr nonnull %b.028)
  %err.flag20 = load i8, ptr @__omni_err_flag, align 1
  %err.raised21.not = icmp eq i8 %err.flag20, 0
  br i1 %err.raised21.not, label %err.cont23, label %err.propagate22

err.propagate22:                                  ; preds = %while.body13
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont23:                                       ; preds = %while.body13
  %inttoptr18 = inttoptr i64 %load.index17 to ptr
  %netmp11.not = icmp eq i64 %load.index17, 0
  br i1 %netmp11.not, label %while.end24, label %while.body13

while.end24:                                      ; preds = %err.cont23, %while.end
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %this, i8 0, i64 24, i1 false)
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(argmem: write)
define void @"Str.String.constructor(Str.String*,A.Arena*)"(ptr nofree writeonly captures(none) initializes((0, 32)) %this, ptr %a) local_unnamed_addr #10 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 24
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %this, i8 0, i64 24, i1 false)
  store ptr %a, ptr %0, align 8
  ret void
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define void @"Str.String.constructor(Str.String*,&Str.String)"(ptr nofree captures(none) initializes((0, 32)) %this, ptr nofree readonly captures(none) %o) local_unnamed_addr #11 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 24
  %2 = getelementptr inbounds nuw i8, ptr %o, i64 24
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %this, i8 0, i64 32, i1 false)
  %3 = load ptr, ptr %2, align 8
  store ptr %3, ptr %1, align 8
  %4 = load ptr, ptr %o, align 8
  %netmp.not = icmp eq ptr %4, null
  br i1 %netmp.not, label %common.ret, label %then

then:                                             ; preds = %entry
  %5 = getelementptr inbounds nuw i8, ptr %o, i64 8
  %6 = load i64, ptr %5, align 8
  %7 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %this, i64 %6)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %then
  br i1 %7, label %ifcont.i, label %common.ret

ifcont.i:                                         ; preds = %err.cont.i
  %8 = load ptr, ptr %this, align 8
  %9 = load i64, ptr %0, align 8
  %ref.index.i = getelementptr i8, ptr %8, i64 %9
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %4, i64 %6, i1 false)
  %err.flag2.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.i, 0
  br i1 %err.raised3.not.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit", label %err.propagate

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %ifcont.i
  %10 = load i64, ptr %0, align 8
  %addtmp7.i = add i64 %10, %6
  store i64 %addtmp7.i, ptr %0, align 8
  %11 = load ptr, ptr %this, align 8
  %index.ptr.i = getelementptr i8, ptr %11, i64 %addtmp7.i
  store i8 0, ptr %index.ptr.i, align 1
  %err.flag.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag.pr, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %err.cont.i, %entry, %"Str.String.appendN(Str.String*,Char*,UInt64).exit", %err.propagate
  ret void

err.propagate:                                    ; preds = %ifcont.i, %then, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: mustprogress nounwind willreturn memory(readwrite, target_mem: none)
define void @"Str.String.destructor(Str.String*)"(ptr nofree captures(none) %this) local_unnamed_addr #12 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 24
  %1 = load ptr, ptr %0, align 8
  %eqtmp.i = icmp eq ptr %1, null
  br i1 %eqtmp.i, label %sc.rhs.i, label %"Str.String.free(Str.String*).exit"

sc.rhs.i:                                         ; preds = %entry
  %2 = load ptr, ptr %this, align 8
  %netmp.not.i = icmp eq ptr %2, null
  br i1 %netmp.not.i, label %"Str.String.free(Str.String*).exit", label %then.i

then.i:                                           ; preds = %sc.rhs.i
  tail call void @free(ptr nonnull %2)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %"Str.String.free(Str.String*).exit.thread3", label %err.propagate

"Str.String.free(Str.String*).exit.thread3":      ; preds = %then.i
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %this, i8 0, i64 24, i1 false)
  br label %common.ret

"Str.String.free(Str.String*).exit":              ; preds = %entry, %sc.rhs.i
  %err.flag.pr.pr = load i8, ptr @__omni_err_flag, align 1
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %this, i8 0, i64 24, i1 false)
  %err.raised.not = icmp eq i8 %err.flag.pr.pr, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %"Str.String.free(Str.String*).exit.thread3", %"Str.String.free(Str.String*).exit", %err.propagate
  ret void

err.propagate:                                    ; preds = %then.i, %"Str.String.free(Str.String*).exit"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nofree captures(none) %this, i64 %n) local_unnamed_addr #13 {
entry:
  %addtmp = add i64 %n, 1
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 16
  %1 = load i64, ptr %0, align 8
  %uletmp.not = icmp ugt i64 %addtmp, %1
  br i1 %uletmp.not, label %ifcont, label %common.ret

common.ret:                                       ; preds = %err.cont.i, %err.cont, %ifcont26, %entry, %ifcont31, %err.propagate24, %err.propagate18, %err.propagate
  %common.ret.op = phi i1 [ true, %ifcont31 ], [ false, %err.propagate ], [ false, %err.propagate18 ], [ false, %err.propagate24 ], [ true, %entry ], [ false, %ifcont26 ], [ false, %err.cont ], [ false, %err.cont.i ]
  ret i1 %common.ret.op

ifcont:                                           ; preds = %entry
  %eqtmp = icmp eq i64 %1, 0
  %spec.store.select = select i1 %eqtmp, i64 16, i64 %1
  br label %while.cond

while.cond:                                       ; preds = %while.cond, %ifcont
  %newCap.0 = phi i64 [ %spec.store.select, %ifcont ], [ %multmp, %while.cond ]
  %ulttmp = icmp ult i64 %newCap.0, %addtmp
  %multmp = shl i64 %newCap.0, 1
  br i1 %ulttmp, label %while.cond, label %while.end

while.end:                                        ; preds = %while.cond
  %2 = getelementptr inbounds nuw i8, ptr %this, i64 24
  %3 = load ptr, ptr %2, align 8
  %netmp.not = icmp eq ptr %3, null
  br i1 %netmp.not, label %else, label %then8

then8:                                            ; preds = %while.end
  %addtmp.i = add i64 %newCap.0, 15
  %udivtmp34.i = and i64 %addtmp.i, -16
  %4 = load ptr, ptr %3, align 8
  %eqtmp.i = icmp eq ptr %4, null
  br i1 %eqtmp.i, label %then.i, label %sc.rhs.i

sc.rhs.i:                                         ; preds = %then8
  %5 = getelementptr inbounds nuw i8, ptr %3, i64 8
  %6 = load i64, ptr %5, align 8
  %addtmp1.i = add i64 %6, %udivtmp34.i
  %7 = getelementptr inbounds nuw i8, ptr %3, i64 16
  %8 = load i64, ptr %7, align 8
  %ugttmp.i = icmp ugt i64 %addtmp1.i, %8
  br i1 %ugttmp.i, label %then.i, label %ifcont17.i

then.i:                                           ; preds = %sc.rhs.i, %then8
  %addtmp3.i = add i64 %udivtmp34.i, 16
  %spec.select.i = tail call i64 @llvm.umax.i64(i64 %addtmp3.i, i64 65536)
  %9 = tail call ptr @malloc(i64 %spec.select.i)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %then.i
  %eqtmp10.i = icmp eq ptr %9, null
  br i1 %eqtmp10.i, label %common.ret, label %ifcont13.i

ifcont13.i:                                       ; preds = %err.cont.i
  %ptrtoint.i = ptrtoint ptr %4 to i64
  store i64 %ptrtoint.i, ptr %9, align 8
  store ptr %9, ptr %3, align 8
  %10 = getelementptr inbounds nuw i8, ptr %3, i64 16
  store i64 %spec.select.i, ptr %10, align 8
  br label %ifcont17.i

ifcont17.i:                                       ; preds = %ifcont13.i, %sc.rhs.i
  %addtmp21.pre-phi.i = phi i64 [ %addtmp3.i, %ifcont13.i ], [ %addtmp1.i, %sc.rhs.i ]
  %11 = phi i64 [ 16, %ifcont13.i ], [ %6, %sc.rhs.i ]
  %12 = phi ptr [ %9, %ifcont13.i ], [ %4, %sc.rhs.i ]
  %ptrtoint18.i = ptrtoint ptr %12 to i64
  %13 = getelementptr inbounds nuw i8, ptr %3, i64 8
  %addtmp19.i = add i64 %11, %ptrtoint18.i
  %inttoptr.i = inttoptr i64 %addtmp19.i to ptr
  store i64 %addtmp21.pre-phi.i, ptr %13, align 8
  tail call void @llvm.memset.p0.i64(ptr align 1 %inttoptr.i, i8 0, i64 %udivtmp34.i, i1 false)
  %err.flag23.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised24.not.i = icmp eq i8 %err.flag23.i, 0
  br i1 %err.raised24.not.i, label %err.cont, label %err.propagate

err.propagate:                                    ; preds = %ifcont17.i, %then.i
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %ifcont17.i
  %netmp10.not = icmp eq i64 %addtmp19.i, 0
  br i1 %netmp10.not, label %common.ret, label %sc.rhs

sc.rhs:                                           ; preds = %err.cont
  %14 = load ptr, ptr %this, align 8
  %netmp11.not = icmp eq ptr %14, null
  br i1 %netmp11.not, label %ifcont31, label %then13

then13:                                           ; preds = %sc.rhs
  %15 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %16 = load i64, ptr %15, align 8
  %addtmp15 = add i64 %16, 1
  tail call void @llvm.memcpy.p0.p0.i64(ptr nonnull align 1 %inttoptr.i, ptr nonnull align 1 %14, i64 %addtmp15, i1 false)
  %err.flag16 = load i8, ptr @__omni_err_flag, align 1
  %err.raised17.not = icmp eq i8 %err.flag16, 0
  br i1 %err.raised17.not, label %ifcont31, label %err.propagate18

err.propagate18:                                  ; preds = %then13
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

else:                                             ; preds = %while.end
  %17 = load ptr, ptr %this, align 8
  %18 = tail call ptr @realloc(ptr %17, i64 %newCap.0)
  %err.flag22 = load i8, ptr @__omni_err_flag, align 1
  %err.raised23.not = icmp eq i8 %err.flag22, 0
  br i1 %err.raised23.not, label %ifcont26, label %err.propagate24

err.propagate24:                                  ; preds = %else
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

ifcont26:                                         ; preds = %else
  %eqtmp28 = icmp eq ptr %18, null
  br i1 %eqtmp28, label %common.ret, label %ifcont31

ifcont31:                                         ; preds = %sc.rhs, %then13, %ifcont26
  %p.053 = phi ptr [ %18, %ifcont26 ], [ %inttoptr.i, %then13 ], [ %inttoptr.i, %sc.rhs ]
  store ptr %p.053, ptr %this, align 8
  store i64 %newCap.0, ptr %0, align 8
  %19 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %20 = load i64, ptr %19, align 8
  %index.ptr = getelementptr i8, ptr %p.053, i64 %20
  store i8 0, ptr %index.ptr, align 1
  br label %common.ret
}

; Function Attrs: mustprogress nounwind willreturn memory(readwrite, target_mem: none)
define void @"Str.String.free(Str.String*)"(ptr nofree captures(none) %this) local_unnamed_addr #12 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 24
  %1 = load ptr, ptr %0, align 8
  %eqtmp = icmp eq ptr %1, null
  br i1 %eqtmp, label %sc.rhs, label %ifcont

sc.rhs:                                           ; preds = %entry
  %2 = load ptr, ptr %this, align 8
  %netmp.not = icmp eq ptr %2, null
  br i1 %netmp.not, label %ifcont, label %then

then:                                             ; preds = %sc.rhs
  tail call void @free(ptr nonnull %2)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %ifcont, label %err.propagate

common.ret:                                       ; preds = %ifcont, %err.propagate
  ret void

err.propagate:                                    ; preds = %then
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

ifcont:                                           ; preds = %entry, %then, %sc.rhs
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %this, i8 0, i64 24, i1 false)
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(write, argmem: readwrite, inaccessiblemem: none, target_mem: none)
define void @"Str.String.clear(Str.String*)"(ptr nofree captures(none) initializes((8, 16)) %this) local_unnamed_addr #14 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  store i64 0, ptr %0, align 8
  %1 = load ptr, ptr %this, align 8
  %netmp.not = icmp eq ptr %1, null
  br i1 %netmp.not, label %ifcont, label %then

then:                                             ; preds = %entry
  store i8 0, ptr %1, align 1
  br label %ifcont

ifcont:                                           ; preds = %then, %entry
  ret void
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(write, argmem: readwrite, inaccessiblemem: none, target_mem: none)
define void @"Str.String.truncate(Str.String*,UInt64)"(ptr nofree captures(none) %this, i64 %n) local_unnamed_addr #14 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ulttmp = icmp ult i64 %n, %1
  br i1 %ulttmp, label %then, label %ifcont

then:                                             ; preds = %entry
  store i64 %n, ptr %0, align 8
  %2 = load ptr, ptr %this, align 8
  %index.ptr = getelementptr i8, ptr %2, i64 %n
  store i8 0, ptr %index.ptr, align 1
  br label %ifcont

ifcont:                                           ; preds = %then, %entry
  ret void
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(argmem: read)
define i64 @"Str.String.length(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #15 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  ret i64 %1
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(argmem: read)
define i1 @"Str.String.isEmpty(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #15 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp = icmp eq i64 %1, 0
  ret i1 %eqtmp
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(argmem: read)
define nonnull ptr @"Str.String.cstr(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #15 {
entry:
  %0 = load ptr, ptr %this, align 8
  %eqtmp = icmp eq ptr %0, null
  %spec.select = select i1 %eqtmp, ptr @utf8str.17, ptr %0
  ret ptr %spec.select
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.operator==(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %other) local_unnamed_addr #16 {
entry:
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont4, label %err.propagate

common.ret:                                       ; preds = %err.cont4, %err.propagate
  %common.ret.op = phi i1 [ false, %err.propagate ], [ %eqtmp, %err.cont4 ]
  ret i1 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont4:                                        ; preds = %entry
  %0 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  %1 = tail call i32 @strcmp(ptr noundef nonnull dereferenceable(1) %spec.select.i, ptr noundef nonnull dereferenceable(1) %other)
  %eqtmp = icmp eq i32 %1, 0
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none)
define i8 @"Str.String.operator[](Str.String*,UInt64)"(ptr nofree readonly captures(none) %this, i64 %i) local_unnamed_addr #17 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ugetmp.not = icmp ult i64 %i, %1
  br i1 %ugetmp.not, label %ifcont, label %common.ret

common.ret:                                       ; preds = %entry, %ifcont
  %common.ret.op = phi i8 [ %load.index, %ifcont ], [ 0, %entry ]
  ret i8 %common.ret.op

ifcont:                                           ; preds = %entry
  %2 = load ptr, ptr %this, align 8
  %index.ptr = getelementptr i8, ptr %2, i64 %i
  %load.index = load i8, ptr %index.ptr, align 1
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(write, argmem: readwrite, inaccessiblemem: none, target_mem: none)
define noundef i1 @"Str.String.operator[]=(Str.String*,UInt64,Char)"(ptr nofree readonly captures(none) %this, i64 %i, i8 %c) local_unnamed_addr #14 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ugetmp.not = icmp ult i64 %i, %1
  br i1 %ugetmp.not, label %ifcont, label %common.ret

common.ret:                                       ; preds = %entry, %ifcont
  ret i1 %ugetmp.not

ifcont:                                           ; preds = %entry
  %2 = load ptr, ptr %this, align 8
  %index.ptr = getelementptr i8, ptr %2, i64 %i
  store i8 %c, ptr %index.ptr, align 1
  br label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define void @"Str.String.operator+=(Str.String*,Char*)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %src) local_unnamed_addr #13 {
entry:
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %entry
  %0 = tail call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %src)
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %2 = load i64, ptr %1, align 8
  %addtmp.i.i = add i64 %2, %0
  %3 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp.i.i)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont.i.i, label %err.propagate

err.cont.i.i:                                     ; preds = %err.cont.i
  br i1 %3, label %ifcont.i.i, label %common.ret

ifcont.i.i:                                       ; preds = %err.cont.i.i
  %4 = load ptr, ptr %this, align 8
  %5 = load i64, ptr %1, align 8
  %ref.index.i.i = getelementptr i8, ptr %4, i64 %5
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i, ptr nonnull readonly align 1 %src, i64 %0, i1 false)
  %err.flag2.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i = icmp eq i8 %err.flag2.i.i, 0
  br i1 %err.raised3.not.i.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", label %err.propagate

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i": ; preds = %ifcont.i.i
  %6 = load i64, ptr %1, align 8
  %addtmp7.i.i = add i64 %6, %0
  store i64 %addtmp7.i.i, ptr %1, align 8
  %7 = load ptr, ptr %this, align 8
  %index.ptr.i.i = getelementptr i8, ptr %7, i64 %addtmp7.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  %err.flag2.pr.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.pr.i, 0
  br i1 %err.raised3.not.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %err.cont.i.i, %err.propagate
  ret void

err.propagate:                                    ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %ifcont.i.i, %err.cont.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.set(Str.String*,Char*)"(ptr nofree captures(none) initializes((8, 16)) %this, ptr nofree readonly captures(none) %src) local_unnamed_addr #13 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  store i64 0, ptr %0, align 8
  %1 = load ptr, ptr %this, align 8
  %netmp.not.i = icmp eq ptr %1, null
  br i1 %netmp.not.i, label %"Str.String.clear(Str.String*).exit", label %then.i

then.i:                                           ; preds = %entry
  store i8 0, ptr %1, align 1
  br label %"Str.String.clear(Str.String*).exit"

"Str.String.clear(Str.String*).exit":             ; preds = %entry, %then.i
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont.i, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont.i, %ifcont.i.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %"Str.String.clear(Str.String*).exit"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %err.cont.i.i
  %common.ret.op = phi i1 [ false, %err.cont.i.i ], [ true, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i" ], [ false, %common.ret.sink.split ]
  ret i1 %common.ret.op

err.cont.i:                                       ; preds = %"Str.String.clear(Str.String*).exit"
  %2 = tail call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %src)
  %3 = load i64, ptr %0, align 8
  %addtmp.i.i = add i64 %3, %2
  %4 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %this, i64 %addtmp.i.i)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont.i.i, label %common.ret.sink.split

err.cont.i.i:                                     ; preds = %err.cont.i
  br i1 %4, label %ifcont.i.i, label %common.ret

ifcont.i.i:                                       ; preds = %err.cont.i.i
  %5 = load ptr, ptr %this, align 8
  %6 = load i64, ptr %0, align 8
  %ref.index.i.i = getelementptr i8, ptr %5, i64 %6
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i, ptr nonnull readonly align 1 %src, i64 %2, i1 false)
  %err.flag2.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i = icmp eq i8 %err.flag2.i.i, 0
  br i1 %err.raised3.not.i.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", label %common.ret.sink.split

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i": ; preds = %ifcont.i.i
  %7 = load i64, ptr %0, align 8
  %addtmp7.i.i = add i64 %7, %2
  store i64 %addtmp7.i.i, ptr %0, align 8
  %8 = load ptr, ptr %this, align 8
  %index.ptr.i.i = getelementptr i8, ptr %8, i64 %addtmp7.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  %err.flag2.pr.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.pr.i, 0
  br i1 %err.raised3.not.i, label %common.ret, label %common.ret.sink.split
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.appendN(Str.String*,Char*,UInt64)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %src, i64 %n) local_unnamed_addr #13 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %addtmp = add i64 %1, %n
  %2 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %err.cont5, %err.propagate4, %err.propagate
  %common.ret.op = phi i1 [ false, %err.propagate ], [ true, %err.cont5 ], [ false, %err.propagate4 ], [ false, %err.cont ]
  ret i1 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %entry
  br i1 %2, label %ifcont, label %common.ret

ifcont:                                           ; preds = %err.cont
  %3 = load ptr, ptr %this, align 8
  %4 = load i64, ptr %0, align 8
  %ref.index = getelementptr i8, ptr %3, i64 %4
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index, ptr align 1 %src, i64 %n, i1 false)
  %err.flag2 = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not = icmp eq i8 %err.flag2, 0
  br i1 %err.raised3.not, label %err.cont5, label %err.propagate4

err.propagate4:                                   ; preds = %ifcont
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont5:                                        ; preds = %ifcont
  %5 = load i64, ptr %0, align 8
  %addtmp7 = add i64 %5, %n
  store i64 %addtmp7, ptr %0, align 8
  %6 = load ptr, ptr %this, align 8
  %index.ptr = getelementptr i8, ptr %6, i64 %addtmp7
  store i8 0, ptr %index.ptr, align 1
  br label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.append(Str.String*,Char*)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %src) local_unnamed_addr #13 {
entry:
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit", %err.cont, %ifcont.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  %common.ret.op = phi i1 [ true, %"Str.String.appendN(Str.String*,Char*,UInt64).exit" ], [ false, %err.cont.i ], [ false, %common.ret.sink.split ]
  ret i1 %common.ret.op

err.cont:                                         ; preds = %entry
  %0 = tail call i64 @strlen(ptr noundef nonnull dereferenceable(1) %src)
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %2 = load i64, ptr %1, align 8
  %addtmp.i = add i64 %2, %0
  %3 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp.i)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %common.ret.sink.split

err.cont.i:                                       ; preds = %err.cont
  br i1 %3, label %ifcont.i, label %common.ret

ifcont.i:                                         ; preds = %err.cont.i
  %4 = load ptr, ptr %this, align 8
  %5 = load i64, ptr %1, align 8
  %ref.index.i = getelementptr i8, ptr %4, i64 %5
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %src, i64 %0, i1 false)
  %err.flag2.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.i, 0
  br i1 %err.raised3.not.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit", label %common.ret.sink.split

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %ifcont.i
  %6 = load i64, ptr %1, align 8
  %addtmp7.i = add i64 %6, %0
  store i64 %addtmp7.i, ptr %1, align 8
  %7 = load ptr, ptr %this, align 8
  %index.ptr.i = getelementptr i8, ptr %7, i64 %addtmp7.i
  store i8 0, ptr %index.ptr.i, align 1
  %err.flag2.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not = icmp eq i8 %err.flag2.pr, 0
  br i1 %err.raised3.not, label %common.ret, label %common.ret.sink.split
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.appendString(Str.String*,Str.String*)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %other) local_unnamed_addr #13 {
entry:
  %0 = load ptr, ptr %other, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit", %err.cont, %ifcont.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  %common.ret.op = phi i1 [ true, %"Str.String.appendN(Str.String*,Char*,UInt64).exit" ], [ false, %err.cont.i ], [ false, %common.ret.sink.split ]
  ret i1 %common.ret.op

err.cont:                                         ; preds = %entry
  %1 = getelementptr inbounds nuw i8, ptr %other, i64 8
  %2 = load i64, ptr %1, align 8
  %3 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %4 = load i64, ptr %3, align 8
  %addtmp.i = add i64 %4, %2
  %5 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp.i)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %common.ret.sink.split

err.cont.i:                                       ; preds = %err.cont
  br i1 %5, label %ifcont.i, label %common.ret

ifcont.i:                                         ; preds = %err.cont.i
  %6 = load ptr, ptr %this, align 8
  %7 = load i64, ptr %3, align 8
  %ref.index.i = getelementptr i8, ptr %6, i64 %7
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %spec.select.i, i64 %2, i1 false)
  %err.flag2.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.i, 0
  br i1 %err.raised3.not.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit", label %common.ret.sink.split

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %ifcont.i
  %8 = load i64, ptr %3, align 8
  %addtmp7.i = add i64 %8, %2
  store i64 %addtmp7.i, ptr %3, align 8
  %9 = load ptr, ptr %this, align 8
  %index.ptr.i = getelementptr i8, ptr %9, i64 %addtmp7.i
  store i8 0, ptr %index.ptr.i, align 1
  %err.flag1.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not = icmp eq i8 %err.flag1.pr, 0
  br i1 %err.raised2.not, label %common.ret, label %common.ret.sink.split
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.appendChar(Str.String*,Char)"(ptr nofree captures(none) %this, i8 %c) local_unnamed_addr #13 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %addtmp = add i64 %1, 1
  %2 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %ifcont, %err.propagate
  %common.ret.op = phi i1 [ false, %err.propagate ], [ true, %ifcont ], [ false, %err.cont ]
  ret i1 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %entry
  br i1 %2, label %ifcont, label %common.ret

ifcont:                                           ; preds = %err.cont
  %3 = load ptr, ptr %this, align 8
  %4 = load i64, ptr %0, align 8
  %index.ptr = getelementptr i8, ptr %3, i64 %4
  store i8 %c, ptr %index.ptr, align 1
  %5 = load i64, ptr %0, align 8
  %addtmp1 = add i64 %5, 1
  store i64 %addtmp1, ptr %0, align 8
  %6 = load ptr, ptr %this, align 8
  %index.ptr2 = getelementptr i8, ptr %6, i64 %addtmp1
  store i8 0, ptr %index.ptr2, align 1
  br label %common.ret
}

; Function Attrs: nounwind
define noundef i1 @"Str.String.appendInt(Str.String*,Int64)"(ptr nofree captures(none) %this, i64 %v) local_unnamed_addr #18 {
entry:
  %tmp = alloca [32 x i8], align 1
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(32) %tmp, i8 0, i64 32, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp, i64 32, ptr nonnull @utf8str.18, i64 %v)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont.i, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont.i, %ifcont.i.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %err.cont.i.i
  %common.ret.op = phi i1 [ false, %err.cont.i.i ], [ true, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i" ], [ false, %common.ret.sink.split ]
  ret i1 %common.ret.op

err.cont.i:                                       ; preds = %entry
  %1 = call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %tmp)
  %2 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %3 = load i64, ptr %2, align 8
  %addtmp.i.i = add i64 %3, %1
  %4 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp.i.i)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont.i.i, label %common.ret.sink.split

err.cont.i.i:                                     ; preds = %err.cont.i
  br i1 %4, label %ifcont.i.i, label %common.ret

ifcont.i.i:                                       ; preds = %err.cont.i.i
  %5 = load ptr, ptr %this, align 8
  %6 = load i64, ptr %2, align 8
  %ref.index.i.i = getelementptr i8, ptr %5, i64 %6
  call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i, ptr nonnull readonly align 1 %tmp, i64 %1, i1 false)
  %err.flag2.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i = icmp eq i8 %err.flag2.i.i, 0
  br i1 %err.raised3.not.i.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", label %common.ret.sink.split

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i": ; preds = %ifcont.i.i
  %7 = load i64, ptr %2, align 8
  %addtmp7.i.i = add i64 %7, %1
  store i64 %addtmp7.i.i, ptr %2, align 8
  %8 = load ptr, ptr %this, align 8
  %index.ptr.i.i = getelementptr i8, ptr %8, i64 %addtmp7.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  %err.flag2.pr.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.pr.i, 0
  br i1 %err.raised3.not.i, label %common.ret, label %common.ret.sink.split
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.clone(Str.String*,Str.String*)"(ptr nofree readonly captures(none) %this, ptr nofree captures(none) initializes((8, 16)) %out) local_unnamed_addr #13 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %out, i64 8
  store i64 0, ptr %0, align 8
  %1 = load ptr, ptr %out, align 8
  %netmp.not.i = icmp eq ptr %1, null
  br i1 %netmp.not.i, label %"Str.String.clear(Str.String*).exit", label %then.i

then.i:                                           ; preds = %entry
  store i8 0, ptr %1, align 1
  br label %"Str.String.clear(Str.String*).exit"

"Str.String.clear(Str.String*).exit":             ; preds = %entry, %then.i
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont5, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit", %err.cont5, %ifcont.i, %"Str.String.clear(Str.String*).exit"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  %common.ret.op = phi i1 [ false, %err.cont.i ], [ true, %"Str.String.appendN(Str.String*,Char*,UInt64).exit" ], [ false, %common.ret.sink.split ]
  ret i1 %common.ret.op

err.cont5:                                        ; preds = %"Str.String.clear(Str.String*).exit"
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %2, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %2
  %3 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %4 = load i64, ptr %3, align 8
  %5 = load i64, ptr %0, align 8
  %addtmp.i = add i64 %5, %4
  %6 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %addtmp.i)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %common.ret.sink.split

err.cont.i:                                       ; preds = %err.cont5
  br i1 %6, label %ifcont.i, label %common.ret

ifcont.i:                                         ; preds = %err.cont.i
  %7 = load ptr, ptr %out, align 8
  %8 = load i64, ptr %0, align 8
  %ref.index.i = getelementptr i8, ptr %7, i64 %8
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %spec.select.i, i64 %4, i1 false)
  %err.flag2.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.i, 0
  br i1 %err.raised3.not.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit", label %common.ret.sink.split

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %ifcont.i
  %9 = load i64, ptr %0, align 8
  %addtmp7.i = add i64 %9, %4
  store i64 %addtmp7.i, ptr %0, align 8
  %10 = load ptr, ptr %out, align 8
  %index.ptr.i = getelementptr i8, ptr %10, i64 %addtmp7.i
  store i8 0, ptr %index.ptr.i, align 1
  %err.flag6.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised7.not = icmp eq i8 %err.flag6.pr, 0
  br i1 %err.raised7.not, label %common.ret, label %common.ret.sink.split
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.equals(Str.String*,Str.String*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %other) local_unnamed_addr #16 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %2 = getelementptr inbounds nuw i8, ptr %other, i64 8
  %3 = load i64, ptr %2, align 8
  %netmp.not = icmp eq i64 %1, %3
  br i1 %netmp.not, label %ifcont, label %common.ret

common.ret:                                       ; preds = %entry, %err.cont8, %err.propagate
  %common.ret.op = phi i1 [ %eqtmp, %err.cont8 ], [ false, %err.propagate ], [ false, %entry ]
  ret i1 %common.ret.op

ifcont:                                           ; preds = %entry
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont8, label %err.propagate

err.propagate:                                    ; preds = %ifcont
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont8:                                        ; preds = %ifcont
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %4, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %4
  %5 = load ptr, ptr %other, align 8
  %eqtmp.i9 = icmp eq ptr %5, null
  %spec.select.i10 = select i1 %eqtmp.i9, ptr @utf8str.17, ptr %5
  %6 = tail call i32 @memcmp(ptr nonnull %spec.select.i, ptr nonnull %spec.select.i10, i64 %1)
  %eqtmp = icmp eq i32 %6, 0
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.equalsC(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %s) local_unnamed_addr #16 {
entry:
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont4, label %err.propagate

common.ret:                                       ; preds = %err.cont4, %err.propagate
  %common.ret.op = phi i1 [ false, %err.propagate ], [ %eqtmp, %err.cont4 ]
  ret i1 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont4:                                        ; preds = %entry
  %0 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  %1 = tail call i32 @strcmp(ptr noundef nonnull dereferenceable(1) %spec.select.i, ptr noundef nonnull dereferenceable(1) %s)
  %eqtmp = icmp eq i32 %1, 0
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.startsWith(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %prefix) local_unnamed_addr #16 {
entry:
  %0 = tail call i64 @strlen(ptr noundef nonnull dereferenceable(1) %prefix)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %err.cont10, %err.propagate
  %common.ret.op = phi i1 [ false, %err.propagate ], [ %eqtmp, %err.cont10 ], [ false, %err.cont ]
  ret i1 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %entry
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %2 = load i64, ptr %1, align 8
  %ugttmp = icmp ugt i64 %0, %2
  br i1 %ugttmp, label %common.ret, label %err.cont10

err.cont10:                                       ; preds = %err.cont
  %3 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %3, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %3
  %4 = tail call i32 @memcmp(ptr nonnull %spec.select.i, ptr nonnull %prefix, i64 %0)
  %eqtmp = icmp eq i32 %4, 0
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.endsWith(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %suffix) local_unnamed_addr #16 {
entry:
  %0 = tail call i64 @strlen(ptr noundef nonnull dereferenceable(1) %suffix)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %err.cont7, %err.propagate
  %common.ret.op = phi i1 [ false, %err.propagate ], [ %eqtmp, %err.cont7 ], [ false, %err.cont ]
  ret i1 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %entry
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %2 = load i64, ptr %1, align 8
  %ugttmp = icmp ugt i64 %0, %2
  br i1 %ugttmp, label %common.ret, label %err.cont7

err.cont7:                                        ; preds = %err.cont
  %3 = load ptr, ptr %this, align 8
  %subtmp = sub nuw i64 %2, %0
  %ref.index = getelementptr i8, ptr %3, i64 %subtmp
  %4 = tail call i32 @memcmp(ptr %ref.index, ptr nonnull %suffix, i64 %0)
  %eqtmp = icmp eq i32 %4, 0
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define i64 @"Str.String.indexOf(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %needle) local_unnamed_addr #16 {
entry:
  %0 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %err.cont9, %err.propagate
  %common.ret.op = phi i64 [ 0, %err.propagate ], [ -1, %err.cont ], [ %subtmp, %err.cont9 ]
  ret i64 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %entry
  %1 = tail call ptr @strstr(ptr noundef nonnull dereferenceable(1) %spec.select.i, ptr noundef nonnull dereferenceable(1) %needle)
  %eqtmp = icmp eq ptr %1, null
  br i1 %eqtmp, label %common.ret, label %err.cont9

err.cont9:                                        ; preds = %err.cont
  %ptrtoint = ptrtoint ptr %1 to i64
  %ptrtoint10 = ptrtoint ptr %spec.select.i to i64
  %subtmp = sub i64 %ptrtoint, %ptrtoint10
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.contains(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %needle) local_unnamed_addr #16 {
entry:
  %0 = load ptr, ptr %this, align 8
  %eqtmp.i.i = icmp eq ptr %0, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.17, ptr %0
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %entry
  %1 = tail call ptr @strstr(ptr noundef nonnull dereferenceable(1) %spec.select.i.i, ptr noundef nonnull readonly dereferenceable(1) %needle)
  %eqtmp.i = icmp eq ptr %1, null
  br i1 %eqtmp.i, label %common.ret, label %"Str.String.indexOf(Str.String*,Char*).exit"

"Str.String.indexOf(Str.String*,Char*).exit":     ; preds = %err.cont.i
  %ptrtoint.i = ptrtoint ptr %1 to i64
  %ptrtoint10.i = ptrtoint ptr %spec.select.i.i to i64
  %subtmp.i = sub i64 %ptrtoint.i, %ptrtoint10.i
  %2 = icmp sgt i64 %subtmp.i, -1
  br label %common.ret

common.ret:                                       ; preds = %err.cont.i, %"Str.String.indexOf(Str.String*,Char*).exit", %err.propagate
  %common.ret.op = phi i1 [ false, %err.propagate ], [ %2, %"Str.String.indexOf(Str.String*,Char*).exit" ], [ false, %err.cont.i ]
  ret i1 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*)"(ptr nofree readonly captures(none) %this, i64 %start, i64 %count, ptr nofree captures(none) %out) local_unnamed_addr #13 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ugttmp = icmp ugt i64 %start, %1
  br i1 %ugttmp, label %common.ret, label %ifcont

common.ret.sink.split:                            ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit", %err.cont, %ifcont.i, %"Str.String.clear(Str.String*).exit"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit", %entry
  %common.ret.op = phi i1 [ false, %entry ], [ true, %"Str.String.appendN(Str.String*,Char*,UInt64).exit" ], [ false, %err.cont.i ], [ false, %common.ret.sink.split ]
  ret i1 %common.ret.op

ifcont:                                           ; preds = %entry
  %addtmp = add i64 %count, %start
  %ugttmp2 = icmp ugt i64 %addtmp, %1
  %subtmp = sub nuw i64 %1, %start
  %spec.select = select i1 %ugttmp2, i64 %subtmp, i64 %count
  %2 = getelementptr inbounds nuw i8, ptr %out, i64 8
  store i64 0, ptr %2, align 8
  %3 = load ptr, ptr %out, align 8
  %netmp.not.i = icmp eq ptr %3, null
  br i1 %netmp.not.i, label %"Str.String.clear(Str.String*).exit", label %then.i

then.i:                                           ; preds = %ifcont
  store i8 0, ptr %3, align 1
  br label %"Str.String.clear(Str.String*).exit"

"Str.String.clear(Str.String*).exit":             ; preds = %ifcont, %then.i
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

err.cont:                                         ; preds = %"Str.String.clear(Str.String*).exit"
  %4 = load ptr, ptr %this, align 8
  %ref.index = getelementptr i8, ptr %4, i64 %start
  %5 = load i64, ptr %2, align 8
  %addtmp.i = add i64 %5, %spec.select
  %6 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %addtmp.i)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %common.ret.sink.split

err.cont.i:                                       ; preds = %err.cont
  br i1 %6, label %ifcont.i, label %common.ret

ifcont.i:                                         ; preds = %err.cont.i
  %7 = load ptr, ptr %out, align 8
  %8 = load i64, ptr %2, align 8
  %ref.index.i = getelementptr i8, ptr %7, i64 %8
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr readonly align 1 %ref.index, i64 %spec.select, i1 false)
  %err.flag2.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.i, 0
  br i1 %err.raised3.not.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit", label %common.ret.sink.split

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %ifcont.i
  %9 = load i64, ptr %2, align 8
  %addtmp7.i = add i64 %9, %spec.select
  store i64 %addtmp7.i, ptr %2, align 8
  %10 = load ptr, ptr %out, align 8
  %index.ptr.i = getelementptr i8, ptr %10, i64 %addtmp7.i
  store i8 0, ptr %index.ptr.i, align 1
  %err.flag10.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised11.not = icmp eq i8 %err.flag10.pr, 0
  br i1 %err.raised11.not, label %common.ret, label %common.ret.sink.split
}

; Function Attrs: mustprogress nofree norecurse nounwind willreturn
define noundef i1 @"Str.String.parseInt(Str.String*,Int64*)"(ptr nofree readonly captures(none) %this, ptr nofree writeonly captures(none) %out) local_unnamed_addr #19 {
entry:
  %end = alloca ptr, align 8
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp = icmp eq i64 %1, 0
  br i1 %eqtmp, label %common.ret, label %ifcont

common.ret:                                       ; preds = %ifcont12, %err.cont8, %entry, %ifcont15, %err.propagate3, %err.propagate
  %common.ret.op = phi i1 [ true, %ifcont15 ], [ false, %err.propagate ], [ false, %err.propagate3 ], [ false, %ifcont12 ], [ false, %entry ], [ false, %err.cont8 ]
  ret i1 %common.ret.op

ifcont:                                           ; preds = %entry
  store ptr null, ptr %end, align 8
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

err.propagate:                                    ; preds = %ifcont
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %ifcont
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %2, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %2
  %3 = call i64 @strtoll(ptr nonnull %spec.select.i, ptr nonnull %end, i32 10)
  %err.flag1 = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not = icmp eq i8 %err.flag1, 0
  br i1 %err.raised2.not, label %err.cont8, label %err.propagate3

err.propagate3:                                   ; preds = %err.cont
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont8:                                        ; preds = %err.cont
  %end.val = load ptr, ptr %end, align 8
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i16 = icmp eq ptr %4, null
  %spec.select.i17 = select i1 %eqtmp.i16, ptr @utf8str.17, ptr %4
  %eqtmp9 = icmp eq ptr %end.val, %spec.select.i17
  br i1 %eqtmp9, label %common.ret, label %ifcont12

ifcont12:                                         ; preds = %err.cont8
  %load.deref = load i8, ptr %end.val, align 1
  %netmp.not = icmp eq i8 %load.deref, 0
  br i1 %netmp.not, label %ifcont15, label %common.ret

ifcont15:                                         ; preds = %ifcont12
  store i64 %3, ptr %out, align 8
  br label %common.ret
}

; Function Attrs: nofree norecurse nosync nounwind memory(readwrite, inaccessiblemem: none, target_mem: none)
define void @"Str.String.trim(Str.String*)"(ptr nofree captures(none) %this) local_unnamed_addr #20 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ulttmp67.not = icmp eq i64 %1, 0
  br i1 %ulttmp67.not, label %while.end.while.end22_crit_edge, label %sc.rhs.lr.ph

sc.rhs.lr.ph:                                     ; preds = %entry
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %sc.rhs.lr.ph.split, label %err.propagate

sc.rhs.lr.ph.split:                               ; preds = %sc.rhs.lr.ph
  %2 = load ptr, ptr %this, align 8
  br label %sc.rhs

sc.rhs:                                           ; preds = %sc.rhs.lr.ph.split, %while.body
  %start.068 = phi i64 [ 0, %sc.rhs.lr.ph.split ], [ %addtmp, %while.body ]
  %index.ptr = getelementptr i8, ptr %2, i64 %start.068
  %load.index = load i8, ptr %index.ptr, align 1
  switch i8 %load.index, label %while.end [
    i8 32, label %while.body
    i8 13, label %while.body
    i8 10, label %while.body
    i8 9, label %while.body
  ]

common.ret:                                       ; preds = %ifcont, %then41, %err.propagate38, %err.propagate14, %err.propagate
  ret void

err.propagate:                                    ; preds = %sc.rhs.lr.ph
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

while.body:                                       ; preds = %sc.rhs, %sc.rhs, %sc.rhs, %sc.rhs
  %addtmp = add nuw i64 %start.068, 1
  %exitcond.not = icmp eq i64 %addtmp, %1
  br i1 %exitcond.not, label %while.end.while.end22_crit_edge, label %sc.rhs

while.end:                                        ; preds = %sc.rhs
  %ugttmp72 = icmp ugt i64 %1, %start.068
  br i1 %ugttmp72, label %sc.rhs6.lr.ph, label %while.end.while.end22_crit_edge

while.end.while.end22_crit_edge:                  ; preds = %while.body, %entry, %while.end
  %start.0.lcssa82 = phi i64 [ %start.068, %while.end ], [ 0, %entry ], [ %1, %while.body ]
  %.pre76.pre = load ptr, ptr %this, align 8
  br label %while.end22

sc.rhs6.lr.ph:                                    ; preds = %while.end
  %err.flag12 = load i8, ptr @__omni_err_flag, align 1
  %err.raised13.not = icmp eq i8 %err.flag12, 0
  br i1 %err.raised13.not, label %sc.rhs6.lr.ph.split, label %err.propagate14

sc.rhs6.lr.ph.split:                              ; preds = %sc.rhs6.lr.ph
  %3 = load ptr, ptr %this, align 8
  br label %sc.rhs6

sc.rhs6:                                          ; preds = %sc.rhs6.lr.ph.split, %while.body19
  %end.073 = phi i64 [ %1, %sc.rhs6.lr.ph.split ], [ %subtmp21, %while.body19 ]
  %4 = getelementptr i8, ptr %3, i64 %end.073
  %index.ptr9 = getelementptr i8, ptr %4, i64 -1
  %load.index10 = load i8, ptr %index.ptr9, align 1
  switch i8 %load.index10, label %while.end22 [
    i8 32, label %while.body19
    i8 13, label %while.body19
    i8 10, label %while.body19
    i8 9, label %while.body19
  ]

err.propagate14:                                  ; preds = %sc.rhs6.lr.ph
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

while.body19:                                     ; preds = %sc.rhs6, %sc.rhs6, %sc.rhs6, %sc.rhs6
  %subtmp21 = add i64 %end.073, -1
  %ugttmp = icmp ugt i64 %subtmp21, %start.068
  br i1 %ugttmp, label %sc.rhs6, label %then41

while.end22:                                      ; preds = %sc.rhs6, %while.end.while.end22_crit_edge
  %start.0.lcssa81 = phi i64 [ %start.0.lcssa82, %while.end.while.end22_crit_edge ], [ %start.068, %sc.rhs6 ]
  %.pre76 = phi ptr [ %.pre76.pre, %while.end.while.end22_crit_edge ], [ %3, %sc.rhs6 ]
  %end.0.lcssa = phi i64 [ %1, %while.end.while.end22_crit_edge ], [ %end.073, %sc.rhs6 ]
  %subtmp25 = sub i64 %end.0.lcssa, %start.0.lcssa81
  %ugttmp27 = icmp ne i64 %start.0.lcssa81, 0
  %ugttmp31 = icmp ne i64 %end.0.lcssa, %start.0.lcssa81
  %landtmp33 = and i1 %ugttmp27, %ugttmp31
  br i1 %landtmp33, label %then, label %ifcont

then:                                             ; preds = %while.end22
  %ref.index = getelementptr i8, ptr %.pre76, i64 %start.0.lcssa81
  tail call void @llvm.memmove.p0.p0.i64(ptr align 1 %.pre76, ptr align 1 %ref.index, i64 %subtmp25, i1 false)
  %err.flag36 = load i8, ptr @__omni_err_flag, align 1
  %err.raised37.not = icmp eq i8 %err.flag36, 0
  br i1 %err.raised37.not, label %then.ifcont_crit_edge, label %err.propagate38

then.ifcont_crit_edge:                            ; preds = %then
  %.pre = load ptr, ptr %this, align 8
  br label %ifcont

err.propagate38:                                  ; preds = %then
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

ifcont:                                           ; preds = %then.ifcont_crit_edge, %while.end22
  %5 = phi ptr [ %.pre, %then.ifcont_crit_edge ], [ %.pre76, %while.end22 ]
  %netmp.not = icmp eq ptr %5, null
  br i1 %netmp.not, label %common.ret, label %then41

then41:                                           ; preds = %while.body19, %ifcont
  %6 = phi ptr [ %5, %ifcont ], [ %3, %while.body19 ]
  %subtmp259093 = phi i64 [ %subtmp25, %ifcont ], [ 0, %while.body19 ]
  store i64 %subtmp259093, ptr %0, align 8
  %index.ptr44 = getelementptr i8, ptr %6, i64 %subtmp259093
  store i8 0, ptr %index.ptr44, align 1
  br label %common.ret
}

define void @"Str.String.toUpper(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ulttmp9.not = icmp eq i64 %1, 0
  br i1 %ulttmp9.not, label %common.ret, label %for.body

for.body:                                         ; preds = %entry, %err.cont
  %i.010 = phi i64 [ %incdec, %err.cont ], [ 0, %entry ]
  %2 = load ptr, ptr %this, align 8
  %index.ptr = getelementptr i8, ptr %2, i64 %i.010
  %load.index = load i8, ptr %index.ptr, align 1
  %int.cast = sext i8 %load.index to i32
  %3 = tail call i32 @toupper(i32 %int.cast)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %for.body
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %for.body
  %int.cast4 = trunc i32 %3 to i8
  store i8 %int.cast4, ptr %index.ptr, align 1
  %incdec = add nuw i64 %i.010, 1
  %4 = load i64, ptr %0, align 8
  %ulttmp = icmp ult i64 %incdec, %4
  br i1 %ulttmp, label %for.body, label %common.ret
}

define void @"Str.String.toLower(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ulttmp9.not = icmp eq i64 %1, 0
  br i1 %ulttmp9.not, label %common.ret, label %for.body

for.body:                                         ; preds = %entry, %err.cont
  %i.010 = phi i64 [ %incdec, %err.cont ], [ 0, %entry ]
  %2 = load ptr, ptr %this, align 8
  %index.ptr = getelementptr i8, ptr %2, i64 %i.010
  %load.index = load i8, ptr %index.ptr, align 1
  %int.cast = sext i8 %load.index to i32
  %3 = tail call i32 @tolower(i32 %int.cast)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %for.body
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %for.body
  %int.cast4 = trunc i32 %3 to i8
  store i8 %int.cast4, ptr %index.ptr, align 1
  %incdec = add nuw i64 %i.010, 1
  %4 = load i64, ptr %0, align 8
  %ulttmp = icmp ult i64 %incdec, %4
  br i1 %ulttmp, label %for.body, label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.replace(Str.String*,Char*,Char*)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %find, ptr nofree readonly captures(none) %with) local_unnamed_addr #13 {
entry:
  %result = alloca %Str.String, align 8
  %0 = tail call i64 @strlen(ptr noundef nonnull dereferenceable(1) %find)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %ifcont55, %err.propagate53, %then41, %err.propagate31, %err.propagate24, %err.propagate16, %err.propagate
  %common.ret.op = phi i1 [ false, %err.propagate ], [ true, %ifcont55 ], [ false, %err.cont ], [ false, %err.propagate53 ], [ false, %err.propagate16 ], [ false, %err.propagate24 ], [ false, %err.propagate31 ], [ false, %then41 ]
  ret i1 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %entry
  %eqtmp = icmp eq i64 %0, 0
  br i1 %eqtmp, label %common.ret, label %ifcont

ifcont:                                           ; preds = %err.cont
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %result, i64 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %result, i64 24
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %result, i8 0, i64 24, i1 false)
  %2 = load ptr, ptr %1, align 8
  store ptr %2, ptr %.fca.3.gep, align 8
  %3 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %3, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %3
  %4 = tail call ptr @strstr(ptr noundef nonnull dereferenceable(1) %spec.select.i, ptr noundef nonnull dereferenceable(1) %find)
  %eqtmp10.not151 = icmp eq ptr %4, null
  br i1 %eqtmp10.not151, label %err.cont.i, label %else

err.cont.i:                                       ; preds = %ifcont36, %ifcont
  %cur.0120.lcssa = phi ptr [ %spec.select.i, %ifcont ], [ %ref.index, %ifcont36 ]
  %5 = tail call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %cur.0120.lcssa)
  %6 = load i64, ptr %.fca.1.gep, align 8
  %addtmp.i.i = add i64 %6, %5
  %7 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %result, i64 %addtmp.i.i)
  %err.flag.i.i72 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i73 = icmp eq i8 %err.flag.i.i72, 0
  br i1 %err.raised.not.i.i73, label %err.cont.i.i, label %err.propagate16

err.cont.i.i:                                     ; preds = %err.cont.i
  br i1 %7, label %ifcont.i.i, label %then41

ifcont.i.i:                                       ; preds = %err.cont.i.i
  %8 = load ptr, ptr %result, align 8
  %9 = load i64, ptr %.fca.1.gep, align 8
  %ref.index.i.i = getelementptr i8, ptr %8, i64 %9
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i, ptr nonnull readonly align 1 %cur.0120.lcssa, i64 %5, i1 false)
  %err.flag2.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i = icmp eq i8 %err.flag2.i.i, 0
  br i1 %err.raised3.not.i.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", label %err.propagate16

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i": ; preds = %ifcont.i.i
  %addtmp7.i.i = add i64 %9, %5
  store i64 %addtmp7.i.i, ptr %.fca.1.gep, align 8
  %index.ptr.i.i = getelementptr i8, ptr %8, i64 %addtmp7.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  %err.flag2.pr.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.pr.i, 0
  br i1 %err.raised3.not.i, label %ifcont42, label %err.propagate16

err.propagate16:                                  ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %ifcont.i.i, %err.cont.i
  store i8 0, ptr @__omni_err_flag, align 1
  call void @"Str.String.destructor(Str.String*)"(ptr nonnull %result)
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

else:                                             ; preds = %ifcont, %ifcont36
  %10 = phi ptr [ %19, %ifcont36 ], [ %4, %ifcont ]
  %cur.0120152 = phi ptr [ %ref.index, %ifcont36 ], [ %spec.select.i, %ifcont ]
  %ptrtoint = ptrtoint ptr %10 to i64
  %ptrtoint21 = ptrtoint ptr %cur.0120152 to i64
  %subtmp = sub i64 %ptrtoint, %ptrtoint21
  %11 = load i64, ptr %.fca.1.gep, align 8
  %addtmp.i = add i64 %11, %subtmp
  %12 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %result, i64 %addtmp.i)
  %err.flag.i74 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i75 = icmp eq i8 %err.flag.i74, 0
  br i1 %err.raised.not.i75, label %err.cont.i78, label %err.propagate24

err.cont.i78:                                     ; preds = %else
  br i1 %12, label %ifcont.i, label %then41

ifcont.i:                                         ; preds = %err.cont.i78
  %13 = load ptr, ptr %result, align 8
  %14 = load i64, ptr %.fca.1.gep, align 8
  %ref.index.i = getelementptr i8, ptr %13, i64 %14
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %cur.0120152, i64 %subtmp, i1 false)
  %err.flag2.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i79 = icmp eq i8 %err.flag2.i, 0
  br i1 %err.raised3.not.i79, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit", label %err.propagate24

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %ifcont.i
  %addtmp7.i = add i64 %14, %subtmp
  store i64 %addtmp7.i, ptr %.fca.1.gep, align 8
  %index.ptr.i = getelementptr i8, ptr %13, i64 %addtmp7.i
  store i8 0, ptr %index.ptr.i, align 1
  %err.flag22.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised23.not = icmp eq i8 %err.flag22.pr, 0
  br i1 %err.raised23.not, label %err.cont.i84, label %err.propagate24

err.propagate24:                                  ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit", %ifcont.i, %else
  store i8 0, ptr @__omni_err_flag, align 1
  call void @"Str.String.destructor(Str.String*)"(ptr nonnull %result)
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont.i84:                                     ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  %15 = tail call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %with)
  %addtmp.i.i85 = add i64 %addtmp7.i, %15
  %16 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %result, i64 %addtmp.i.i85)
  %err.flag.i.i86 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i87 = icmp eq i8 %err.flag.i.i86, 0
  br i1 %err.raised.not.i.i87, label %err.cont.i.i88, label %err.propagate31

err.cont.i.i88:                                   ; preds = %err.cont.i84
  br i1 %16, label %ifcont.i.i89, label %then41

ifcont.i.i89:                                     ; preds = %err.cont.i.i88
  %17 = load ptr, ptr %result, align 8
  %18 = load i64, ptr %.fca.1.gep, align 8
  %ref.index.i.i90 = getelementptr i8, ptr %17, i64 %18
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i90, ptr nonnull readonly align 1 %with, i64 %15, i1 false)
  %err.flag2.i.i91 = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i92 = icmp eq i8 %err.flag2.i.i91, 0
  br i1 %err.raised3.not.i.i92, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i93", label %err.propagate31

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i93": ; preds = %ifcont.i.i89
  %addtmp7.i.i94 = add i64 %18, %15
  store i64 %addtmp7.i.i94, ptr %.fca.1.gep, align 8
  %index.ptr.i.i95 = getelementptr i8, ptr %17, i64 %addtmp7.i.i94
  store i8 0, ptr %index.ptr.i.i95, align 1
  %err.flag2.pr.i96 = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i97 = icmp eq i8 %err.flag2.pr.i96, 0
  br i1 %err.raised3.not.i97, label %ifcont36, label %err.propagate31

err.propagate31:                                  ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i93", %ifcont.i.i89, %err.cont.i84
  store i8 0, ptr @__omni_err_flag, align 1
  call void @"Str.String.destructor(Str.String*)"(ptr nonnull %result)
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

ifcont36:                                         ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i93"
  %ref.index = getelementptr i8, ptr %10, i64 %0
  %19 = tail call ptr @strstr(ptr noundef nonnull dereferenceable(1) %ref.index, ptr noundef nonnull dereferenceable(1) %find)
  %eqtmp10.not = icmp eq ptr %19, null
  br i1 %eqtmp10.not, label %err.cont.i, label %else

then41:                                           ; preds = %err.cont.i78, %err.cont.i.i88, %err.cont.i.i
  call void @"Str.String.destructor(Str.String*)"(ptr nonnull %result)
  br label %common.ret

ifcont42:                                         ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i"
  %20 = load ptr, ptr %1, align 8
  %eqtmp43 = icmp eq ptr %20, null
  br i1 %eqtmp43, label %sc.rhs45, label %ifcont55

sc.rhs45:                                         ; preds = %ifcont42
  %21 = load ptr, ptr %this, align 8
  %netmp.not = icmp eq ptr %21, null
  br i1 %netmp.not, label %ifcont55, label %then50

then50:                                           ; preds = %sc.rhs45
  tail call void @free(ptr nonnull %21)
  %err.flag51 = load i8, ptr @__omni_err_flag, align 1
  %err.raised52.not = icmp eq i8 %err.flag51, 0
  br i1 %err.raised52.not, label %ifcont55, label %err.propagate53

err.propagate53:                                  ; preds = %then50
  store i8 0, ptr @__omni_err_flag, align 1
  call void @"Str.String.destructor(Str.String*)"(ptr nonnull %result)
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

ifcont55:                                         ; preds = %ifcont42, %then50, %sc.rhs45
  %22 = load ptr, ptr %result, align 8
  store ptr %22, ptr %this, align 8
  %23 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %24 = load <2 x i64>, ptr %.fca.1.gep, align 8
  store <2 x i64> %24, ptr %23, align 8
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %result, i8 0, i64 24, i1 false)
  call void @"Str.String.destructor(Str.String*)"(ptr nonnull %result)
  br label %common.ret
}

declare i32 @_setmode(i32, i32) local_unnamed_addr

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(none)
define i32 @"add(Int32)"(i32 %x) local_unnamed_addr #0 {
entry:
  %addtmp = add i32 %x, 1
  ret i32 %addtmp
}

define range(i32 0, 2) i32 @main() local_unnamed_addr {
entry:
  %0 = tail call i32 @_setmode(i32 0, i32 32768)
  %1 = tail call i32 @_setmode(i32 1, i32 32768)
  %2 = tail call i32 @_setmode(i32 2, i32 32768)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont4.i, label %uncaught

err.cont4.i:                                      ; preds = %entry
  tail call void @"Console.println(Int64)"(i64 3)
  %err.flag5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not.i = icmp eq i8 %err.flag5.i, 0
  br i1 %err.raised6.not.i, label %common.ret, label %uncaught

common.ret:                                       ; preds = %err.cont4.i, %uncaught
  %common.ret.op = phi i32 [ 1, %uncaught ], [ 0, %err.cont4.i ]
  ret i32 %common.ret.op

uncaught:                                         ; preds = %err.cont4.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  %3 = tail call i32 @_write(i32 2, ptr nonnull @uncaught.msg.20, i32 58)
  br label %common.ret
}

declare i32 @_write(i32, ptr, i32) local_unnamed_addr

define range(i32 0, 2) i32 @main.19() local_unnamed_addr {
entry:
  %0 = tail call i32 @_setmode(i32 0, i32 32768)
  %1 = tail call i32 @_setmode(i32 1, i32 32768)
  %2 = tail call i32 @_setmode(i32 2, i32 32768)
  %3 = load i8, ptr @__omni_err_flag, align 1
  %.not = icmp eq i8 %3, 0
  br i1 %.not, label %common.ret, label %uncaught

common.ret:                                       ; preds = %entry, %uncaught
  %common.ret.op = phi i32 [ 1, %uncaught ], [ 0, %entry ]
  ret i32 %common.ret.op

uncaught:                                         ; preds = %entry
  %4 = tail call i32 @_write(i32 2, ptr nonnull @uncaught.msg.20, i32 58)
  br label %common.ret
}

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: write)
declare void @llvm.memset.p0.i64(ptr writeonly captures(none), i8, i64, i1 immarg) #21

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.memcpy.p0.p0.i64(ptr noalias writeonly captures(none), ptr noalias readonly captures(none), i64, i1 immarg) #22

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.memmove.p0.p0.i64(ptr writeonly captures(none), ptr readonly captures(none), i64, i1 immarg) #22

; Function Attrs: nofree nounwind
declare noundef i64 @fwrite(ptr noundef readonly captures(none), i64 noundef, i64 noundef, ptr noundef captures(none)) local_unnamed_addr #6

; Function Attrs: nofree nounwind
declare noundef i32 @fputc(i32 noundef, ptr noundef captures(none)) local_unnamed_addr #6

; Function Attrs: nocallback nocreateundeforpoison nofree nosync nounwind speculatable willreturn memory(none)
declare i64 @llvm.umax.i64(i64, i64) #23

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.start.p0(ptr captures(none)) #22

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.end.p0(ptr captures(none)) #22

attributes #0 = { mustprogress nofree norecurse nosync nounwind willreturn memory(none) }
attributes #1 = { mustprogress nofree nounwind willreturn allockind("alloc,uninitialized") allocsize(0) memory(inaccessiblemem: readwrite, errnomem: write) "alloc-family"="malloc" }
attributes #2 = { mustprogress nounwind willreturn allockind("free") memory(argmem: readwrite, inaccessiblemem: readwrite) "alloc-family"="malloc" }
attributes #3 = { mustprogress nounwind willreturn allockind("realloc") allocsize(1) memory(argmem: readwrite, inaccessiblemem: readwrite, errnomem: write) "alloc-family"="malloc" }
attributes #4 = { mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: read) }
attributes #5 = { mustprogress nocallback nofree nounwind willreturn }
attributes #6 = { nofree nounwind }
attributes #7 = { mustprogress nofree norecurse nosync nounwind willreturn memory(write, argmem: none, inaccessiblemem: none, target_mem: none) }
attributes #8 = { mustprogress nofree norecurse nosync nounwind willreturn memory(read, argmem: none, inaccessiblemem: none, target_mem: none) }
attributes #9 = { mustprogress nofree nounwind willreturn memory(readwrite, target_mem: none) }
attributes #10 = { mustprogress nofree norecurse nosync nounwind willreturn memory(argmem: write) }
attributes #11 = { nounwind memory(readwrite, target_mem: none) "os.copyctor" }
attributes #12 = { mustprogress nounwind willreturn memory(readwrite, target_mem: none) }
attributes #13 = { nounwind memory(readwrite, target_mem: none) }
attributes #14 = { mustprogress nofree norecurse nosync nounwind willreturn memory(write, argmem: readwrite, inaccessiblemem: none, target_mem: none) }
attributes #15 = { mustprogress nofree norecurse nosync nounwind willreturn memory(argmem: read) }
attributes #16 = { mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none) }
attributes #17 = { mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none) }
attributes #18 = { nounwind }
attributes #19 = { mustprogress nofree norecurse nounwind willreturn }
attributes #20 = { nofree norecurse nosync nounwind memory(readwrite, inaccessiblemem: none, target_mem: none) }
attributes #21 = { nocallback nofree nosync nounwind willreturn memory(argmem: write) }
attributes #22 = { nocallback nofree nosync nounwind willreturn memory(argmem: readwrite) }
attributes #23 = { nocallback nocreateundeforpoison nofree nosync nounwind speculatable willreturn memory(none) }

!llvm.module.flags = !{!0, !1, !2, !3}

!0 = !{i32 2, !"source.file", !"docs\\examples\\test.os"}
!1 = !{i32 2, !"language.standard", !"latest"}
!2 = !{i32 2, !"compile.mode", !"aot"}
!3 = !{i32 2, !"safety.level", i32 0}
!4 = distinct !{!4, !5}
!5 = !{!"llvm.loop.peeled.count", i32 1}
!6 = distinct !{null}
