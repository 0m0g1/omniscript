; ModuleID = 'tests\probes\closures\move01_copy_semantics.os'
source_filename = "tests\\probes\\closures\\move01_copy_semantics.os"
target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-windows-gnu"

%Str.String = type { ptr, i64, i64, ptr }
%omni.closure = type { ptr, ptr }

$__omni_err_flag = comdat any

@Console.colorSet = internal unnamed_addr global i1 false
@Console.useColor = internal unnamed_addr global i1 true
@__omni_err_flag = linkonce_odr thread_local local_unnamed_addr global i8 0, comdat
@utf8str.6 = private unnamed_addr constant [5 x i8] c"true\00", align 1
@utf8str.8 = private unnamed_addr constant [17 x i8] c"\1B[36m[info]\1B[0m \00", align 1
@utf8str.9 = private unnamed_addr constant [8 x i8] c"[info] \00", align 1
@utf8str.11 = private unnamed_addr constant [17 x i8] c"\1B[33m[warn]\1B[0m \00", align 1
@utf8str.12 = private unnamed_addr constant [8 x i8] c"[warn] \00", align 1
@utf8str.14 = private unnamed_addr constant [18 x i8] c"\1B[31m[error]\1B[0m \00", align 1
@utf8str.15 = private unnamed_addr constant [9 x i8] c"[error] \00", align 1
@.interp.fmt = private unnamed_addr constant [41 x i8] c"Please enter a number from %lld to %lld.\00", align 1
@utf8str.19 = private unnamed_addr constant [46 x i8] c"That is not a whole number. Please try again.\00", align 1
@utf8str.21 = private unnamed_addr constant [40 x i8] c"That is not a number. Please try again.\00", align 1
@utf8str.23 = private unnamed_addr constant [23 x i8] c"Please type something.\00", align 1
@utf8str.29 = private unnamed_addr constant [22 x i8] c"Please answer y or n.\00", align 1
@utf8str.30 = private unnamed_addr constant [27 x i8] c"Press Enter to continue...\00", align 1
@utf8str.31 = private unnamed_addr constant [8 x i8] c"\1B[2J\1B[H\00", align 1
@utf8str.32 = private unnamed_addr constant [1 x i8] zeroinitializer, align 1
@utf8str.33 = private unnamed_addr constant [5 x i8] c"%lld\00", align 1
@utf8str.34 = private unnamed_addr constant [6 x i8] c"%.10g\00", align 1
@utf8str.35 = private unnamed_addr constant [5 x i8] c"%.*f\00", align 1
@utf8str.37 = private unnamed_addr constant [6 x i8] c"false\00", align 1
@uncaught.msg.41 = private unnamed_addr constant [59 x i8] c"error: uncaught exception (a throw had no matching catch)\0A\00", align 1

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

; Function Attrs: mustprogress nocallback nofree nounwind willreturn
declare double @strtod(ptr readonly, ptr captures(none)) local_unnamed_addr #5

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

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(none)
define range(i32 0, 256) i32 @"Str.byteOf(Char)"(i8 %c) local_unnamed_addr #0 {
entry:
  %int.cast = zext i8 %c to i32
  ret i32 %int.cast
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

define void @"Console.println()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont17.i, label %err.propagate

err.cont17.i:                                     ; preds = %entry
  %fputc = tail call i32 @fputc(i32 10, ptr %0)
  %err.flag18.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i = icmp eq i8 %err.flag18.i, 0
  br i1 %err.raised19.not.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %err.cont17.i, %err.propagate
  ret void

err.propagate:                                    ; preds = %err.cont17.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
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
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp.i, i64 32, ptr nonnull @utf8str.33, i64 %v)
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
  %spec.select.i.i = select i1 %eqtmp.i.i10, ptr @utf8str.32, ptr %.pre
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
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %b, i64 64, ptr nonnull @utf8str.34, double %v)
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

define void @"Console.println(Double,Int32)"(double %v, i32 %decimals) local_unnamed_addr {
entry:
  %tmp.i = alloca [128 x i8], align 1
  %s = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %s, i64 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %s, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %s, i8 0, i64 32, i1 false)
  call void @llvm.lifetime.start.p0(ptr nonnull %tmp.i)
  %spec.store.select.i = tail call i32 @llvm.smax.i32(i32 %decimals, i32 0)
  %spec.store.select10.i = tail call i32 @llvm.umin.i32(i32 %spec.store.select.i, i32 30)
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(128) %tmp.i, i8 0, i64 128, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp.i, i64 128, ptr nonnull @utf8str.35, i32 %spec.store.select10.i, double %v)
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

common.ret.sink.split.sink.split:                 ; preds = %err.propagate, %err.propagate3
  %.pre.sink = phi ptr [ %6, %err.propagate ], [ %.pre, %err.propagate3 ]
  tail call void @free(ptr nonnull %.pre.sink)
  br label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %common.ret.sink.split.sink.split, %then.i.i30, %err.propagate3, %err.propagate
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %then.i.i30, %err.cont4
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
  %eqtmp.i.i6 = icmp eq ptr %.pre, null
  %7 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %err.propagate3

err.cont17.i.i.i:                                 ; preds = %err.cont.i
  %spec.select.i.i = select i1 %eqtmp.i.i6, ptr @utf8str.32, ptr %.pre
  %8 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i.i, ptr %7)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont.i.i10, label %err.propagate3

err.cont.i.i10:                                   ; preds = %err.cont17.i.i.i
  %9 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i.i = icmp eq i8 %err.flag.i.i5.i.i, 0
  br i1 %err.raised.not.i.i6.i.i, label %err.cont17.i8.i.i, label %err.propagate3

err.cont17.i8.i.i:                                ; preds = %err.cont.i.i10
  %fputc.i.i = tail call i32 @fputc(i32 10, ptr %9)
  %err.flag18.i9.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i.i = icmp eq i8 %err.flag18.i9.i.i, 0
  br i1 %err.raised19.not.i10.i.i, label %err.cont4, label %err.propagate3

err.propagate3:                                   ; preds = %err.cont17.i8.i.i, %err.cont.i.i10, %err.cont17.i.i.i, %err.cont.i
  store i8 0, ptr @__omni_err_flag, align 1
  %10 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i11 = icmp ne ptr %10, null
  %brmerge = select i1 %eqtmp.i.i11, i1 true, i1 %eqtmp.i.i6
  br i1 %brmerge, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont4:                                        ; preds = %err.cont17.i8.i.i
  %11 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i23 = icmp ne ptr %11, null
  %brmerge39 = select i1 %eqtmp.i.i23, i1 true, i1 %eqtmp.i.i6
  br i1 %brmerge39, label %common.ret, label %then.i.i30

then.i.i30:                                       ; preds = %err.cont4
  tail call void @free(ptr nonnull %.pre)
  %err.flag.i.i31 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i32 = icmp eq i8 %err.flag.i.i31, 0
  br i1 %err.raised.not.i.i32, label %common.ret, label %common.ret.sink.split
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
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.6, i64 4, i64 1, ptr %0)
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
  %3 = tail call i64 @fwrite(ptr nonnull @utf8str.37, i64 5, i64 1, ptr %0)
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
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.32, ptr %0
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

define void @"Console.println(Str.String)"(%Str.String %v) local_unnamed_addr {
entry:
  %v.fca.0.extract = extractvalue %Str.String %v, 0
  %v.fca.3.extract = extractvalue %Str.String %v, 3
  %eqtmp.i = icmp eq ptr %v.fca.0.extract, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %v.fca.0.extract
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret.sink.split.sink.split:                 ; preds = %err.propagate3, %err.propagate
  tail call void @free(ptr nonnull %v.fca.0.extract)
  br label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %common.ret.sink.split.sink.split, %then.i.i24, %err.propagate3, %err.propagate
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont4, %then.i.i24
  ret void

err.propagate:                                    ; preds = %entry
  store i8 0, ptr @__omni_err_flag, align 1
  %eqtmp.i.i = icmp ne ptr %v.fca.3.extract, null
  %brmerge = select i1 %eqtmp.i.i, i1 true, i1 %eqtmp.i
  br i1 %brmerge, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont:                                         ; preds = %entry
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %err.propagate3

err.cont17.i.i:                                   ; preds = %err.cont
  %1 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i, ptr %0)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont.i, label %err.propagate3

err.cont.i:                                       ; preds = %err.cont17.i.i
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i = icmp eq i8 %err.flag.i.i5.i, 0
  br i1 %err.raised.not.i.i6.i, label %err.cont17.i8.i, label %err.propagate3

err.cont17.i8.i:                                  ; preds = %err.cont.i
  %fputc.i = tail call i32 @fputc(i32 10, ptr %2)
  %err.flag18.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i = icmp eq i8 %err.flag18.i9.i, 0
  br i1 %err.raised19.not.i10.i, label %err.cont4, label %err.propagate3

err.propagate3:                                   ; preds = %err.cont17.i8.i, %err.cont.i, %err.cont17.i.i, %err.cont
  store i8 0, ptr @__omni_err_flag, align 1
  %eqtmp.i.i5 = icmp ne ptr %v.fca.3.extract, null
  %brmerge36 = select i1 %eqtmp.i.i5, i1 true, i1 %eqtmp.i
  br i1 %brmerge36, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont4:                                        ; preds = %err.cont17.i8.i
  %eqtmp.i.i17 = icmp ne ptr %v.fca.3.extract, null
  %brmerge37 = select i1 %eqtmp.i.i17, i1 true, i1 %eqtmp.i
  br i1 %brmerge37, label %common.ret, label %then.i.i24

then.i.i24:                                       ; preds = %err.cont4
  tail call void @free(ptr nonnull %v.fca.0.extract)
  %err.flag.i.i25 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i26 = icmp eq i8 %err.flag.i.i25, 0
  br i1 %err.raised.not.i.i26, label %common.ret, label %common.ret.sink.split
}

define void @"Console.println(Int32)"(i32 %v) local_unnamed_addr {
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

define void @"Console.println(UInt32)"(i32 %v) local_unnamed_addr {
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

define void @"Console.println(UInt64)"(i64 %v) local_unnamed_addr {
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

define void @"Console.println(Float)"(float %v) local_unnamed_addr {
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

define void @"Console.println(Char)"(i8 %c) local_unnamed_addr {
entry:
  %b = alloca [2 x i8], align 1
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %b, i64 1
  store i8 %c, ptr %b, align 1
  store i8 0, ptr %.fca.1.gep, align 1
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %err.propagate

err.cont17.i.i:                                   ; preds = %entry
  %1 = call i32 @fputs(ptr nonnull readonly %b, ptr %0)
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

define void @"Console.print(Int64)"(i64 %v) local_unnamed_addr {
entry:
  %tmp.i = alloca [32 x i8], align 1
  %s = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %s, i64 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %s, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %s, i8 0, i64 32, i1 false)
  call void @llvm.lifetime.start.p0(ptr nonnull %tmp.i)
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(32) %tmp.i, i8 0, i64 32, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp.i, i64 32, ptr nonnull @utf8str.33, i64 %v)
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
  %spec.select.i.i = select i1 %eqtmp.i.i10, ptr @utf8str.32, ptr %.pre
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
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %b, i64 64, ptr nonnull @utf8str.34, double %v)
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

define void @"Console.print(Double,Int32)"(double %v, i32 %decimals) local_unnamed_addr {
entry:
  %tmp.i = alloca [128 x i8], align 1
  %s = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %s, i64 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %s, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %s, i8 0, i64 32, i1 false)
  call void @llvm.lifetime.start.p0(ptr nonnull %tmp.i)
  %spec.store.select.i = tail call i32 @llvm.smax.i32(i32 %decimals, i32 0)
  %spec.store.select10.i = tail call i32 @llvm.umin.i32(i32 %spec.store.select.i, i32 30)
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(128) %tmp.i, i8 0, i64 128, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp.i, i64 128, ptr nonnull @utf8str.35, i32 %spec.store.select10.i, double %v)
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

common.ret.sink.split.sink.split:                 ; preds = %err.propagate, %err.propagate3
  %.pre.sink = phi ptr [ %6, %err.propagate ], [ %.pre, %err.propagate3 ]
  tail call void @free(ptr nonnull %.pre.sink)
  br label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %common.ret.sink.split.sink.split, %then.i.i29, %err.propagate3, %err.propagate
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %then.i.i29, %err.cont4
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
  %eqtmp.i.i6 = icmp eq ptr %.pre, null
  %7 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %err.propagate3

err.cont17.i.i.i:                                 ; preds = %err.cont.i
  %spec.select.i.i = select i1 %eqtmp.i.i6, ptr @utf8str.32, ptr %.pre
  %8 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i.i, ptr %7)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont4, label %err.propagate3

err.propagate3:                                   ; preds = %err.cont17.i.i.i, %err.cont.i
  store i8 0, ptr @__omni_err_flag, align 1
  %9 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i10 = icmp ne ptr %9, null
  %brmerge = select i1 %eqtmp.i.i10, i1 true, i1 %eqtmp.i.i6
  br i1 %brmerge, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont4:                                        ; preds = %err.cont17.i.i.i
  %10 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i22 = icmp ne ptr %10, null
  %brmerge38 = select i1 %eqtmp.i.i22, i1 true, i1 %eqtmp.i.i6
  br i1 %brmerge38, label %common.ret, label %then.i.i29

then.i.i29:                                       ; preds = %err.cont4
  tail call void @free(ptr nonnull %.pre)
  %err.flag.i.i30 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i31 = icmp eq i8 %err.flag.i.i30, 0
  br i1 %err.raised.not.i.i31, label %common.ret, label %common.ret.sink.split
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
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.6, i64 4, i64 1, ptr %0)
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
  %2 = tail call i64 @fwrite(ptr nonnull @utf8str.37, i64 5, i64 1, ptr %0)
  %err.flag18.i.i9 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i10 = icmp eq i8 %err.flag18.i.i9, 0
  br i1 %err.raised19.not.i.i10, label %common.ret, label %common.ret.sink.split
}

define void @"Console.print(Str.String*)"(ptr nofree readonly captures(none) %v) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %v, align 8
  %eqtmp.i.i = icmp eq ptr %0, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.32, ptr %0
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

define void @"Console.print(Str.String)"(%Str.String %v) local_unnamed_addr {
entry:
  %v.fca.0.extract = extractvalue %Str.String %v, 0
  %v.fca.3.extract = extractvalue %Str.String %v, 3
  %eqtmp.i = icmp eq ptr %v.fca.0.extract, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %v.fca.0.extract
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret.sink.split.sink.split:                 ; preds = %err.propagate3, %err.propagate
  tail call void @free(ptr nonnull %v.fca.0.extract)
  br label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %common.ret.sink.split.sink.split, %then.i.i25, %err.propagate3, %err.propagate
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont4, %then.i.i25
  ret void

err.propagate:                                    ; preds = %entry
  store i8 0, ptr @__omni_err_flag, align 1
  %eqtmp.i.i = icmp ne ptr %v.fca.3.extract, null
  %brmerge = select i1 %eqtmp.i.i, i1 true, i1 %eqtmp.i
  br i1 %brmerge, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont:                                         ; preds = %entry
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %err.propagate3

err.cont17.i.i:                                   ; preds = %err.cont
  %1 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i, ptr %0)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont4, label %err.propagate3

err.propagate3:                                   ; preds = %err.cont17.i.i, %err.cont
  store i8 0, ptr @__omni_err_flag, align 1
  %eqtmp.i.i6 = icmp ne ptr %v.fca.3.extract, null
  %brmerge37 = select i1 %eqtmp.i.i6, i1 true, i1 %eqtmp.i
  br i1 %brmerge37, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont4:                                        ; preds = %err.cont17.i.i
  %eqtmp.i.i18 = icmp ne ptr %v.fca.3.extract, null
  %brmerge38 = select i1 %eqtmp.i.i18, i1 true, i1 %eqtmp.i
  br i1 %brmerge38, label %common.ret, label %then.i.i25

then.i.i25:                                       ; preds = %err.cont4
  tail call void @free(ptr nonnull %v.fca.0.extract)
  %err.flag.i.i26 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i27 = icmp eq i8 %err.flag.i.i26, 0
  br i1 %err.raised.not.i.i27, label %common.ret, label %common.ret.sink.split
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
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %b.i, i64 64, ptr nonnull @utf8str.34, double %fpext)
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

define void @"Console.print(Char)"(i8 %c) local_unnamed_addr {
entry:
  %b = alloca [2 x i8], align 1
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %b, i64 1
  store i8 %c, ptr %b, align 1
  store i8 0, ptr %.fca.1.gep, align 1
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %err.propagate

err.cont17.i.i:                                   ; preds = %entry
  %1 = call i32 @fputs(ptr nonnull readonly %b, ptr %0)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %err.cont17.i.i, %err.propagate
  ret void

err.propagate:                                    ; preds = %err.cont17.i.i, %entry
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
  %spec.select.i.i.i = select i1 %eqtmp.i.i.i, ptr @utf8str.32, ptr %0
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

define void @"Console.log(Str.String)"(%Str.String %v) local_unnamed_addr {
entry:
  %v.fca.0.extract = extractvalue %Str.String %v, 0
  %v.fca.3.extract = extractvalue %Str.String %v, 3
  %eqtmp.i = icmp eq ptr %v.fca.0.extract, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %v.fca.0.extract
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret.sink.split.sink.split:                 ; preds = %err.propagate3, %err.propagate
  tail call void @free(ptr nonnull %v.fca.0.extract)
  br label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %common.ret.sink.split.sink.split, %then.i.i24, %err.propagate3, %err.propagate
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont4, %then.i.i24
  ret void

err.propagate:                                    ; preds = %entry
  store i8 0, ptr @__omni_err_flag, align 1
  %eqtmp.i.i = icmp ne ptr %v.fca.3.extract, null
  %brmerge = select i1 %eqtmp.i.i, i1 true, i1 %eqtmp.i
  br i1 %brmerge, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont:                                         ; preds = %entry
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %err.propagate3

err.cont17.i.i:                                   ; preds = %err.cont
  %1 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i, ptr %0)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont.i, label %err.propagate3

err.cont.i:                                       ; preds = %err.cont17.i.i
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i = icmp eq i8 %err.flag.i.i5.i, 0
  br i1 %err.raised.not.i.i6.i, label %err.cont17.i8.i, label %err.propagate3

err.cont17.i8.i:                                  ; preds = %err.cont.i
  %fputc.i = tail call i32 @fputc(i32 10, ptr %2)
  %err.flag18.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i = icmp eq i8 %err.flag18.i9.i, 0
  br i1 %err.raised19.not.i10.i, label %err.cont4, label %err.propagate3

err.propagate3:                                   ; preds = %err.cont17.i8.i, %err.cont.i, %err.cont17.i.i, %err.cont
  store i8 0, ptr @__omni_err_flag, align 1
  %eqtmp.i.i5 = icmp ne ptr %v.fca.3.extract, null
  %brmerge36 = select i1 %eqtmp.i.i5, i1 true, i1 %eqtmp.i
  br i1 %brmerge36, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont4:                                        ; preds = %err.cont17.i8.i
  %eqtmp.i.i17 = icmp ne ptr %v.fca.3.extract, null
  %brmerge37 = select i1 %eqtmp.i.i17, i1 true, i1 %eqtmp.i
  br i1 %brmerge37, label %common.ret, label %then.i.i24

then.i.i24:                                       ; preds = %err.cont4
  tail call void @free(ptr nonnull %v.fca.0.extract)
  %err.flag.i.i25 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i26 = icmp eq i8 %err.flag.i.i25, 0
  br i1 %err.raised.not.i.i26, label %common.ret, label %common.ret.sink.split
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
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.8, i64 16, i64 1, ptr %0)
  %err.flag18.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i = icmp eq i8 %err.flag18.i, 0
  br i1 %err.raised19.not.i, label %ifcont, label %common.ret.sink.split

else:                                             ; preds = %err.cont
  br i1 %err.raised.not.i.i, label %err.cont17.i20, label %common.ret.sink.split

err.cont17.i20:                                   ; preds = %else
  %2 = tail call i64 @fwrite(ptr nonnull @utf8str.9, i64 7, i64 1, ptr %0)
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
  %3 = tail call i64 @fwrite(ptr nonnull @utf8str.11, i64 16, i64 1, ptr %2)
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
  %6 = tail call i64 @fwrite(ptr nonnull @utf8str.12, i64 7, i64 1, ptr %5)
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
  %3 = tail call i64 @fwrite(ptr nonnull @utf8str.14, i64 17, i64 1, ptr %2)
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
  %6 = tail call i64 @fwrite(ptr nonnull @utf8str.15, i64 8, i64 1, ptr %5)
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
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %0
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
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %0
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
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %0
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
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %0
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
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %0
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

define %Str.String @"Console.readLine()"() local_unnamed_addr {
entry:
  %s = alloca %Str.String, align 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %s, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %s, i8 0, i64 32, i1 false)
  %0 = call i1 @"Console.readLine(Str.String*)"(ptr nonnull %s)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %"Str.String.destructor(Str.String*).exit"
  %common.ret.op = phi %Str.String [ zeroinitializer, %"Str.String.destructor(Str.String*).exit" ], [ %s.val.fca.3.insert, %err.cont ]
  ret %Str.String %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 0, ptr @__omni_err_flag, align 1
  %1 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i = icmp eq ptr %1, null
  br i1 %eqtmp.i.i, label %sc.rhs.i.i, label %"Str.String.destructor(Str.String*).exit"

sc.rhs.i.i:                                       ; preds = %err.propagate
  %2 = load ptr, ptr %s, align 8
  %netmp.not.i.i = icmp eq ptr %2, null
  br i1 %netmp.not.i.i, label %"Str.String.destructor(Str.String*).exit", label %then.i.i

then.i.i:                                         ; preds = %sc.rhs.i.i
  tail call void @free(ptr nonnull %2)
  br label %"Str.String.destructor(Str.String*).exit"

"Str.String.destructor(Str.String*).exit":        ; preds = %err.propagate, %sc.rhs.i.i, %then.i.i
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %entry
  %.fca.2.gep = getelementptr inbounds nuw i8, ptr %s, i64 16
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %s, i64 8
  %s.val.fca.0.load = load ptr, ptr %s, align 8
  %s.val.fca.0.insert = insertvalue %Str.String poison, ptr %s.val.fca.0.load, 0
  %s.val.fca.1.load = load i64, ptr %.fca.1.gep, align 8
  %s.val.fca.1.insert = insertvalue %Str.String %s.val.fca.0.insert, i64 %s.val.fca.1.load, 1
  %s.val.fca.2.load = load i64, ptr %.fca.2.gep, align 8
  %s.val.fca.2.insert = insertvalue %Str.String %s.val.fca.1.insert, i64 %s.val.fca.2.load, 2
  %s.val.fca.3.load = load ptr, ptr %.fca.3.gep, align 8
  %s.val.fca.3.insert = insertvalue %Str.String %s.val.fca.2.insert, ptr %s.val.fca.3.load, 3
  br label %common.ret
}

define noundef i1 @"Console.input(Char*,Str.String*)"(ptr nofree readonly captures(none) %prompt, ptr nofree captures(none) %out) local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %common.ret.sink.split

err.cont17.i.i:                                   ; preds = %entry
  %1 = tail call i32 @fputs(ptr readonly %prompt, ptr %0)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont4, %err.cont, %err.cont.i.i, %entry, %err.cont17.i.i
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont4
  %common.ret.op = phi i1 [ %4, %err.cont4 ], [ false, %common.ret.sink.split ]
  ret i1 %common.ret.op

err.cont:                                         ; preds = %err.cont17.i.i
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i9 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i10 = icmp eq i8 %err.flag.i.i.i9, 0
  br i1 %err.raised.not.i.i.i10, label %err.cont.i.i, label %common.ret.sink.split

err.cont.i.i:                                     ; preds = %err.cont
  %3 = tail call i32 @fflush(ptr %2)
  %err.flag1.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i = icmp eq i8 %err.flag1.i.i, 0
  br i1 %err.raised2.not.i.i, label %err.cont4, label %common.ret.sink.split

err.cont4:                                        ; preds = %err.cont.i.i
  %4 = tail call i1 @"Console.readLine(Str.String*)"(ptr %out)
  %err.flag5 = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not = icmp eq i8 %err.flag5, 0
  br i1 %err.raised6.not, label %common.ret, label %common.ret.sink.split
}

define %Str.String @"Console.input(Char*)"(ptr nofree readonly captures(none) %prompt) local_unnamed_addr {
entry:
  %s = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %s, i64 8
  %.fca.2.gep = getelementptr inbounds nuw i8, ptr %s, i64 16
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %s, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %s, i8 0, i64 32, i1 false)
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %"Str.String.destructor(Str.String*).exit"

err.cont17.i.i.i:                                 ; preds = %entry
  %1 = tail call i32 @fputs(ptr readonly %prompt, ptr %0)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont.i, label %err.propagate.thread5

err.cont.i:                                       ; preds = %err.cont17.i.i.i
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i10.i = icmp eq i8 %err.flag.i.i.i9.i, 0
  br i1 %err.raised.not.i.i.i10.i, label %err.cont.i.i.i, label %err.propagate.thread5

err.cont.i.i.i:                                   ; preds = %err.cont.i
  %3 = tail call i32 @fflush(ptr %2)
  %err.flag1.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i.i = icmp eq i8 %err.flag1.i.i.i, 0
  br i1 %err.raised2.not.i.i.i, label %err.cont4.i, label %err.propagate.thread5

err.cont4.i:                                      ; preds = %err.cont.i.i.i
  %4 = call i1 @"Console.readLine(Str.String*)"(ptr nonnull %s)
  %err.flag5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not.i = icmp eq i8 %err.flag5.i, 0
  %.pr.pre = load ptr, ptr %.fca.3.gep, align 8
  br i1 %err.raised6.not.i, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %"Str.String.destructor(Str.String*).exit"
  %common.ret.op = phi %Str.String [ zeroinitializer, %"Str.String.destructor(Str.String*).exit" ], [ %s.val.fca.3.insert, %err.cont ]
  ret %Str.String %common.ret.op

err.propagate.thread5:                            ; preds = %err.cont.i.i.i, %err.cont.i, %err.cont17.i.i.i
  store i8 0, ptr @__omni_err_flag, align 1
  br label %sc.rhs.i.i

err.propagate:                                    ; preds = %err.cont4.i
  store i8 0, ptr @__omni_err_flag, align 1
  %eqtmp.i.i = icmp eq ptr %.pr.pre, null
  br i1 %eqtmp.i.i, label %sc.rhs.i.i, label %"Str.String.destructor(Str.String*).exit"

sc.rhs.i.i:                                       ; preds = %err.propagate, %err.propagate.thread5
  %.pre = load ptr, ptr %s, align 8
  %netmp.not.i.i = icmp eq ptr %.pre, null
  br i1 %netmp.not.i.i, label %"Str.String.destructor(Str.String*).exit", label %then.i.i

then.i.i:                                         ; preds = %sc.rhs.i.i
  tail call void @free(ptr nonnull %.pre)
  br label %"Str.String.destructor(Str.String*).exit"

"Str.String.destructor(Str.String*).exit":        ; preds = %err.propagate, %sc.rhs.i.i, %entry, %then.i.i
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %err.cont4.i
  %s.val.fca.0.load = load ptr, ptr %s, align 8
  %s.val.fca.0.insert = insertvalue %Str.String poison, ptr %s.val.fca.0.load, 0
  %s.val.fca.1.load = load i64, ptr %.fca.1.gep, align 8
  %s.val.fca.1.insert = insertvalue %Str.String %s.val.fca.0.insert, i64 %s.val.fca.1.load, 1
  %s.val.fca.2.load = load i64, ptr %.fca.2.gep, align 8
  %s.val.fca.2.insert = insertvalue %Str.String %s.val.fca.1.insert, i64 %s.val.fca.2.load, 2
  %s.val.fca.3.insert = insertvalue %Str.String %s.val.fca.2.insert, ptr %.pr.pre, 3
  br label %common.ret
}

define noundef i1 @"Console.inputString(Str.String*,Str.String*)"(ptr nofree readonly captures(none) %prompt, ptr nofree captures(none) %out) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %prompt, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %0
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %err.cont17.i.i.i, %err.cont.i, %err.cont.i.i.i, %err.cont4.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %err.cont4.i
  %common.ret.op = phi i1 [ %5, %err.cont4.i ], [ false, %common.ret.sink.split ]
  ret i1 %common.ret.op

err.cont:                                         ; preds = %entry
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %common.ret.sink.split

err.cont17.i.i.i:                                 ; preds = %err.cont
  %2 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i, ptr %1)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont.i, label %common.ret.sink.split

err.cont.i:                                       ; preds = %err.cont17.i.i.i
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i10.i = icmp eq i8 %err.flag.i.i.i9.i, 0
  br i1 %err.raised.not.i.i.i10.i, label %err.cont.i.i.i, label %common.ret.sink.split

err.cont.i.i.i:                                   ; preds = %err.cont.i
  %4 = tail call i32 @fflush(ptr %3)
  %err.flag1.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i.i = icmp eq i8 %err.flag1.i.i.i, 0
  br i1 %err.raised2.not.i.i.i, label %err.cont4.i, label %common.ret.sink.split

err.cont4.i:                                      ; preds = %err.cont.i.i.i
  %5 = tail call i1 @"Console.readLine(Str.String*)"(ptr %out)
  %err.flag5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not.i = icmp eq i8 %err.flag5.i, 0
  br i1 %err.raised6.not.i, label %common.ret, label %common.ret.sink.split
}

define i32 @"Console.readInt(Char*,Int32,Int32)"(ptr nofree readonly captures(none) %prompt, i32 %lo, i32 %hi) local_unnamed_addr {
entry:
  %end.i = alloca ptr, align 8
  %line = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %line, i64 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %line, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %line, i8 0, i64 32, i1 false)
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i173 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i174 = icmp eq i8 %err.flag.i.i.i.i173, 0
  br i1 %err.raised.not.i.i.i.i174, label %err.cont17.i.i.i.lr.ph, label %err.propagate.thread

err.propagate.thread:                             ; preds = %entry
  store i8 0, ptr @__omni_err_flag, align 1
  br label %sc.rhs.i.i

err.cont17.i.i.i.lr.ph:                           ; preds = %entry
  %widen = sext i32 %lo to i64
  %widen27 = sext i32 %hi to i64
  br label %err.cont17.i.i.i

err.cont17.i.i.i:                                 ; preds = %err.cont17.i.i.i.lr.ph, %ifcont39
  %1 = phi ptr [ %0, %err.cont17.i.i.i.lr.ph ], [ %28, %ifcont39 ]
  %2 = tail call i32 @fputs(ptr readonly %prompt, ptr %1)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %err.cont17.i.i.i
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i10.i = icmp eq i8 %err.flag.i.i.i9.i, 0
  br i1 %err.raised.not.i.i.i10.i, label %err.cont.i.i.i, label %err.propagate

err.cont.i.i.i:                                   ; preds = %err.cont.i
  %4 = tail call i32 @fflush(ptr %3)
  %err.flag1.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i.i = icmp eq i8 %err.flag1.i.i.i, 0
  br i1 %err.raised2.not.i.i.i, label %err.cont4.i, label %err.propagate

err.cont4.i:                                      ; preds = %err.cont.i.i.i
  %5 = call i1 @"Console.readLine(Str.String*)"(ptr nonnull %line)
  %err.flag5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not.i = icmp eq i8 %err.flag5.i, 0
  br i1 %err.raised6.not.i, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %then.i.i140, %else37, %err.propagate.i137, %"Str.String.destructor(Str.String*).exit56", %"Str.String.destructor(Str.String*).exit132", %"Str.String.destructor(Str.String*).exit106", %"Str.String.destructor(Str.String*).exit92", %"Str.String.destructor(Str.String*).exit70", %"Str.String.destructor(Str.String*).exit"
  %common.ret.op = phi i32 [ 0, %"Str.String.destructor(Str.String*).exit" ], [ %.lo, %"Str.String.destructor(Str.String*).exit56" ], [ 0, %"Str.String.destructor(Str.String*).exit132" ], [ 0, %"Str.String.destructor(Str.String*).exit70" ], [ 0, %"Str.String.destructor(Str.String*).exit92" ], [ 0, %"Str.String.destructor(Str.String*).exit106" ], [ %int.cast, %then.i.i140 ], [ %int.cast, %err.propagate.i137 ], [ %int.cast, %else37 ]
  ret i32 %common.ret.op

err.propagate:                                    ; preds = %ifcont39, %err.cont17.i.i.i, %err.cont.i, %err.cont.i.i.i, %err.cont4.i
  %.pre = load ptr, ptr %.fca.3.gep, align 8
  %6 = icmp eq ptr %.pre, null
  store i8 0, ptr @__omni_err_flag, align 1
  br i1 %6, label %sc.rhs.i.i, label %"Str.String.destructor(Str.String*).exit"

sc.rhs.i.i:                                       ; preds = %err.propagate.thread, %err.propagate
  %7 = load ptr, ptr %line, align 8
  %netmp.not.i.i = icmp eq ptr %7, null
  br i1 %netmp.not.i.i, label %"Str.String.destructor(Str.String*).exit", label %then.i.i

then.i.i:                                         ; preds = %sc.rhs.i.i
  tail call void @free(ptr nonnull %7)
  br label %"Str.String.destructor(Str.String*).exit"

"Str.String.destructor(Str.String*).exit":        ; preds = %err.propagate, %sc.rhs.i.i, %then.i.i
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %err.cont4.i
  br i1 %5, label %ifcont4, label %then

then:                                             ; preds = %err.cont
  %letmp = icmp slt i32 %lo, 1
  %getmp = icmp sgt i32 %hi, -1
  %landtmp = select i1 %letmp, i1 %getmp, i1 false
  %8 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i45 = icmp eq ptr %8, null
  br i1 %eqtmp.i.i45, label %sc.rhs.i.i50, label %"Str.String.destructor(Str.String*).exit56"

sc.rhs.i.i50:                                     ; preds = %then
  %9 = load ptr, ptr %line, align 8
  %netmp.not.i.i51 = icmp eq ptr %9, null
  br i1 %netmp.not.i.i51, label %"Str.String.destructor(Str.String*).exit56", label %then.i.i52

then.i.i52:                                       ; preds = %sc.rhs.i.i50
  tail call void @free(ptr nonnull %9)
  %err.flag.i.i53 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i54 = icmp eq i8 %err.flag.i.i53, 0
  br i1 %err.raised.not.i.i54, label %"Str.String.destructor(Str.String*).exit56", label %err.propagate.i49

err.propagate.i49:                                ; preds = %then.i.i52
  store i8 1, ptr @__omni_err_flag, align 1
  br label %"Str.String.destructor(Str.String*).exit56"

"Str.String.destructor(Str.String*).exit56":      ; preds = %then, %sc.rhs.i.i50, %then.i.i52, %err.propagate.i49
  %.lo = select i1 %landtmp, i32 0, i32 %lo
  br label %common.ret

ifcont4:                                          ; preds = %err.cont
  %10 = load i64, ptr %.fca.1.gep, align 8
  %ulttmp67.not.i = icmp eq i64 %10, 0
  %.pre76.pre.i.pre = load ptr, ptr %line, align 8
  br i1 %ulttmp67.not.i, label %ifcont.i, label %sc.rhs.i

sc.rhs.i:                                         ; preds = %ifcont4, %while.body.i
  %start.068.i = phi i64 [ %addtmp.i, %while.body.i ], [ 0, %ifcont4 ]
  %index.ptr.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %start.068.i
  %load.index.i = load i8, ptr %index.ptr.i, align 1
  switch i8 %load.index.i, label %while.end.i [
    i8 32, label %while.body.i
    i8 13, label %while.body.i
    i8 10, label %while.body.i
    i8 9, label %while.body.i
  ]

while.body.i:                                     ; preds = %sc.rhs.i, %sc.rhs.i, %sc.rhs.i, %sc.rhs.i
  %addtmp.i = add nuw i64 %start.068.i, 1
  %exitcond.not.i = icmp eq i64 %addtmp.i, %10
  br i1 %exitcond.not.i, label %ifcont.i, label %sc.rhs.i

while.end.i:                                      ; preds = %sc.rhs.i
  %ugttmp72.i = icmp ugt i64 %10, %start.068.i
  br i1 %ugttmp72.i, label %sc.rhs6.i, label %while.end22.i

sc.rhs6.i:                                        ; preds = %while.end.i, %while.body19.i
  %end.073.i = phi i64 [ %subtmp21.i, %while.body19.i ], [ %10, %while.end.i ]
  %11 = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %end.073.i
  %index.ptr9.i = getelementptr i8, ptr %11, i64 -1
  %load.index10.i = load i8, ptr %index.ptr9.i, align 1
  switch i8 %load.index10.i, label %while.end22.i [
    i8 32, label %while.body19.i
    i8 13, label %while.body19.i
    i8 10, label %while.body19.i
    i8 9, label %while.body19.i
  ]

while.body19.i:                                   ; preds = %sc.rhs6.i, %sc.rhs6.i, %sc.rhs6.i, %sc.rhs6.i
  %subtmp21.i = add i64 %end.073.i, -1
  %ugttmp.i = icmp ugt i64 %subtmp21.i, %start.068.i
  br i1 %ugttmp.i, label %sc.rhs6.i, label %"Str.String.trim(Str.String*).exit"

while.end22.i:                                    ; preds = %sc.rhs6.i, %while.end.i
  %end.0.lcssa.i = phi i64 [ %10, %while.end.i ], [ %end.073.i, %sc.rhs6.i ]
  %subtmp25.i = sub i64 %end.0.lcssa.i, %start.068.i
  %ugttmp27.i = icmp ne i64 %start.068.i, 0
  %ugttmp31.i = icmp ne i64 %end.0.lcssa.i, %start.068.i
  %landtmp33.i = and i1 %ugttmp27.i, %ugttmp31.i
  br i1 %landtmp33.i, label %then.i, label %"Str.String.trim(Str.String*).exit"

then.i:                                           ; preds = %while.end22.i
  %ref.index.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %start.068.i
  tail call void @llvm.memmove.p0.p0.i64(ptr nonnull align 1 %.pre76.pre.i.pre, ptr align 1 %ref.index.i, i64 %subtmp25.i, i1 false)
  %err.flag36.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised37.not.i = icmp eq i8 %err.flag36.i, 0
  br i1 %err.raised37.not.i, label %"Str.String.trim(Str.String*).exit", label %err.propagate7

ifcont.i:                                         ; preds = %while.body.i, %ifcont4
  %netmp.not.i = icmp eq ptr %.pre76.pre.i.pre, null
  br i1 %netmp.not.i, label %err.cont8, label %"Str.String.trim(Str.String*).exit"

"Str.String.trim(Str.String*).exit":              ; preds = %while.body19.i, %while.end22.i, %then.i, %ifcont.i
  %subtmp259093.i = phi i64 [ 0, %ifcont.i ], [ %subtmp25.i, %while.end22.i ], [ %subtmp25.i, %then.i ], [ 0, %while.body19.i ]
  store i64 %subtmp259093.i, ptr %.fca.1.gep, align 8
  %index.ptr44.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %subtmp259093.i
  store i8 0, ptr %index.ptr44.i, align 1
  %err.flag5.pr.pre = load i8, ptr @__omni_err_flag, align 1
  %12 = icmp eq i8 %err.flag5.pr.pre, 0
  br i1 %12, label %err.cont8, label %err.propagate7

err.propagate7:                                   ; preds = %"Str.String.trim(Str.String*).exit", %then.i
  store i8 0, ptr @__omni_err_flag, align 1
  %13 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i59 = icmp eq ptr %13, null
  br i1 %eqtmp.i.i59, label %then.i.i66, label %"Str.String.destructor(Str.String*).exit70"

then.i.i66:                                       ; preds = %err.propagate7
  tail call void @free(ptr nonnull %.pre76.pre.i.pre)
  br label %"Str.String.destructor(Str.String*).exit70"

"Str.String.destructor(Str.String*).exit70":      ; preds = %err.propagate7, %then.i.i66
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont8:                                        ; preds = %ifcont.i, %"Str.String.trim(Str.String*).exit"
  %14 = phi i64 [ %subtmp259093.i, %"Str.String.trim(Str.String*).exit" ], [ %10, %ifcont.i ]
  call void @llvm.lifetime.start.p0(ptr nonnull %end.i)
  %eqtmp.i = icmp eq i64 %14, 0
  br i1 %eqtmp.i, label %then16.sink.split, label %err.cont.i76

err.cont.i76:                                     ; preds = %err.cont8
  store ptr null, ptr %end.i, align 8
  %eqtmp.i.i77 = icmp eq ptr %.pre76.pre.i.pre, null
  %spec.select.i.i = select i1 %eqtmp.i.i77, ptr @utf8str.32, ptr %.pre76.pre.i.pre
  %15 = call i64 @strtoll(ptr nonnull %spec.select.i.i, ptr nonnull %end.i, i32 10)
  %err.flag1.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i = icmp eq i8 %err.flag1.i, 0
  br i1 %err.raised2.not.i, label %err.cont8.i, label %err.propagate11

err.cont8.i:                                      ; preds = %err.cont.i76
  %end.val.i = load ptr, ptr %end.i, align 8
  %eqtmp9.i = icmp eq ptr %end.val.i, %spec.select.i.i
  br i1 %eqtmp9.i, label %then16.sink.split, label %err.cont16.i

err.cont16.i:                                     ; preds = %err.cont8.i, %while.body.i78
  %ptradd36.i = phi ptr [ %ptradd.i, %while.body.i78 ], [ %end.val.i, %err.cont8.i ]
  %load.deref.i = load i8, ptr %ptradd36.i, align 1
  switch i8 %load.deref.i, label %err.cont12 [
    i8 32, label %while.body.i78
    i8 13, label %while.body.i78
    i8 10, label %while.body.i78
    i8 9, label %while.body.i78
  ]

while.body.i78:                                   ; preds = %err.cont16.i, %err.cont16.i, %err.cont16.i, %err.cont16.i
  %ptradd.i = getelementptr i8, ptr %ptradd36.i, i64 1
  br label %err.cont16.i

err.propagate11:                                  ; preds = %err.cont.i76
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  store i8 0, ptr @__omni_err_flag, align 1
  %16 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i81 = icmp ne ptr %16, null
  %netmp.not.i.i87 = icmp eq ptr %.pre76.pre.i.pre, null
  %or.cond = select i1 %eqtmp.i.i81, i1 true, i1 %netmp.not.i.i87
  br i1 %or.cond, label %"Str.String.destructor(Str.String*).exit92", label %then.i.i88

then.i.i88:                                       ; preds = %err.propagate11
  tail call void @free(ptr nonnull %.pre76.pre.i.pre)
  br label %"Str.String.destructor(Str.String*).exit92"

"Str.String.destructor(Str.String*).exit92":      ; preds = %err.propagate11, %then.i.i88
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont12:                                       ; preds = %err.cont16.i
  %netmp.not.i80 = icmp eq i8 %load.deref.i, 0
  %17 = add i64 %15, 9223372036854775807
  %lortmp.i = icmp ult i64 %17, -2
  %or.cond.i.not = select i1 %netmp.not.i80, i1 %lortmp.i, i1 false
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br i1 %or.cond.i.not, label %else, label %then16

then16.sink.split:                                ; preds = %err.cont8.i, %err.cont8
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br label %then16

then16:                                           ; preds = %then16.sink.split, %err.cont12
  %18 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %err.propagate19

err.cont17.i.i:                                   ; preds = %then16
  %19 = tail call i64 @fwrite(ptr nonnull @utf8str.19, i64 45, i64 1, ptr %18)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont.i94, label %err.propagate19

err.cont.i94:                                     ; preds = %err.cont17.i.i
  %20 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i = icmp eq i8 %err.flag.i.i5.i, 0
  br i1 %err.raised.not.i.i6.i, label %err.cont17.i8.i, label %err.propagate19

err.cont17.i8.i:                                  ; preds = %err.cont.i94
  %fputc.i = tail call i32 @fputc(i32 10, ptr %20)
  %err.flag18.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i = icmp eq i8 %err.flag18.i9.i, 0
  br i1 %err.raised19.not.i10.i, label %ifcont39, label %err.propagate19

err.propagate19:                                  ; preds = %err.cont17.i8.i, %err.cont.i94, %err.cont17.i.i, %then16
  store i8 0, ptr @__omni_err_flag, align 1
  %21 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i95 = icmp ne ptr %21, null
  %netmp.not.i.i101 = icmp eq ptr %.pre76.pre.i.pre, null
  %or.cond209 = select i1 %eqtmp.i.i95, i1 true, i1 %netmp.not.i.i101
  br i1 %or.cond209, label %"Str.String.destructor(Str.String*).exit106", label %then.i.i102

then.i.i102:                                      ; preds = %err.propagate19
  tail call void @free(ptr nonnull %.pre76.pre.i.pre)
  br label %"Str.String.destructor(Str.String*).exit106"

"Str.String.destructor(Str.String*).exit106":     ; preds = %err.propagate19, %then.i.i102
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

else:                                             ; preds = %err.cont12
  %lttmp = icmp slt i64 %15, %widen
  %gttmp = icmp sgt i64 %15, %widen27
  %lortmp = select i1 %lttmp, i1 true, i1 %gttmp
  br i1 %lortmp, label %then30, label %else37

then30:                                           ; preds = %else
  %interp.need = tail call i32 (ptr, i64, ptr, ...) @snprintf(ptr null, i64 0, ptr nonnull @.interp.fmt, i64 %widen, i64 %widen27)
  %22 = sext i32 %interp.need to i64
  %interp.size = add nsw i64 %22, 1
  %interp.heap = tail call ptr @malloc(i64 %interp.size)
  %interp.len = tail call i32 (ptr, i64, ptr, ...) @snprintf(ptr %interp.heap, i64 %interp.size, ptr nonnull @.interp.fmt, i64 %widen, i64 %widen27)
  %23 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i107 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i108 = icmp eq i8 %err.flag.i.i.i107, 0
  br i1 %err.raised.not.i.i.i108, label %err.cont17.i.i110, label %err.propagate35

err.cont17.i.i110:                                ; preds = %then30
  %24 = tail call i32 @fputs(ptr readonly %interp.heap, ptr %23)
  %err.flag18.i.i111 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i112 = icmp eq i8 %err.flag18.i.i111, 0
  br i1 %err.raised19.not.i.i112, label %err.cont.i113, label %err.propagate35

err.cont.i113:                                    ; preds = %err.cont17.i.i110
  %25 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i114 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i115 = icmp eq i8 %err.flag.i.i5.i114, 0
  br i1 %err.raised.not.i.i6.i115, label %err.cont17.i8.i116, label %err.propagate35

err.cont17.i8.i116:                               ; preds = %err.cont.i113
  %fputc.i117 = tail call i32 @fputc(i32 10, ptr %25)
  %err.flag18.i9.i118 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i119 = icmp eq i8 %err.flag18.i9.i118, 0
  br i1 %err.raised19.not.i10.i119, label %ifcont39, label %err.propagate35

err.propagate35:                                  ; preds = %err.cont17.i8.i116, %err.cont.i113, %err.cont17.i.i110, %then30
  store i8 0, ptr @__omni_err_flag, align 1
  %26 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i121 = icmp ne ptr %26, null
  %netmp.not.i.i127 = icmp eq ptr %.pre76.pre.i.pre, null
  %or.cond210 = select i1 %eqtmp.i.i121, i1 true, i1 %netmp.not.i.i127
  br i1 %or.cond210, label %"Str.String.destructor(Str.String*).exit132", label %then.i.i128

then.i.i128:                                      ; preds = %err.propagate35
  tail call void @free(ptr nonnull %.pre76.pre.i.pre)
  br label %"Str.String.destructor(Str.String*).exit132"

"Str.String.destructor(Str.String*).exit132":     ; preds = %err.propagate35, %then.i.i128
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

else37:                                           ; preds = %else
  %int.cast = trunc nsw i64 %15 to i32
  %27 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i133 = icmp ne ptr %27, null
  %netmp.not.i.i139 = icmp eq ptr %.pre76.pre.i.pre, null
  %or.cond211 = select i1 %eqtmp.i.i133, i1 true, i1 %netmp.not.i.i139
  br i1 %or.cond211, label %common.ret, label %then.i.i140

then.i.i140:                                      ; preds = %else37
  tail call void @free(ptr nonnull %.pre76.pre.i.pre)
  %err.flag.i.i141 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i142 = icmp eq i8 %err.flag.i.i141, 0
  br i1 %err.raised.not.i.i142, label %common.ret, label %err.propagate.i137

err.propagate.i137:                               ; preds = %then.i.i140
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

ifcont39:                                         ; preds = %err.cont17.i8.i116, %err.cont17.i8.i
  %28 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %err.propagate
}

define i32 @"Console.readInt(Char*)"(ptr nofree readonly captures(none) %prompt) local_unnamed_addr {
entry:
  %0 = tail call i32 @"Console.readInt(Char*,Int32,Int32)"(ptr %prompt, i32 -2147483648, i32 2147483647)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  %common.ret.op = phi i32 [ 0, %err.propagate ], [ %0, %entry ]
  ret i32 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define i32 @"Console.readInt()"() local_unnamed_addr {
entry:
  %0 = tail call i32 @"Console.readInt(Char*,Int32,Int32)"(ptr nonnull @utf8str.32, i32 -2147483648, i32 2147483647)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  %common.ret.op = phi i32 [ 0, %err.propagate ], [ %0, %entry ]
  ret i32 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define range(i64 -9223372036854775807, 9223372036854775807) i64 @"Console.readLong(Char*)"(ptr nofree readonly captures(none) %prompt) local_unnamed_addr {
entry:
  %end.i = alloca ptr, align 8
  %line = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %line, i64 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %line, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %line, i8 0, i64 32, i1 false)
  br label %while.cond

while.cond:                                       ; preds = %err.cont17.i8.i, %entry
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %err.propagate

err.cont17.i.i.i:                                 ; preds = %while.cond
  %1 = tail call i32 @fputs(ptr readonly %prompt, ptr %0)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %err.cont17.i.i.i
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i10.i = icmp eq i8 %err.flag.i.i.i9.i, 0
  br i1 %err.raised.not.i.i.i10.i, label %err.cont.i.i.i, label %err.propagate

err.cont.i.i.i:                                   ; preds = %err.cont.i
  %3 = tail call i32 @fflush(ptr %2)
  %err.flag1.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i.i = icmp eq i8 %err.flag1.i.i.i, 0
  br i1 %err.raised2.not.i.i.i, label %err.cont4.i, label %err.propagate

err.cont4.i:                                      ; preds = %err.cont.i.i.i
  %4 = call i1 @"Console.readLine(Str.String*)"(ptr nonnull %line)
  %err.flag5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not.i = icmp eq i8 %err.flag5.i, 0
  br i1 %err.raised6.not.i, label %err.cont, label %err.propagate

common.ret.sink.split.sink.split:                 ; preds = %err.propagate, %err.propagate14, %err.propagate7, %err.propagate3
  %.pre76.pre.i.pre.lcssa143.sink = phi ptr [ %.pre76.pre.i.pre, %err.propagate7 ], [ %.pre76.pre.i.pre, %err.propagate3 ], [ %6, %err.propagate ], [ %.pre76.pre.i.pre, %err.propagate14 ]
  tail call void @free(ptr nonnull %.pre76.pre.i.pre.lcssa143.sink)
  br label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %common.ret.sink.split.sink.split, %err.propagate14, %then.i.i71, %err.propagate7, %err.propagate3, %then.i.i23, %err.propagate
  %common.ret.op.ph = phi i64 [ 0, %err.propagate3 ], [ 0, %err.propagate7 ], [ 0, %err.propagate14 ], [ 0, %then.i.i23 ], [ %14, %then.i.i71 ], [ 0, %err.propagate ], [ 0, %common.ret.sink.split.sink.split ]
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %then.i.i71, %then10, %then.i.i23, %sc.rhs.i.i21, %then
  %common.ret.op = phi i64 [ 0, %then.i.i23 ], [ %14, %then10 ], [ %14, %then.i.i71 ], [ 0, %sc.rhs.i.i21 ], [ 0, %then ], [ %common.ret.op.ph, %common.ret.sink.split ]
  ret i64 %common.ret.op

err.propagate:                                    ; preds = %err.cont4.i, %err.cont.i.i.i, %err.cont.i, %err.cont17.i.i.i, %while.cond
  store i8 0, ptr @__omni_err_flag, align 1
  %5 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i = icmp ne ptr %5, null
  %6 = load ptr, ptr %line, align 8
  %netmp.not.i.i = icmp eq ptr %6, null
  %or.cond147 = select i1 %eqtmp.i.i, i1 true, i1 %netmp.not.i.i
  br i1 %or.cond147, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont:                                         ; preds = %err.cont4.i
  br i1 %4, label %ifcont, label %then

then:                                             ; preds = %err.cont
  %7 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i16 = icmp eq ptr %7, null
  br i1 %eqtmp.i.i16, label %sc.rhs.i.i21, label %common.ret

sc.rhs.i.i21:                                     ; preds = %then
  %8 = load ptr, ptr %line, align 8
  %netmp.not.i.i22 = icmp eq ptr %8, null
  br i1 %netmp.not.i.i22, label %common.ret, label %then.i.i23

then.i.i23:                                       ; preds = %sc.rhs.i.i21
  tail call void @free(ptr nonnull %8)
  %err.flag.i.i24 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i25 = icmp eq i8 %err.flag.i.i24, 0
  br i1 %err.raised.not.i.i25, label %common.ret, label %common.ret.sink.split

ifcont:                                           ; preds = %err.cont
  %9 = load i64, ptr %.fca.1.gep, align 8
  %ulttmp67.not.i = icmp eq i64 %9, 0
  %.pre76.pre.i.pre = load ptr, ptr %line, align 8
  br i1 %ulttmp67.not.i, label %ifcont.i, label %sc.rhs.i

sc.rhs.i:                                         ; preds = %ifcont, %while.body.i
  %start.068.i = phi i64 [ %addtmp.i, %while.body.i ], [ 0, %ifcont ]
  %index.ptr.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %start.068.i
  %load.index.i = load i8, ptr %index.ptr.i, align 1
  switch i8 %load.index.i, label %while.end.i [
    i8 32, label %while.body.i
    i8 13, label %while.body.i
    i8 10, label %while.body.i
    i8 9, label %while.body.i
  ]

while.body.i:                                     ; preds = %sc.rhs.i, %sc.rhs.i, %sc.rhs.i, %sc.rhs.i
  %addtmp.i = add nuw i64 %start.068.i, 1
  %exitcond.not.i = icmp eq i64 %addtmp.i, %9
  br i1 %exitcond.not.i, label %ifcont.i, label %sc.rhs.i

while.end.i:                                      ; preds = %sc.rhs.i
  %ugttmp72.i = icmp ugt i64 %9, %start.068.i
  br i1 %ugttmp72.i, label %sc.rhs6.i, label %while.end22.i

sc.rhs6.i:                                        ; preds = %while.end.i, %while.body19.i
  %end.073.i = phi i64 [ %subtmp21.i, %while.body19.i ], [ %9, %while.end.i ]
  %10 = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %end.073.i
  %index.ptr9.i = getelementptr i8, ptr %10, i64 -1
  %load.index10.i = load i8, ptr %index.ptr9.i, align 1
  switch i8 %load.index10.i, label %while.end22.i [
    i8 32, label %while.body19.i
    i8 13, label %while.body19.i
    i8 10, label %while.body19.i
    i8 9, label %while.body19.i
  ]

while.body19.i:                                   ; preds = %sc.rhs6.i, %sc.rhs6.i, %sc.rhs6.i, %sc.rhs6.i
  %subtmp21.i = add i64 %end.073.i, -1
  %ugttmp.i = icmp ugt i64 %subtmp21.i, %start.068.i
  br i1 %ugttmp.i, label %sc.rhs6.i, label %"Str.String.trim(Str.String*).exit"

while.end22.i:                                    ; preds = %sc.rhs6.i, %while.end.i
  %end.0.lcssa.i = phi i64 [ %9, %while.end.i ], [ %end.073.i, %sc.rhs6.i ]
  %subtmp25.i = sub i64 %end.0.lcssa.i, %start.068.i
  %ugttmp27.i = icmp ne i64 %start.068.i, 0
  %ugttmp31.i = icmp ne i64 %end.0.lcssa.i, %start.068.i
  %landtmp33.i = and i1 %ugttmp27.i, %ugttmp31.i
  br i1 %landtmp33.i, label %then.i, label %"Str.String.trim(Str.String*).exit"

then.i:                                           ; preds = %while.end22.i
  %ref.index.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %start.068.i
  tail call void @llvm.memmove.p0.p0.i64(ptr nonnull align 1 %.pre76.pre.i.pre, ptr align 1 %ref.index.i, i64 %subtmp25.i, i1 false)
  %err.flag36.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised37.not.i = icmp eq i8 %err.flag36.i, 0
  br i1 %err.raised37.not.i, label %"Str.String.trim(Str.String*).exit", label %err.propagate3

ifcont.i:                                         ; preds = %while.body.i, %ifcont
  %netmp.not.i = icmp eq ptr %.pre76.pre.i.pre, null
  br i1 %netmp.not.i, label %err.cont4, label %"Str.String.trim(Str.String*).exit"

"Str.String.trim(Str.String*).exit":              ; preds = %while.body19.i, %while.end22.i, %then.i, %ifcont.i
  %subtmp259093.i = phi i64 [ 0, %ifcont.i ], [ %subtmp25.i, %while.end22.i ], [ %subtmp25.i, %then.i ], [ 0, %while.body19.i ]
  store i64 %subtmp259093.i, ptr %.fca.1.gep, align 8
  %index.ptr44.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %subtmp259093.i
  store i8 0, ptr %index.ptr44.i, align 1
  %err.flag1.pr.pre = load i8, ptr @__omni_err_flag, align 1
  %11 = icmp eq i8 %err.flag1.pr.pre, 0
  br i1 %11, label %err.cont4, label %err.propagate3

err.propagate3:                                   ; preds = %"Str.String.trim(Str.String*).exit", %then.i
  store i8 0, ptr @__omni_err_flag, align 1
  %12 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i30 = icmp eq ptr %12, null
  br i1 %eqtmp.i.i30, label %common.ret.sink.split.sink.split, label %common.ret.sink.split

err.cont4:                                        ; preds = %ifcont.i, %"Str.String.trim(Str.String*).exit"
  %13 = phi i64 [ %subtmp259093.i, %"Str.String.trim(Str.String*).exit" ], [ %9, %ifcont.i ]
  call void @llvm.lifetime.start.p0(ptr nonnull %end.i)
  %eqtmp.i = icmp eq i64 %13, 0
  br i1 %eqtmp.i, label %ifcont11.sink.split, label %err.cont.i47

err.cont.i47:                                     ; preds = %err.cont4
  store ptr null, ptr %end.i, align 8
  %eqtmp.i.i48 = icmp eq ptr %.pre76.pre.i.pre, null
  %spec.select.i.i = select i1 %eqtmp.i.i48, ptr @utf8str.32, ptr %.pre76.pre.i.pre
  %14 = call i64 @strtoll(ptr nonnull %spec.select.i.i, ptr nonnull %end.i, i32 10)
  %err.flag1.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i = icmp eq i8 %err.flag1.i, 0
  br i1 %err.raised2.not.i, label %err.cont8.i, label %err.propagate7

err.cont8.i:                                      ; preds = %err.cont.i47
  %end.val.i = load ptr, ptr %end.i, align 8
  %eqtmp9.i = icmp eq ptr %end.val.i, %spec.select.i.i
  br i1 %eqtmp9.i, label %ifcont11.sink.split, label %err.cont16.i

err.cont16.i:                                     ; preds = %err.cont8.i, %while.body.i49
  %ptradd36.i = phi ptr [ %ptradd.i, %while.body.i49 ], [ %end.val.i, %err.cont8.i ]
  %load.deref.i = load i8, ptr %ptradd36.i, align 1
  switch i8 %load.deref.i, label %err.cont8 [
    i8 32, label %while.body.i49
    i8 13, label %while.body.i49
    i8 10, label %while.body.i49
    i8 9, label %while.body.i49
  ]

while.body.i49:                                   ; preds = %err.cont16.i, %err.cont16.i, %err.cont16.i, %err.cont16.i
  %ptradd.i = getelementptr i8, ptr %ptradd36.i, i64 1
  br label %err.cont16.i

err.propagate7:                                   ; preds = %err.cont.i47
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  store i8 0, ptr @__omni_err_flag, align 1
  %15 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i52 = icmp ne ptr %15, null
  %netmp.not.i.i58 = icmp eq ptr %.pre76.pre.i.pre, null
  %or.cond = select i1 %eqtmp.i.i52, i1 true, i1 %netmp.not.i.i58
  br i1 %or.cond, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont8:                                        ; preds = %err.cont16.i
  %netmp.not.i51 = icmp eq i8 %load.deref.i, 0
  %16 = add i64 %14, 9223372036854775807
  %lortmp.i = icmp ult i64 %16, -2
  %or.cond.i.not = select i1 %netmp.not.i51, i1 %lortmp.i, i1 false
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br i1 %or.cond.i.not, label %then10, label %ifcont11

then10:                                           ; preds = %err.cont8
  %17 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i64 = icmp ne ptr %17, null
  %netmp.not.i.i70 = icmp eq ptr %.pre76.pre.i.pre, null
  %or.cond145 = select i1 %eqtmp.i.i64, i1 true, i1 %netmp.not.i.i70
  br i1 %or.cond145, label %common.ret, label %then.i.i71

then.i.i71:                                       ; preds = %then10
  tail call void @free(ptr nonnull %.pre76.pre.i.pre)
  %err.flag.i.i72 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i73 = icmp eq i8 %err.flag.i.i72, 0
  br i1 %err.raised.not.i.i73, label %common.ret, label %common.ret.sink.split

ifcont11.sink.split:                              ; preds = %err.cont8.i, %err.cont4
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br label %ifcont11

ifcont11:                                         ; preds = %ifcont11.sink.split, %err.cont8
  %18 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %err.propagate14

err.cont17.i.i:                                   ; preds = %ifcont11
  %19 = tail call i64 @fwrite(ptr nonnull @utf8str.19, i64 45, i64 1, ptr %18)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont.i77, label %err.propagate14

err.cont.i77:                                     ; preds = %err.cont17.i.i
  %20 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i = icmp eq i8 %err.flag.i.i5.i, 0
  br i1 %err.raised.not.i.i6.i, label %err.cont17.i8.i, label %err.propagate14

err.cont17.i8.i:                                  ; preds = %err.cont.i77
  %fputc.i = tail call i32 @fputc(i32 10, ptr %20)
  %err.flag18.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i = icmp eq i8 %err.flag18.i9.i, 0
  br i1 %err.raised19.not.i10.i, label %while.cond, label %err.propagate14

err.propagate14:                                  ; preds = %ifcont11, %err.cont17.i.i, %err.cont.i77, %err.cont17.i8.i
  store i8 0, ptr @__omni_err_flag, align 1
  %21 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i78 = icmp ne ptr %21, null
  %netmp.not.i.i84 = icmp eq ptr %.pre76.pre.i.pre, null
  %or.cond146 = select i1 %eqtmp.i.i78, i1 true, i1 %netmp.not.i.i84
  br i1 %or.cond146, label %common.ret.sink.split, label %common.ret.sink.split.sink.split
}

define range(i64 -9223372036854775807, 9223372036854775807) i64 @"Console.readLong()"() local_unnamed_addr {
entry:
  %0 = tail call i64 @"Console.readLong(Char*)"(ptr nonnull @utf8str.32)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  %common.ret.op = phi i64 [ 0, %err.propagate ], [ %0, %entry ]
  ret i64 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define double @"Console.readDouble(Char*)"(ptr nofree readonly captures(none) %prompt) local_unnamed_addr {
entry:
  %v = alloca double, align 8
  %line = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %line, i64 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %line, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %line, i8 0, i64 32, i1 false)
  br label %while.cond

while.cond:                                       ; preds = %err.cont17.i8.i, %entry
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %err.propagate

err.cont17.i.i.i:                                 ; preds = %while.cond
  %1 = tail call i32 @fputs(ptr readonly %prompt, ptr %0)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %err.cont17.i.i.i
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i10.i = icmp eq i8 %err.flag.i.i.i9.i, 0
  br i1 %err.raised.not.i.i.i10.i, label %err.cont.i.i.i, label %err.propagate

err.cont.i.i.i:                                   ; preds = %err.cont.i
  %3 = tail call i32 @fflush(ptr %2)
  %err.flag1.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i.i = icmp eq i8 %err.flag1.i.i.i, 0
  br i1 %err.raised2.not.i.i.i, label %err.cont4.i, label %err.propagate

err.cont4.i:                                      ; preds = %err.cont.i.i.i
  %4 = call i1 @"Console.readLine(Str.String*)"(ptr nonnull %line)
  %err.flag5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not.i = icmp eq i8 %err.flag5.i, 0
  br i1 %err.raised6.not.i, label %err.cont, label %err.propagate

common.ret.sink.split.sink.split:                 ; preds = %err.propagate, %err.propagate14, %err.propagate7, %err.propagate3
  %.pre76.pre.i.pre.lcssa112.sink = phi ptr [ %.pre76.pre.i.pre, %err.propagate7 ], [ %.pre76.pre.i.pre, %err.propagate3 ], [ %6, %err.propagate ], [ %.pre76.pre.i.pre, %err.propagate14 ]
  tail call void @free(ptr nonnull %.pre76.pre.i.pre.lcssa112.sink)
  br label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %common.ret.sink.split.sink.split, %err.propagate14, %then.i.i61, %err.propagate7, %err.propagate3, %then.i.i23, %err.propagate
  %common.ret.op.ph = phi double [ 0.000000e+00, %err.propagate3 ], [ 0.000000e+00, %err.propagate7 ], [ 0.000000e+00, %err.propagate14 ], [ 0.000000e+00, %then.i.i23 ], [ %v.val, %then.i.i61 ], [ 0.000000e+00, %err.propagate ], [ 0.000000e+00, %common.ret.sink.split.sink.split ]
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %then.i.i61, %then10, %then.i.i23, %sc.rhs.i.i21, %then
  %common.ret.op = phi double [ 0.000000e+00, %then.i.i23 ], [ %v.val, %then10 ], [ %v.val, %then.i.i61 ], [ 0.000000e+00, %sc.rhs.i.i21 ], [ 0.000000e+00, %then ], [ %common.ret.op.ph, %common.ret.sink.split ]
  ret double %common.ret.op

err.propagate:                                    ; preds = %err.cont4.i, %err.cont.i.i.i, %err.cont.i, %err.cont17.i.i.i, %while.cond
  store i8 0, ptr @__omni_err_flag, align 1
  %5 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i = icmp ne ptr %5, null
  %6 = load ptr, ptr %line, align 8
  %netmp.not.i.i = icmp eq ptr %6, null
  %or.cond116 = select i1 %eqtmp.i.i, i1 true, i1 %netmp.not.i.i
  br i1 %or.cond116, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont:                                         ; preds = %err.cont4.i
  br i1 %4, label %ifcont, label %then

then:                                             ; preds = %err.cont
  %7 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i16 = icmp eq ptr %7, null
  br i1 %eqtmp.i.i16, label %sc.rhs.i.i21, label %common.ret

sc.rhs.i.i21:                                     ; preds = %then
  %8 = load ptr, ptr %line, align 8
  %netmp.not.i.i22 = icmp eq ptr %8, null
  br i1 %netmp.not.i.i22, label %common.ret, label %then.i.i23

then.i.i23:                                       ; preds = %sc.rhs.i.i21
  tail call void @free(ptr nonnull %8)
  %err.flag.i.i24 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i25 = icmp eq i8 %err.flag.i.i24, 0
  br i1 %err.raised.not.i.i25, label %common.ret, label %common.ret.sink.split

ifcont:                                           ; preds = %err.cont
  %9 = load i64, ptr %.fca.1.gep, align 8
  %ulttmp67.not.i = icmp eq i64 %9, 0
  %.pre76.pre.i.pre = load ptr, ptr %line, align 8
  br i1 %ulttmp67.not.i, label %ifcont.i, label %sc.rhs.i

sc.rhs.i:                                         ; preds = %ifcont, %while.body.i
  %start.068.i = phi i64 [ %addtmp.i, %while.body.i ], [ 0, %ifcont ]
  %index.ptr.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %start.068.i
  %load.index.i = load i8, ptr %index.ptr.i, align 1
  switch i8 %load.index.i, label %while.end.i [
    i8 32, label %while.body.i
    i8 13, label %while.body.i
    i8 10, label %while.body.i
    i8 9, label %while.body.i
  ]

while.body.i:                                     ; preds = %sc.rhs.i, %sc.rhs.i, %sc.rhs.i, %sc.rhs.i
  %addtmp.i = add nuw i64 %start.068.i, 1
  %exitcond.not.i = icmp eq i64 %addtmp.i, %9
  br i1 %exitcond.not.i, label %ifcont.i, label %sc.rhs.i

while.end.i:                                      ; preds = %sc.rhs.i
  %ugttmp72.i = icmp ugt i64 %9, %start.068.i
  br i1 %ugttmp72.i, label %sc.rhs6.i, label %while.end22.i

sc.rhs6.i:                                        ; preds = %while.end.i, %while.body19.i
  %end.073.i = phi i64 [ %subtmp21.i, %while.body19.i ], [ %9, %while.end.i ]
  %10 = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %end.073.i
  %index.ptr9.i = getelementptr i8, ptr %10, i64 -1
  %load.index10.i = load i8, ptr %index.ptr9.i, align 1
  switch i8 %load.index10.i, label %while.end22.i [
    i8 32, label %while.body19.i
    i8 13, label %while.body19.i
    i8 10, label %while.body19.i
    i8 9, label %while.body19.i
  ]

while.body19.i:                                   ; preds = %sc.rhs6.i, %sc.rhs6.i, %sc.rhs6.i, %sc.rhs6.i
  %subtmp21.i = add i64 %end.073.i, -1
  %ugttmp.i = icmp ugt i64 %subtmp21.i, %start.068.i
  br i1 %ugttmp.i, label %sc.rhs6.i, label %"Str.String.trim(Str.String*).exit"

while.end22.i:                                    ; preds = %sc.rhs6.i, %while.end.i
  %end.0.lcssa.i = phi i64 [ %9, %while.end.i ], [ %end.073.i, %sc.rhs6.i ]
  %subtmp25.i = sub i64 %end.0.lcssa.i, %start.068.i
  %ugttmp27.i = icmp ne i64 %start.068.i, 0
  %ugttmp31.i = icmp ne i64 %end.0.lcssa.i, %start.068.i
  %landtmp33.i = and i1 %ugttmp27.i, %ugttmp31.i
  br i1 %landtmp33.i, label %then.i, label %"Str.String.trim(Str.String*).exit"

then.i:                                           ; preds = %while.end22.i
  %ref.index.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %start.068.i
  tail call void @llvm.memmove.p0.p0.i64(ptr nonnull align 1 %.pre76.pre.i.pre, ptr align 1 %ref.index.i, i64 %subtmp25.i, i1 false)
  %err.flag36.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised37.not.i = icmp eq i8 %err.flag36.i, 0
  br i1 %err.raised37.not.i, label %"Str.String.trim(Str.String*).exit", label %err.propagate3

ifcont.i:                                         ; preds = %while.body.i, %ifcont
  %netmp.not.i = icmp eq ptr %.pre76.pre.i.pre, null
  br i1 %netmp.not.i, label %err.cont4, label %"Str.String.trim(Str.String*).exit"

"Str.String.trim(Str.String*).exit":              ; preds = %while.body19.i, %while.end22.i, %then.i, %ifcont.i
  %subtmp259093.i = phi i64 [ 0, %ifcont.i ], [ %subtmp25.i, %while.end22.i ], [ %subtmp25.i, %then.i ], [ 0, %while.body19.i ]
  store i64 %subtmp259093.i, ptr %.fca.1.gep, align 8
  %index.ptr44.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %subtmp259093.i
  store i8 0, ptr %index.ptr44.i, align 1
  %err.flag1.pr.pre = load i8, ptr @__omni_err_flag, align 1
  %11 = icmp eq i8 %err.flag1.pr.pre, 0
  br i1 %11, label %err.cont4, label %err.propagate3

err.propagate3:                                   ; preds = %"Str.String.trim(Str.String*).exit", %then.i
  store i8 0, ptr @__omni_err_flag, align 1
  %12 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i30 = icmp eq ptr %12, null
  br i1 %eqtmp.i.i30, label %common.ret.sink.split.sink.split, label %common.ret.sink.split

err.cont4:                                        ; preds = %ifcont.i, %"Str.String.trim(Str.String*).exit"
  store double 0.000000e+00, ptr %v, align 8
  %13 = call i1 @"Str.String.parseDouble(Str.String*,Double*)"(ptr nonnull %line, ptr nonnull %v)
  %err.flag5 = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not = icmp eq i8 %err.flag5, 0
  br i1 %err.raised6.not, label %err.cont8, label %err.propagate7

err.propagate7:                                   ; preds = %err.cont4
  store i8 0, ptr @__omni_err_flag, align 1
  %14 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i42 = icmp ne ptr %14, null
  %netmp.not.i.i48 = icmp eq ptr %.pre76.pre.i.pre, null
  %or.cond = select i1 %eqtmp.i.i42, i1 true, i1 %netmp.not.i.i48
  br i1 %or.cond, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont8:                                        ; preds = %err.cont4
  br i1 %13, label %then10, label %ifcont11

then10:                                           ; preds = %err.cont8
  %v.val = load double, ptr %v, align 8
  %15 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i54 = icmp ne ptr %15, null
  %netmp.not.i.i60 = icmp eq ptr %.pre76.pre.i.pre, null
  %or.cond114 = select i1 %eqtmp.i.i54, i1 true, i1 %netmp.not.i.i60
  br i1 %or.cond114, label %common.ret, label %then.i.i61

then.i.i61:                                       ; preds = %then10
  tail call void @free(ptr nonnull %.pre76.pre.i.pre)
  %err.flag.i.i62 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i63 = icmp eq i8 %err.flag.i.i62, 0
  br i1 %err.raised.not.i.i63, label %common.ret, label %common.ret.sink.split

ifcont11:                                         ; preds = %err.cont8
  %16 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %err.propagate14

err.cont17.i.i:                                   ; preds = %ifcont11
  %17 = tail call i64 @fwrite(ptr nonnull @utf8str.21, i64 39, i64 1, ptr %16)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont.i67, label %err.propagate14

err.cont.i67:                                     ; preds = %err.cont17.i.i
  %18 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i = icmp eq i8 %err.flag.i.i5.i, 0
  br i1 %err.raised.not.i.i6.i, label %err.cont17.i8.i, label %err.propagate14

err.cont17.i8.i:                                  ; preds = %err.cont.i67
  %fputc.i = tail call i32 @fputc(i32 10, ptr %18)
  %err.flag18.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i = icmp eq i8 %err.flag18.i9.i, 0
  br i1 %err.raised19.not.i10.i, label %while.cond, label %err.propagate14

err.propagate14:                                  ; preds = %ifcont11, %err.cont17.i.i, %err.cont.i67, %err.cont17.i8.i
  store i8 0, ptr @__omni_err_flag, align 1
  %19 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i68 = icmp ne ptr %19, null
  %netmp.not.i.i74 = icmp eq ptr %.pre76.pre.i.pre, null
  %or.cond115 = select i1 %eqtmp.i.i68, i1 true, i1 %netmp.not.i.i74
  br i1 %or.cond115, label %common.ret.sink.split, label %common.ret.sink.split.sink.split
}

define double @"Console.readDouble()"() local_unnamed_addr {
entry:
  %0 = tail call double @"Console.readDouble(Char*)"(ptr nonnull @utf8str.32)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  %common.ret.op = phi double [ 0.000000e+00, %err.propagate ], [ %0, %entry ]
  ret double %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define i8 @"Console.readChar(Char*)"(ptr nofree readonly captures(none) %prompt) local_unnamed_addr {
entry:
  %line = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %line, i64 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %line, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %line, i8 0, i64 32, i1 false)
  br label %while.cond

while.cond:                                       ; preds = %err.cont17.i8.i, %entry
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %err.propagate

err.cont17.i.i.i:                                 ; preds = %while.cond
  %1 = tail call i32 @fputs(ptr readonly %prompt, ptr %0)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %err.cont17.i.i.i
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i10.i = icmp eq i8 %err.flag.i.i.i9.i, 0
  br i1 %err.raised.not.i.i.i10.i, label %err.cont.i.i.i, label %err.propagate

err.cont.i.i.i:                                   ; preds = %err.cont.i
  %3 = tail call i32 @fflush(ptr %2)
  %err.flag1.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i.i = icmp eq i8 %err.flag1.i.i.i, 0
  br i1 %err.raised2.not.i.i.i, label %err.cont4.i, label %err.propagate

err.cont4.i:                                      ; preds = %err.cont.i.i.i
  %4 = call i1 @"Console.readLine(Str.String*)"(ptr nonnull %line)
  %err.flag5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not.i = icmp eq i8 %err.flag5.i, 0
  br i1 %err.raised6.not.i, label %err.cont, label %err.propagate

common.ret.sink.split.sink.split:                 ; preds = %err.propagate, %err.propagate20, %err.propagate3
  %.pre76.pre.i.pre.lcssa133.sink = phi ptr [ %.pre76.pre.i.pre, %err.propagate3 ], [ %6, %err.propagate ], [ %.pre76.pre.i.pre, %err.propagate20 ]
  tail call void @free(ptr nonnull %.pre76.pre.i.pre.lcssa133.sink)
  br label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %common.ret.sink.split.sink.split, %err.propagate20, %then.i.i83, %err.propagate3, %then.i.i29, %err.propagate
  %common.ret.op.ph = phi i8 [ 0, %err.propagate3 ], [ 0, %err.propagate20 ], [ 0, %then.i.i29 ], [ %load.index.i63, %then.i.i83 ], [ 0, %err.propagate ], [ 0, %common.ret.sink.split.sink.split ]
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %then.i.i83, %err.cont16, %then.i.i29, %sc.rhs.i.i27, %then
  %common.ret.op = phi i8 [ 0, %then.i.i29 ], [ %load.index.i63, %then.i.i83 ], [ 0, %sc.rhs.i.i27 ], [ 0, %then ], [ %load.index.i63, %err.cont16 ], [ %common.ret.op.ph, %common.ret.sink.split ]
  ret i8 %common.ret.op

err.propagate:                                    ; preds = %err.cont4.i, %err.cont.i.i.i, %err.cont.i, %err.cont17.i.i.i, %while.cond
  store i8 0, ptr @__omni_err_flag, align 1
  %5 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i = icmp ne ptr %5, null
  %6 = load ptr, ptr %line, align 8
  %netmp.not.i.i = icmp eq ptr %6, null
  %or.cond135 = select i1 %eqtmp.i.i, i1 true, i1 %netmp.not.i.i
  br i1 %or.cond135, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont:                                         ; preds = %err.cont4.i
  br i1 %4, label %ifcont, label %then

then:                                             ; preds = %err.cont
  %7 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i22 = icmp eq ptr %7, null
  br i1 %eqtmp.i.i22, label %sc.rhs.i.i27, label %common.ret

sc.rhs.i.i27:                                     ; preds = %then
  %8 = load ptr, ptr %line, align 8
  %netmp.not.i.i28 = icmp eq ptr %8, null
  br i1 %netmp.not.i.i28, label %common.ret, label %then.i.i29

then.i.i29:                                       ; preds = %sc.rhs.i.i27
  tail call void @free(ptr nonnull %8)
  %err.flag.i.i30 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i31 = icmp eq i8 %err.flag.i.i30, 0
  br i1 %err.raised.not.i.i31, label %common.ret, label %common.ret.sink.split

ifcont:                                           ; preds = %err.cont
  %9 = load i64, ptr %.fca.1.gep, align 8
  %ulttmp67.not.i = icmp eq i64 %9, 0
  %.pre76.pre.i.pre = load ptr, ptr %line, align 8
  br i1 %ulttmp67.not.i, label %ifcont.i, label %sc.rhs.i

sc.rhs.i:                                         ; preds = %ifcont, %while.body.i
  %start.068.i = phi i64 [ %addtmp.i, %while.body.i ], [ 0, %ifcont ]
  %index.ptr.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %start.068.i
  %load.index.i = load i8, ptr %index.ptr.i, align 1
  switch i8 %load.index.i, label %while.end.i [
    i8 32, label %while.body.i
    i8 13, label %while.body.i
    i8 10, label %while.body.i
    i8 9, label %while.body.i
  ]

while.body.i:                                     ; preds = %sc.rhs.i, %sc.rhs.i, %sc.rhs.i, %sc.rhs.i
  %addtmp.i = add nuw i64 %start.068.i, 1
  %exitcond.not.i = icmp eq i64 %addtmp.i, %9
  br i1 %exitcond.not.i, label %ifcont.i, label %sc.rhs.i

while.end.i:                                      ; preds = %sc.rhs.i
  %ugttmp72.i = icmp ugt i64 %9, %start.068.i
  br i1 %ugttmp72.i, label %sc.rhs6.i, label %while.end22.i

sc.rhs6.i:                                        ; preds = %while.end.i, %while.body19.i
  %end.073.i = phi i64 [ %subtmp21.i, %while.body19.i ], [ %9, %while.end.i ]
  %10 = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %end.073.i
  %index.ptr9.i = getelementptr i8, ptr %10, i64 -1
  %load.index10.i = load i8, ptr %index.ptr9.i, align 1
  switch i8 %load.index10.i, label %while.end22.i [
    i8 32, label %while.body19.i
    i8 13, label %while.body19.i
    i8 10, label %while.body19.i
    i8 9, label %while.body19.i
  ]

while.body19.i:                                   ; preds = %sc.rhs6.i, %sc.rhs6.i, %sc.rhs6.i, %sc.rhs6.i
  %subtmp21.i = add i64 %end.073.i, -1
  %ugttmp.i = icmp ugt i64 %subtmp21.i, %start.068.i
  br i1 %ugttmp.i, label %sc.rhs6.i, label %"Str.String.trim(Str.String*).exit"

while.end22.i:                                    ; preds = %sc.rhs6.i, %while.end.i
  %end.0.lcssa.i = phi i64 [ %9, %while.end.i ], [ %end.073.i, %sc.rhs6.i ]
  %subtmp25.i = sub i64 %end.0.lcssa.i, %start.068.i
  %ugttmp27.i = icmp ne i64 %start.068.i, 0
  %ugttmp31.i = icmp ne i64 %end.0.lcssa.i, %start.068.i
  %landtmp33.i = and i1 %ugttmp27.i, %ugttmp31.i
  br i1 %landtmp33.i, label %then.i, label %"Str.String.trim(Str.String*).exit"

then.i:                                           ; preds = %while.end22.i
  %ref.index.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %start.068.i
  tail call void @llvm.memmove.p0.p0.i64(ptr nonnull align 1 %.pre76.pre.i.pre, ptr align 1 %ref.index.i, i64 %subtmp25.i, i1 false)
  %err.flag36.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised37.not.i = icmp eq i8 %err.flag36.i, 0
  br i1 %err.raised37.not.i, label %"Str.String.trim(Str.String*).exit", label %err.propagate3

ifcont.i:                                         ; preds = %while.body.i, %ifcont
  %netmp.not.i = icmp eq ptr %.pre76.pre.i.pre, null
  br i1 %netmp.not.i, label %err.cont8, label %"Str.String.trim(Str.String*).exit"

"Str.String.trim(Str.String*).exit":              ; preds = %while.body19.i, %while.end22.i, %then.i, %ifcont.i
  %subtmp259093.i = phi i64 [ 0, %ifcont.i ], [ %subtmp25.i, %while.end22.i ], [ %subtmp25.i, %then.i ], [ 0, %while.body19.i ]
  store i64 %subtmp259093.i, ptr %.fca.1.gep, align 8
  %index.ptr44.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %subtmp259093.i
  store i8 0, ptr %index.ptr44.i, align 1
  %err.flag1.pr.pre = load i8, ptr @__omni_err_flag, align 1
  %11 = icmp eq i8 %err.flag1.pr.pre, 0
  br i1 %11, label %err.cont8, label %err.propagate3

err.propagate3:                                   ; preds = %"Str.String.trim(Str.String*).exit", %then.i
  store i8 0, ptr @__omni_err_flag, align 1
  %12 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i36 = icmp eq ptr %12, null
  br i1 %eqtmp.i.i36, label %common.ret.sink.split.sink.split, label %common.ret.sink.split

err.cont8:                                        ; preds = %ifcont.i, %"Str.String.trim(Str.String*).exit"
  %13 = phi i64 [ %subtmp259093.i, %"Str.String.trim(Str.String*).exit" ], [ %9, %ifcont.i ]
  %eqtmp.i = icmp eq i64 %13, 0
  br i1 %eqtmp.i, label %ifcont17, label %err.cont16

err.cont16:                                       ; preds = %err.cont8
  %load.index.i63 = load i8, ptr %.pre76.pre.i.pre, align 1
  %14 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i76 = icmp eq ptr %14, null
  br i1 %eqtmp.i.i76, label %then.i.i83, label %common.ret

then.i.i83:                                       ; preds = %err.cont16
  tail call void @free(ptr nonnull %.pre76.pre.i.pre)
  %err.flag.i.i84 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i85 = icmp eq i8 %err.flag.i.i84, 0
  br i1 %err.raised.not.i.i85, label %common.ret, label %common.ret.sink.split

ifcont17:                                         ; preds = %err.cont8
  %15 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %err.propagate20

err.cont17.i.i:                                   ; preds = %ifcont17
  %16 = tail call i64 @fwrite(ptr nonnull @utf8str.23, i64 22, i64 1, ptr %15)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont.i89, label %err.propagate20

err.cont.i89:                                     ; preds = %err.cont17.i.i
  %17 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i = icmp eq i8 %err.flag.i.i5.i, 0
  br i1 %err.raised.not.i.i6.i, label %err.cont17.i8.i, label %err.propagate20

err.cont17.i8.i:                                  ; preds = %err.cont.i89
  %fputc.i = tail call i32 @fputc(i32 10, ptr %17)
  %err.flag18.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i = icmp eq i8 %err.flag18.i9.i, 0
  br i1 %err.raised19.not.i10.i, label %while.cond, label %err.propagate20

err.propagate20:                                  ; preds = %ifcont17, %err.cont17.i.i, %err.cont.i89, %err.cont17.i8.i
  store i8 0, ptr @__omni_err_flag, align 1
  %18 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i90 = icmp ne ptr %18, null
  %netmp.not.i.i96 = icmp eq ptr %.pre76.pre.i.pre, null
  %or.cond = select i1 %eqtmp.i.i90, i1 true, i1 %netmp.not.i.i96
  br i1 %or.cond, label %common.ret.sink.split, label %common.ret.sink.split.sink.split
}

define i8 @"Console.readChar()"() local_unnamed_addr {
entry:
  %0 = tail call i8 @"Console.readChar(Char*)"(ptr nonnull @utf8str.32)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  %common.ret.op = phi i8 [ 0, %err.propagate ], [ %0, %entry ]
  ret i8 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

define noundef i1 @"Console.readYesNo(Char*)"(ptr nofree readonly captures(none) %prompt) local_unnamed_addr {
entry:
  %line = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %line, i64 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %line, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %line, i8 0, i64 32, i1 false)
  br label %while.cond

while.cond:                                       ; preds = %err.cont17.i8.i, %entry
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %err.propagate

err.cont17.i.i.i:                                 ; preds = %while.cond
  %1 = tail call i32 @fputs(ptr readonly %prompt, ptr %0)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %err.cont17.i.i.i
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i10.i = icmp eq i8 %err.flag.i.i.i9.i, 0
  br i1 %err.raised.not.i.i.i10.i, label %err.cont.i.i.i, label %err.propagate

err.cont.i.i.i:                                   ; preds = %err.cont.i
  %3 = tail call i32 @fflush(ptr %2)
  %err.flag1.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i.i = icmp eq i8 %err.flag1.i.i.i, 0
  br i1 %err.raised2.not.i.i.i, label %err.cont4.i, label %err.propagate

err.cont4.i:                                      ; preds = %err.cont.i.i.i
  %4 = call i1 @"Console.readLine(Str.String*)"(ptr nonnull %line)
  %err.flag5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not.i = icmp eq i8 %err.flag5.i, 0
  br i1 %err.raised6.not.i, label %err.cont, label %err.propagate

common.ret.sink.split.sink.split:                 ; preds = %err.propagate, %err.propagate34, %err.propagate25, %err.propagate18, %err.propagate11, %err.propagate7, %err.propagate3
  %.pre76.pre.i.pre.lcssa338.sink = phi ptr [ %.pre76.pre.i.pre, %err.propagate25 ], [ %.pre76.pre.i.pre, %err.propagate18 ], [ %.pre76.pre.i.pre, %err.propagate11 ], [ %.pre76.pre.i.pre, %err.propagate7 ], [ %.pre76.pre.i.pre, %err.propagate3 ], [ %6, %err.propagate ], [ %.pre76.pre.i.pre, %err.propagate34 ]
  tail call void @free(ptr nonnull %.pre76.pre.i.pre.lcssa338.sink)
  br label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %common.ret.sink.split.sink.split, %err.propagate34, %then.i.i225, %err.propagate25, %err.propagate18, %then.i.i131, %err.propagate11, %err.propagate7, %err.propagate3, %then.i.i43, %err.propagate
  %common.ret.op.ph = phi i1 [ false, %err.propagate3 ], [ false, %err.propagate7 ], [ false, %err.propagate11 ], [ true, %then.i.i131 ], [ false, %err.propagate18 ], [ false, %err.propagate25 ], [ false, %err.propagate34 ], [ false, %then.i.i43 ], [ false, %then.i.i225 ], [ false, %err.propagate ], [ false, %common.ret.sink.split.sink.split ]
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %then30, %then.i.i225, %then.i.i43, %sc.rhs.i.i41, %then, %then14, %then.i.i131
  %common.ret.op = phi i1 [ false, %then.i.i43 ], [ false, %then.i.i225 ], [ true, %then.i.i131 ], [ false, %then30 ], [ true, %then14 ], [ false, %then ], [ false, %sc.rhs.i.i41 ], [ %common.ret.op.ph, %common.ret.sink.split ]
  ret i1 %common.ret.op

err.propagate:                                    ; preds = %err.cont4.i, %err.cont.i.i.i, %err.cont.i, %err.cont17.i.i.i, %while.cond
  store i8 0, ptr @__omni_err_flag, align 1
  %5 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i = icmp ne ptr %5, null
  %6 = load ptr, ptr %line, align 8
  %netmp.not.i.i = icmp eq ptr %6, null
  %or.cond340 = select i1 %eqtmp.i.i, i1 true, i1 %netmp.not.i.i
  br i1 %or.cond340, label %common.ret.sink.split, label %common.ret.sink.split.sink.split

err.cont:                                         ; preds = %err.cont4.i
  br i1 %4, label %ifcont, label %then

then:                                             ; preds = %err.cont
  %7 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i36 = icmp eq ptr %7, null
  br i1 %eqtmp.i.i36, label %sc.rhs.i.i41, label %common.ret

sc.rhs.i.i41:                                     ; preds = %then
  %8 = load ptr, ptr %line, align 8
  %netmp.not.i.i42 = icmp eq ptr %8, null
  br i1 %netmp.not.i.i42, label %common.ret, label %then.i.i43

then.i.i43:                                       ; preds = %sc.rhs.i.i41
  tail call void @free(ptr nonnull %8)
  %err.flag.i.i44 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i45 = icmp eq i8 %err.flag.i.i44, 0
  br i1 %err.raised.not.i.i45, label %common.ret, label %common.ret.sink.split

ifcont:                                           ; preds = %err.cont
  %9 = load i64, ptr %.fca.1.gep, align 8
  %ulttmp67.not.i = icmp eq i64 %9, 0
  %.pre76.pre.i.pre = load ptr, ptr %line, align 8
  br i1 %ulttmp67.not.i, label %ifcont.i, label %sc.rhs.i

sc.rhs.i:                                         ; preds = %ifcont, %while.body.i
  %start.068.i = phi i64 [ %addtmp.i, %while.body.i ], [ 0, %ifcont ]
  %index.ptr.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %start.068.i
  %load.index.i = load i8, ptr %index.ptr.i, align 1
  switch i8 %load.index.i, label %while.end.i [
    i8 32, label %while.body.i
    i8 13, label %while.body.i
    i8 10, label %while.body.i
    i8 9, label %while.body.i
  ]

while.body.i:                                     ; preds = %sc.rhs.i, %sc.rhs.i, %sc.rhs.i, %sc.rhs.i
  %addtmp.i = add nuw i64 %start.068.i, 1
  %exitcond.not.i = icmp eq i64 %addtmp.i, %9
  br i1 %exitcond.not.i, label %ifcont.i, label %sc.rhs.i

while.end.i:                                      ; preds = %sc.rhs.i
  %ugttmp72.i = icmp ugt i64 %9, %start.068.i
  br i1 %ugttmp72.i, label %sc.rhs6.i, label %while.end22.i

sc.rhs6.i:                                        ; preds = %while.end.i, %while.body19.i
  %end.073.i = phi i64 [ %subtmp21.i, %while.body19.i ], [ %9, %while.end.i ]
  %10 = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %end.073.i
  %index.ptr9.i = getelementptr i8, ptr %10, i64 -1
  %load.index10.i = load i8, ptr %index.ptr9.i, align 1
  switch i8 %load.index10.i, label %while.end22.i [
    i8 32, label %while.body19.i
    i8 13, label %while.body19.i
    i8 10, label %while.body19.i
    i8 9, label %while.body19.i
  ]

while.body19.i:                                   ; preds = %sc.rhs6.i, %sc.rhs6.i, %sc.rhs6.i, %sc.rhs6.i
  %subtmp21.i = add i64 %end.073.i, -1
  %ugttmp.i = icmp ugt i64 %subtmp21.i, %start.068.i
  br i1 %ugttmp.i, label %sc.rhs6.i, label %"Str.String.trim(Str.String*).exit"

while.end22.i:                                    ; preds = %sc.rhs6.i, %while.end.i
  %end.0.lcssa.i = phi i64 [ %9, %while.end.i ], [ %end.073.i, %sc.rhs6.i ]
  %subtmp25.i = sub i64 %end.0.lcssa.i, %start.068.i
  %ugttmp27.i = icmp ne i64 %start.068.i, 0
  %ugttmp31.i = icmp ne i64 %end.0.lcssa.i, %start.068.i
  %landtmp33.i = and i1 %ugttmp27.i, %ugttmp31.i
  br i1 %landtmp33.i, label %then.i, label %"Str.String.trim(Str.String*).exit"

then.i:                                           ; preds = %while.end22.i
  %ref.index.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %start.068.i
  tail call void @llvm.memmove.p0.p0.i64(ptr nonnull align 1 %.pre76.pre.i.pre, ptr align 1 %ref.index.i, i64 %subtmp25.i, i1 false)
  %err.flag36.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised37.not.i = icmp eq i8 %err.flag36.i, 0
  br i1 %err.raised37.not.i, label %"Str.String.trim(Str.String*).exit", label %err.propagate3

ifcont.i:                                         ; preds = %while.body.i, %ifcont
  %netmp.not.i = icmp eq ptr %.pre76.pre.i.pre, null
  br i1 %netmp.not.i, label %err.cont.i66, label %"Str.String.trim(Str.String*).exit"

"Str.String.trim(Str.String*).exit":              ; preds = %while.body19.i, %while.end22.i, %then.i, %ifcont.i
  %subtmp259093.i = phi i64 [ 0, %ifcont.i ], [ %subtmp25.i, %while.end22.i ], [ %subtmp25.i, %then.i ], [ 0, %while.body19.i ]
  store i64 %subtmp259093.i, ptr %.fca.1.gep, align 8
  %index.ptr44.i = getelementptr i8, ptr %.pre76.pre.i.pre, i64 %subtmp259093.i
  store i8 0, ptr %index.ptr44.i, align 1
  %err.flag1.pr.pre = load i8, ptr @__omni_err_flag, align 1
  %11 = icmp eq i8 %err.flag1.pr.pre, 0
  br i1 %11, label %err.cont.i66, label %err.propagate3

err.propagate3:                                   ; preds = %"Str.String.trim(Str.String*).exit", %then.i
  store i8 0, ptr @__omni_err_flag, align 1
  %12 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i50 = icmp eq ptr %12, null
  br i1 %eqtmp.i.i50, label %common.ret.sink.split.sink.split, label %common.ret.sink.split

err.cont.i66:                                     ; preds = %ifcont.i, %"Str.String.trim(Str.String*).exit"
  %13 = phi i64 [ %subtmp259093.i, %"Str.String.trim(Str.String*).exit" ], [ %9, %ifcont.i ]
  switch i64 %13, label %ifcont31 [
    i64 1, label %err.cont5.i
    i64 3, label %err.cont5.i91.preheader
    i64 2, label %err.cont5.i185.preheader
  ]

err.cont5.i:                                      ; preds = %err.cont.i66
  %load.index.i69 = load i8, ptr %.pre76.pre.i.pre, align 1
  %int.cast.i.i = zext i8 %load.index.i69 to i32
  %14 = tail call i32 @tolower(i32 %int.cast.i.i)
  %err.flag6.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised7.not.i = icmp eq i8 %err.flag6.i, 0
  br i1 %err.raised7.not.i, label %err.cont17.i, label %err.propagate7

err.cont17.i:                                     ; preds = %err.cont5.i
  %15 = tail call i32 @tolower(i32 121)
  %err.flag18.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i = icmp eq i8 %err.flag18.i, 0
  br i1 %err.raised19.not.i, label %err.cont21.i, label %err.propagate7

err.cont21.i:                                     ; preds = %err.cont17.i
  %netmp22.not.i = icmp eq i32 %14, %15
  br i1 %netmp22.not.i, label %then14, label %err.cont5.i144

err.propagate7:                                   ; preds = %err.cont17.i, %err.cont5.i
  store i8 0, ptr @__omni_err_flag, align 1
  %16 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i71 = icmp eq ptr %16, null
  br i1 %eqtmp.i.i71, label %common.ret.sink.split.sink.split, label %common.ret.sink.split

err.cont5.i91.preheader:                          ; preds = %err.cont.i66
  %load.index.i95 = load i8, ptr %.pre76.pre.i.pre, align 1
  %int.cast.i.i96 = zext i8 %load.index.i95 to i32
  %17 = tail call i32 @tolower(i32 %int.cast.i.i96)
  %err.flag6.i97 = load i8, ptr @__omni_err_flag, align 1
  %err.raised7.not.i98 = icmp eq i8 %err.flag6.i97, 0
  br i1 %err.raised7.not.i98, label %err.cont17.i99, label %err.propagate11

for.cond.i107:                                    ; preds = %err.cont21.i105
  %index.ptr.i94.1 = getelementptr i8, ptr %.pre76.pre.i.pre, i64 1
  %load.index.i95.1 = load i8, ptr %index.ptr.i94.1, align 1
  %int.cast.i.i96.1 = zext i8 %load.index.i95.1 to i32
  %18 = tail call i32 @tolower(i32 %int.cast.i.i96.1)
  %err.flag6.i97.1 = load i8, ptr @__omni_err_flag, align 1
  %err.raised7.not.i98.1 = icmp eq i8 %err.flag6.i97.1, 0
  br i1 %err.raised7.not.i98.1, label %err.cont17.i99.1, label %err.propagate11

err.cont17.i99.1:                                 ; preds = %for.cond.i107
  %19 = tail call i32 @tolower(i32 101)
  %err.flag18.i103.1 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i104.1 = icmp eq i8 %err.flag18.i103.1, 0
  br i1 %err.raised19.not.i104.1, label %err.cont21.i105.1, label %err.propagate11

err.cont21.i105.1:                                ; preds = %err.cont17.i99.1
  %netmp22.not.i106.1 = icmp eq i32 %18, %19
  br i1 %netmp22.not.i106.1, label %for.cond.i107.1, label %ifcont31

for.cond.i107.1:                                  ; preds = %err.cont21.i105.1
  %index.ptr.i94.2 = getelementptr i8, ptr %.pre76.pre.i.pre, i64 2
  %load.index.i95.2 = load i8, ptr %index.ptr.i94.2, align 1
  %int.cast.i.i96.2 = zext i8 %load.index.i95.2 to i32
  %20 = tail call i32 @tolower(i32 %int.cast.i.i96.2)
  %err.flag6.i97.2 = load i8, ptr @__omni_err_flag, align 1
  %err.raised7.not.i98.2 = icmp eq i8 %err.flag6.i97.2, 0
  br i1 %err.raised7.not.i98.2, label %err.cont17.i99.2, label %err.propagate11

err.cont17.i99.2:                                 ; preds = %for.cond.i107.1
  %21 = tail call i32 @tolower(i32 115)
  %err.flag18.i103.2 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i104.2 = icmp eq i8 %err.flag18.i103.2, 0
  br i1 %err.raised19.not.i104.2, label %err.cont21.i105.2, label %err.propagate11

err.cont21.i105.2:                                ; preds = %err.cont17.i99.2
  %netmp22.not.i106.2 = icmp eq i32 %20, %21
  br i1 %netmp22.not.i106.2, label %then14, label %ifcont31

err.cont17.i99:                                   ; preds = %err.cont5.i91.preheader
  %22 = tail call i32 @tolower(i32 121)
  %err.flag18.i103 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i104 = icmp eq i8 %err.flag18.i103, 0
  br i1 %err.raised19.not.i104, label %err.cont21.i105, label %err.propagate11

err.cont21.i105:                                  ; preds = %err.cont17.i99
  %netmp22.not.i106 = icmp eq i32 %17, %22
  br i1 %netmp22.not.i106, label %for.cond.i107, label %ifcont31

err.propagate11:                                  ; preds = %err.cont17.i99, %err.cont5.i91.preheader, %for.cond.i107, %err.cont17.i99.1, %for.cond.i107.1, %err.cont17.i99.2
  store i8 0, ptr @__omni_err_flag, align 1
  %23 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i112 = icmp eq ptr %23, null
  br i1 %eqtmp.i.i112, label %common.ret.sink.split.sink.split, label %common.ret.sink.split

then14:                                           ; preds = %err.cont21.i105.2, %err.cont21.i
  %24 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i124 = icmp eq ptr %24, null
  br i1 %eqtmp.i.i124, label %then.i.i131, label %common.ret

then.i.i131:                                      ; preds = %then14
  tail call void @free(ptr nonnull %.pre76.pre.i.pre)
  %err.flag.i.i132 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i133 = icmp eq i8 %err.flag.i.i132, 0
  br i1 %err.raised.not.i.i133, label %common.ret, label %common.ret.sink.split

err.cont5.i144:                                   ; preds = %err.cont21.i
  %load.index.i148 = load i8, ptr %.pre76.pre.i.pre, align 1
  %int.cast.i.i149 = zext i8 %load.index.i148 to i32
  %25 = tail call i32 @tolower(i32 %int.cast.i.i149)
  %err.flag6.i150 = load i8, ptr @__omni_err_flag, align 1
  %err.raised7.not.i151 = icmp eq i8 %err.flag6.i150, 0
  br i1 %err.raised7.not.i151, label %err.cont17.i152, label %err.propagate18

err.cont17.i152:                                  ; preds = %err.cont5.i144
  %26 = tail call i32 @tolower(i32 110)
  %err.flag18.i156 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i157 = icmp eq i8 %err.flag18.i156, 0
  br i1 %err.raised19.not.i157, label %err.cont21.i158, label %err.propagate18

err.cont21.i158:                                  ; preds = %err.cont17.i152
  %netmp22.not.i159 = icmp eq i32 %25, %26
  br i1 %netmp22.not.i159, label %then30, label %ifcont31

err.propagate18:                                  ; preds = %err.cont17.i152, %err.cont5.i144
  store i8 0, ptr @__omni_err_flag, align 1
  %27 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i165 = icmp eq ptr %27, null
  br i1 %eqtmp.i.i165, label %common.ret.sink.split.sink.split, label %common.ret.sink.split

err.cont5.i185.preheader:                         ; preds = %err.cont.i66
  %load.index.i189 = load i8, ptr %.pre76.pre.i.pre, align 1
  %int.cast.i.i190 = zext i8 %load.index.i189 to i32
  %28 = tail call i32 @tolower(i32 %int.cast.i.i190)
  %err.flag6.i191 = load i8, ptr @__omni_err_flag, align 1
  %err.raised7.not.i192 = icmp eq i8 %err.flag6.i191, 0
  br i1 %err.raised7.not.i192, label %err.cont17.i193, label %err.propagate25

for.cond.i201:                                    ; preds = %err.cont21.i199
  %index.ptr.i188.1 = getelementptr i8, ptr %.pre76.pre.i.pre, i64 1
  %load.index.i189.1 = load i8, ptr %index.ptr.i188.1, align 1
  %int.cast.i.i190.1 = zext i8 %load.index.i189.1 to i32
  %29 = tail call i32 @tolower(i32 %int.cast.i.i190.1)
  %err.flag6.i191.1 = load i8, ptr @__omni_err_flag, align 1
  %err.raised7.not.i192.1 = icmp eq i8 %err.flag6.i191.1, 0
  br i1 %err.raised7.not.i192.1, label %err.cont17.i193.1, label %err.propagate25

err.cont17.i193.1:                                ; preds = %for.cond.i201
  %30 = tail call i32 @tolower(i32 111)
  %err.flag18.i197.1 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i198.1 = icmp eq i8 %err.flag18.i197.1, 0
  br i1 %err.raised19.not.i198.1, label %err.cont21.i199.1, label %err.propagate25

err.cont21.i199.1:                                ; preds = %err.cont17.i193.1
  %netmp22.not.i200.1 = icmp eq i32 %29, %30
  br i1 %netmp22.not.i200.1, label %then30, label %ifcont31

err.cont17.i193:                                  ; preds = %err.cont5.i185.preheader
  %31 = tail call i32 @tolower(i32 110)
  %err.flag18.i197 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i198 = icmp eq i8 %err.flag18.i197, 0
  br i1 %err.raised19.not.i198, label %err.cont21.i199, label %err.propagate25

err.cont21.i199:                                  ; preds = %err.cont17.i193
  %netmp22.not.i200 = icmp eq i32 %28, %31
  br i1 %netmp22.not.i200, label %for.cond.i201, label %ifcont31

err.propagate25:                                  ; preds = %err.cont17.i193, %err.cont5.i185.preheader, %for.cond.i201, %err.cont17.i193.1
  store i8 0, ptr @__omni_err_flag, align 1
  %32 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i206 = icmp eq ptr %32, null
  br i1 %eqtmp.i.i206, label %common.ret.sink.split.sink.split, label %common.ret.sink.split

then30:                                           ; preds = %err.cont21.i199.1, %err.cont21.i158
  %33 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i218 = icmp eq ptr %33, null
  br i1 %eqtmp.i.i218, label %then.i.i225, label %common.ret

then.i.i225:                                      ; preds = %then30
  tail call void @free(ptr nonnull %.pre76.pre.i.pre)
  %err.flag.i.i226 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i227 = icmp eq i8 %err.flag.i.i226, 0
  br i1 %err.raised.not.i.i227, label %common.ret, label %common.ret.sink.split

ifcont31:                                         ; preds = %err.cont.i66, %err.cont21.i199, %err.cont21.i199.1, %err.cont21.i158, %err.cont21.i105, %err.cont21.i105.1, %err.cont21.i105.2
  %34 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i = icmp eq i8 %err.flag.i.i.i, 0
  br i1 %err.raised.not.i.i.i, label %err.cont17.i.i, label %err.propagate34

err.cont17.i.i:                                   ; preds = %ifcont31
  %35 = tail call i64 @fwrite(ptr nonnull @utf8str.29, i64 21, i64 1, ptr %34)
  %err.flag18.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i = icmp eq i8 %err.flag18.i.i, 0
  br i1 %err.raised19.not.i.i, label %err.cont.i231, label %err.propagate34

err.cont.i231:                                    ; preds = %err.cont17.i.i
  %36 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i6.i = icmp eq i8 %err.flag.i.i5.i, 0
  br i1 %err.raised.not.i.i6.i, label %err.cont17.i8.i, label %err.propagate34

err.cont17.i8.i:                                  ; preds = %err.cont.i231
  %fputc.i = tail call i32 @fputc(i32 10, ptr %36)
  %err.flag18.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i10.i = icmp eq i8 %err.flag18.i9.i, 0
  br i1 %err.raised19.not.i10.i, label %while.cond, label %err.propagate34

err.propagate34:                                  ; preds = %ifcont31, %err.cont17.i.i, %err.cont.i231, %err.cont17.i8.i
  store i8 0, ptr @__omni_err_flag, align 1
  %37 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i232 = icmp ne ptr %37, null
  %netmp.not.i.i238 = icmp eq ptr %.pre76.pre.i.pre, null
  %or.cond = select i1 %eqtmp.i.i232, i1 true, i1 %netmp.not.i.i238
  br i1 %or.cond, label %common.ret.sink.split, label %common.ret.sink.split.sink.split
}

define void @"Console.pause()"() local_unnamed_addr {
entry:
  %line = alloca %Str.String, align 8
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %line, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %line, i8 0, i64 32, i1 false)
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i.i = icmp eq i8 %err.flag.i.i.i.i, 0
  br i1 %err.raised.not.i.i.i.i, label %err.cont17.i.i.i, label %common.ret.sink.split

err.cont17.i.i.i:                                 ; preds = %entry
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.30, i64 26, i64 1, ptr %0)
  %err.flag18.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not.i.i.i = icmp eq i8 %err.flag18.i.i.i, 0
  br i1 %err.raised19.not.i.i.i, label %err.cont.i, label %err.propagate.thread18

err.cont.i:                                       ; preds = %err.cont17.i.i.i
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i.i9.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i.i10.i = icmp eq i8 %err.flag.i.i.i9.i, 0
  br i1 %err.raised.not.i.i.i10.i, label %err.cont.i.i.i, label %err.propagate.thread18

err.cont.i.i.i:                                   ; preds = %err.cont.i
  %3 = tail call i32 @fflush(ptr %2)
  %err.flag1.i.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i.i = icmp eq i8 %err.flag1.i.i.i, 0
  br i1 %err.raised2.not.i.i.i, label %err.cont4.i, label %err.propagate.thread18

err.cont4.i:                                      ; preds = %err.cont.i.i.i
  %4 = call i1 @"Console.readLine(Str.String*)"(ptr nonnull %line)
  %err.flag5.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not.i = icmp eq i8 %err.flag5.i, 0
  %.pr.pre = load ptr, ptr %.fca.3.gep, align 8
  br i1 %err.raised6.not.i, label %err.cont, label %err.propagate

common.ret.sink.split:                            ; preds = %then.i.i8, %then.i.i, %entry, %sc.rhs.i.i, %err.propagate
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %then.i.i8, %sc.rhs.i.i6, %err.cont
  ret void

err.propagate.thread18:                           ; preds = %err.cont.i.i.i, %err.cont.i, %err.cont17.i.i.i
  store i8 0, ptr @__omni_err_flag, align 1
  br label %sc.rhs.i.i

err.propagate:                                    ; preds = %err.cont4.i
  store i8 0, ptr @__omni_err_flag, align 1
  %eqtmp.i.i = icmp eq ptr %.pr.pre, null
  br i1 %eqtmp.i.i, label %sc.rhs.i.i, label %common.ret.sink.split

sc.rhs.i.i:                                       ; preds = %err.propagate, %err.propagate.thread18
  %.pre = load ptr, ptr %line, align 8
  %netmp.not.i.i = icmp eq ptr %.pre, null
  br i1 %netmp.not.i.i, label %common.ret.sink.split, label %then.i.i

then.i.i:                                         ; preds = %sc.rhs.i.i
  tail call void @free(ptr nonnull %.pre)
  br label %common.ret.sink.split

err.cont:                                         ; preds = %err.cont4.i
  %eqtmp.i.i1 = icmp eq ptr %.pr.pre, null
  br i1 %eqtmp.i.i1, label %sc.rhs.i.i6, label %common.ret

sc.rhs.i.i6:                                      ; preds = %err.cont
  %5 = load ptr, ptr %line, align 8
  %netmp.not.i.i7 = icmp eq ptr %5, null
  br i1 %netmp.not.i.i7, label %common.ret, label %then.i.i8

then.i.i8:                                        ; preds = %sc.rhs.i.i6
  tail call void @free(ptr nonnull %5)
  %err.flag.i.i9 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i10 = icmp eq i8 %err.flag.i.i9, 0
  br i1 %err.raised.not.i.i10, label %common.ret, label %common.ret.sink.split
}

define void @"Console.clear()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont17.i, label %err.propagate

err.cont17.i:                                     ; preds = %entry
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.31, i64 7, i64 1, ptr %0)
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
define void @"Str.String.constructor(Str.String*,Char*)"(ptr nofree captures(none) initializes((0, 32)) %this, ptr nofree readonly captures(address_is_null) %src) local_unnamed_addr #11 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %netmp.not = icmp eq ptr %src, null
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(32) %this, i8 0, i64 32, i1 false)
  br i1 %netmp.not, label %common.ret, label %then

then:                                             ; preds = %entry
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %then
  %1 = tail call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %src)
  %2 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %this, i64 %1)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont.i.i, label %err.propagate

err.cont.i.i:                                     ; preds = %err.cont.i
  br i1 %2, label %ifcont.i.i, label %common.ret

ifcont.i.i:                                       ; preds = %err.cont.i.i
  %3 = load ptr, ptr %this, align 8
  %4 = load i64, ptr %0, align 8
  %ref.index.i.i = getelementptr i8, ptr %3, i64 %4
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i, ptr nonnull readonly align 1 %src, i64 %1, i1 false)
  %err.flag2.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i = icmp eq i8 %err.flag2.i.i, 0
  br i1 %err.raised3.not.i.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", label %err.propagate

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i": ; preds = %ifcont.i.i
  %5 = load i64, ptr %0, align 8
  %addtmp7.i.i = add i64 %5, %1
  store i64 %addtmp7.i.i, ptr %0, align 8
  %6 = load ptr, ptr %this, align 8
  %index.ptr.i.i = getelementptr i8, ptr %6, i64 %addtmp7.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  %err.flag2.pr.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.pr.i, 0
  br i1 %err.raised3.not.i, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %err.cont.i.i, %entry, %err.propagate
  ret void

err.propagate:                                    ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %ifcont.i.i, %err.cont.i, %then
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define void @"Str.String.constructor(Str.String*,&Str.String)"(ptr nofree captures(none) initializes((0, 32)) %this, ptr nofree readonly captures(none) %o) local_unnamed_addr #12 {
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
define void @"Str.String.destructor(Str.String*)"(ptr nofree captures(none) %this) local_unnamed_addr #13 {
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
define noundef i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nofree captures(none) %this, i64 %n) local_unnamed_addr #11 {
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
define void @"Str.String.free(Str.String*)"(ptr nofree captures(none) %this) local_unnamed_addr #13 {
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

; Function Attrs: nofree norecurse nosync nounwind memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define noundef i1 @"Str.String.isBlank(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #16 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ulttmp7 = icmp eq i64 %1, 0
  br i1 %ulttmp7, label %common.ret, label %for.body.lr.ph

for.body.lr.ph:                                   ; preds = %entry
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %for.body.lr.ph.split.us, label %err.propagate

for.body.lr.ph.split.us:                          ; preds = %for.body.lr.ph
  %2 = load ptr, ptr %this, align 8
  br label %for.body.us

for.body.us:                                      ; preds = %ifcont.us, %for.body.lr.ph.split.us
  %i.08.us = phi i32 [ 0, %for.body.lr.ph.split.us ], [ %addtmp.us, %ifcont.us ]
  %sext.us = sext i32 %i.08.us to i64
  %index.ptr.us = getelementptr i8, ptr %2, i64 %sext.us
  %load.index.us = load i8, ptr %index.ptr.us, align 1
  switch i8 %load.index.us, label %common.ret [
    i8 32, label %ifcont.us
    i8 13, label %ifcont.us
    i8 10, label %ifcont.us
    i8 9, label %ifcont.us
  ]

ifcont.us:                                        ; preds = %for.body.us, %for.body.us, %for.body.us, %for.body.us
  %addtmp.us = add i32 %i.08.us, 1
  %widen.us = zext i32 %addtmp.us to i64
  %ulttmp.us.not = icmp ugt i64 %1, %widen.us
  br i1 %ulttmp.us.not, label %for.body.us, label %common.ret

common.ret:                                       ; preds = %ifcont.us, %for.body.us, %entry, %err.propagate
  %ulttmp6 = phi i1 [ false, %err.propagate ], [ true, %entry ], [ true, %ifcont.us ], [ false, %for.body.us ]
  ret i1 %ulttmp6

err.propagate:                                    ; preds = %for.body.lr.ph
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(argmem: read)
define nonnull ptr @"Str.String.cstr(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #15 {
entry:
  %0 = load ptr, ptr %this, align 8
  %eqtmp = icmp eq ptr %0, null
  %spec.select = select i1 %eqtmp, ptr @utf8str.32, ptr %0
  ret ptr %spec.select
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.operator==(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %other) local_unnamed_addr #17 {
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
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %0
  %1 = tail call i32 @strcmp(ptr noundef nonnull dereferenceable(1) %spec.select.i, ptr noundef nonnull dereferenceable(1) %other)
  %eqtmp = icmp eq i32 %1, 0
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none)
define i8 @"Str.String.operator[](Str.String*,UInt64)"(ptr nofree readonly captures(none) %this, i64 %i) local_unnamed_addr #18 {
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
define void @"Str.String.operator+=(Str.String*,Char*)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %src) local_unnamed_addr #11 {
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
define %Str.String @"Str.String.operator+(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %other) local_unnamed_addr #11 {
entry:
  %out = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %out, i64 8
  %.fca.2.gep = getelementptr inbounds nuw i8, ptr %out, i64 16
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %out, i64 24
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %out, i8 0, i64 24, i1 false)
  %1 = load ptr, ptr %0, align 8
  store ptr %1, ptr %.fca.3.gep, align 8
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %2, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %2
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont8, %"Str.String.destructor(Str.String*).exit41", %"Str.String.destructor(Str.String*).exit22", %err.propagate
  %common.ret.op = phi %Str.String [ zeroinitializer, %err.propagate ], [ zeroinitializer, %"Str.String.destructor(Str.String*).exit22" ], [ zeroinitializer, %"Str.String.destructor(Str.String*).exit41" ], [ %out.val.fca.3.insert, %err.cont8 ]
  ret %Str.String %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %entry
  %3 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %4 = load i64, ptr %3, align 8
  %5 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %4)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i9 = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i9, label %err.cont.i, label %err.propagate3

err.cont.i:                                       ; preds = %err.cont
  %.pre = load i64, ptr %.fca.1.gep, align 8
  br i1 %5, label %ifcont.i, label %err.cont.i26

ifcont.i:                                         ; preds = %err.cont.i
  %6 = load ptr, ptr %out, align 8
  %ref.index.i = getelementptr i8, ptr %6, i64 %.pre
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %spec.select.i, i64 %4, i1 false)
  %err.flag2.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.i, 0
  br i1 %err.raised3.not.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit", label %err.propagate3

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %ifcont.i
  %addtmp7.i = add i64 %.pre, %4
  store i64 %addtmp7.i, ptr %.fca.1.gep, align 8
  %index.ptr.i = getelementptr i8, ptr %6, i64 %addtmp7.i
  store i8 0, ptr %index.ptr.i, align 1
  %err.flag1.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not = icmp eq i8 %err.flag1.pr, 0
  br i1 %err.raised2.not, label %err.cont.i26, label %err.propagate3

err.propagate3:                                   ; preds = %ifcont.i, %err.cont, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  store i8 0, ptr @__omni_err_flag, align 1
  %7 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i11 = icmp eq ptr %7, null
  br i1 %eqtmp.i.i11, label %sc.rhs.i.i16, label %"Str.String.destructor(Str.String*).exit22"

sc.rhs.i.i16:                                     ; preds = %err.propagate3
  %8 = load ptr, ptr %out, align 8
  %netmp.not.i.i17 = icmp eq ptr %8, null
  br i1 %netmp.not.i.i17, label %"Str.String.destructor(Str.String*).exit22", label %then.i.i18

then.i.i18:                                       ; preds = %sc.rhs.i.i16
  tail call void @free(ptr nonnull %8)
  br label %"Str.String.destructor(Str.String*).exit22"

"Str.String.destructor(Str.String*).exit22":      ; preds = %err.propagate3, %sc.rhs.i.i16, %then.i.i18
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont.i26:                                     ; preds = %err.cont.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  %9 = phi i64 [ %.pre, %err.cont.i ], [ %addtmp7.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit" ]
  %10 = tail call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %other)
  %addtmp.i.i = add i64 %9, %10
  %11 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %addtmp.i.i)
  %err.flag.i.i27 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i28 = icmp eq i8 %err.flag.i.i27, 0
  br i1 %err.raised.not.i.i28, label %err.cont.i.i, label %err.propagate7

err.cont.i.i:                                     ; preds = %err.cont.i26
  %out.val.fca.0.load.pre = load ptr, ptr %out, align 8
  %out.val.fca.1.load.pre = load i64, ptr %.fca.1.gep, align 8
  br i1 %11, label %ifcont.i.i, label %err.cont8

ifcont.i.i:                                       ; preds = %err.cont.i.i
  %ref.index.i.i = getelementptr i8, ptr %out.val.fca.0.load.pre, i64 %out.val.fca.1.load.pre
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i, ptr nonnull readonly align 1 %other, i64 %10, i1 false)
  %err.flag2.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i = icmp eq i8 %err.flag2.i.i, 0
  br i1 %err.raised3.not.i.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", label %err.propagate7

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i": ; preds = %ifcont.i.i
  %addtmp7.i.i = add i64 %out.val.fca.1.load.pre, %10
  %index.ptr.i.i = getelementptr i8, ptr %out.val.fca.0.load.pre, i64 %addtmp7.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  %err.flag2.pr.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i29 = icmp eq i8 %err.flag2.pr.i, 0
  br i1 %err.raised3.not.i29, label %err.cont8, label %err.propagate7

err.propagate7:                                   ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %ifcont.i.i, %err.cont.i26
  store i8 0, ptr @__omni_err_flag, align 1
  %12 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i30 = icmp eq ptr %12, null
  br i1 %eqtmp.i.i30, label %sc.rhs.i.i35, label %"Str.String.destructor(Str.String*).exit41"

sc.rhs.i.i35:                                     ; preds = %err.propagate7
  %13 = load ptr, ptr %out, align 8
  %netmp.not.i.i36 = icmp eq ptr %13, null
  br i1 %netmp.not.i.i36, label %"Str.String.destructor(Str.String*).exit41", label %then.i.i37

then.i.i37:                                       ; preds = %sc.rhs.i.i35
  tail call void @free(ptr nonnull %13)
  br label %"Str.String.destructor(Str.String*).exit41"

"Str.String.destructor(Str.String*).exit41":      ; preds = %err.propagate7, %sc.rhs.i.i35, %then.i.i37
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont8:                                        ; preds = %err.cont.i.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i"
  %out.val.fca.1.load = phi i64 [ %out.val.fca.1.load.pre, %err.cont.i.i ], [ %addtmp7.i.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i" ]
  %out.val.fca.0.insert = insertvalue %Str.String poison, ptr %out.val.fca.0.load.pre, 0
  %out.val.fca.1.insert = insertvalue %Str.String %out.val.fca.0.insert, i64 %out.val.fca.1.load, 1
  %out.val.fca.2.load = load i64, ptr %.fca.2.gep, align 8
  %out.val.fca.2.insert = insertvalue %Str.String %out.val.fca.1.insert, i64 %out.val.fca.2.load, 2
  %out.val.fca.3.load = load ptr, ptr %.fca.3.gep, align 8
  %out.val.fca.3.insert = insertvalue %Str.String %out.val.fca.2.insert, ptr %out.val.fca.3.load, 3
  br label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define %Str.String @"Str.String.operator+(Str.String*,Str.String)"(ptr nofree readonly captures(none) %this, %Str.String %other) local_unnamed_addr #11 {
entry:
  %out = alloca %Str.String, align 8
  %other.addr = alloca %Str.String, align 8
  %other.fca.0.extract = extractvalue %Str.String %other, 0
  store ptr %other.fca.0.extract, ptr %other.addr, align 8
  %other.fca.1.extract = extractvalue %Str.String %other, 1
  %other.fca.1.gep = getelementptr inbounds nuw i8, ptr %other.addr, i64 8
  store i64 %other.fca.1.extract, ptr %other.fca.1.gep, align 8
  %other.fca.2.extract = extractvalue %Str.String %other, 2
  %other.fca.2.gep = getelementptr inbounds nuw i8, ptr %other.addr, i64 16
  store i64 %other.fca.2.extract, ptr %other.fca.2.gep, align 8
  %other.fca.3.extract = extractvalue %Str.String %other, 3
  %other.fca.3.gep = getelementptr inbounds nuw i8, ptr %other.addr, i64 24
  store ptr %other.fca.3.extract, ptr %other.fca.3.gep, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %out, i64 8
  %.fca.2.gep = getelementptr inbounds nuw i8, ptr %out, i64 16
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %out, i64 24
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %out, i8 0, i64 24, i1 false)
  %1 = load ptr, ptr %0, align 8
  store ptr %1, ptr %.fca.3.gep, align 8
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %2, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %2
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont12, %"Str.String.destructor(Str.String*).exit115", %"Str.String.destructor(Str.String*).exit50", %"Str.String.destructor(Str.String*).exit24"
  %common.ret.op = phi %Str.String [ zeroinitializer, %"Str.String.destructor(Str.String*).exit24" ], [ zeroinitializer, %"Str.String.destructor(Str.String*).exit50" ], [ %out.val.fca.3.insert, %err.cont12 ], [ zeroinitializer, %"Str.String.destructor(Str.String*).exit115" ]
  ret %Str.String %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 0, ptr @__omni_err_flag, align 1
  %eqtmp.i.i13 = icmp ne ptr %other.fca.3.extract, null
  %netmp.not.i.i19 = icmp eq ptr %other.fca.0.extract, null
  %or.cond = select i1 %eqtmp.i.i13, i1 true, i1 %netmp.not.i.i19
  br i1 %or.cond, label %"Str.String.destructor(Str.String*).exit24", label %then.i.i20

then.i.i20:                                       ; preds = %err.propagate
  tail call void @free(ptr nonnull %other.fca.0.extract)
  br label %"Str.String.destructor(Str.String*).exit24"

"Str.String.destructor(Str.String*).exit24":      ; preds = %err.propagate, %then.i.i20
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %entry
  %3 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %4 = load i64, ptr %3, align 8
  %5 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %4)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i25 = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i25, label %err.cont.i, label %err.propagate3

err.cont.i:                                       ; preds = %err.cont
  %.pre = load i64, ptr %.fca.1.gep, align 8
  br i1 %5, label %ifcont.i, label %err.cont8

ifcont.i:                                         ; preds = %err.cont.i
  %6 = load ptr, ptr %out, align 8
  %ref.index.i = getelementptr i8, ptr %6, i64 %.pre
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %spec.select.i, i64 %4, i1 false)
  %err.flag2.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.i, 0
  br i1 %err.raised3.not.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit", label %err.propagate3

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %ifcont.i
  %addtmp7.i = add i64 %.pre, %4
  store i64 %addtmp7.i, ptr %.fca.1.gep, align 8
  %index.ptr.i = getelementptr i8, ptr %6, i64 %addtmp7.i
  store i8 0, ptr %index.ptr.i, align 1
  %err.flag1.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not = icmp eq i8 %err.flag1.pr, 0
  br i1 %err.raised2.not, label %err.cont8, label %err.propagate3

err.propagate3:                                   ; preds = %ifcont.i, %err.cont, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  store i8 0, ptr @__omni_err_flag, align 1
  %7 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i27 = icmp eq ptr %7, null
  br i1 %eqtmp.i.i27, label %sc.rhs.i.i32, label %"Str.String.destructor(Str.String*).exit38"

sc.rhs.i.i32:                                     ; preds = %err.propagate3
  %8 = load ptr, ptr %out, align 8
  %netmp.not.i.i33 = icmp eq ptr %8, null
  br i1 %netmp.not.i.i33, label %"Str.String.destructor(Str.String*).exit38", label %then.i.i34

then.i.i34:                                       ; preds = %sc.rhs.i.i32
  tail call void @free(ptr nonnull %8)
  %err.flag.i.i35 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i36 = icmp eq i8 %err.flag.i.i35, 0
  br i1 %err.raised.not.i.i36, label %"Str.String.destructor(Str.String*).exit38", label %"Str.String.destructor(Str.String*).exit38.thread"

"Str.String.destructor(Str.String*).exit38":      ; preds = %err.propagate3, %sc.rhs.i.i32, %then.i.i34
  %eqtmp.i.i39 = icmp ne ptr %other.fca.3.extract, null
  %netmp.not.i.i45 = icmp eq ptr %other.fca.0.extract, null
  %or.cond126 = select i1 %eqtmp.i.i39, i1 true, i1 %netmp.not.i.i45
  br i1 %or.cond126, label %"Str.String.destructor(Str.String*).exit50", label %then.i.i46

"Str.String.destructor(Str.String*).exit38.thread": ; preds = %then.i.i34
  store i8 1, ptr @__omni_err_flag, align 1
  %eqtmp.i.i39132 = icmp ne ptr %other.fca.3.extract, null
  %netmp.not.i.i45133 = icmp eq ptr %other.fca.0.extract, null
  %or.cond126134 = select i1 %eqtmp.i.i39132, i1 true, i1 %netmp.not.i.i45133
  br i1 %or.cond126134, label %"Str.String.destructor(Str.String*).exit50", label %then.i.i46

then.i.i46:                                       ; preds = %"Str.String.destructor(Str.String*).exit38.thread", %"Str.String.destructor(Str.String*).exit38"
  tail call void @free(ptr nonnull %other.fca.0.extract)
  br label %"Str.String.destructor(Str.String*).exit50"

"Str.String.destructor(Str.String*).exit50":      ; preds = %then.i.i46, %"Str.String.destructor(Str.String*).exit38.thread", %"Str.String.destructor(Str.String*).exit38"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont8:                                        ; preds = %err.cont.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  %9 = phi i64 [ %.pre, %err.cont.i ], [ %addtmp7.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit" ]
  %eqtmp.i51 = icmp eq ptr %other.fca.0.extract, null
  %spec.select.i52 = select i1 %eqtmp.i51, ptr @utf8str.32, ptr %other.fca.0.extract
  %addtmp.i77 = add i64 %9, %other.fca.1.extract
  %10 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %addtmp.i77)
  %err.flag.i78 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i79 = icmp eq i8 %err.flag.i78, 0
  br i1 %err.raised.not.i79, label %err.cont.i82, label %err.propagate11

err.cont.i82:                                     ; preds = %err.cont8
  %out.val.fca.0.load.pre = load ptr, ptr %out, align 8
  %out.val.fca.1.load.pre = load i64, ptr %.fca.1.gep, align 8
  br i1 %10, label %ifcont.i83, label %err.cont12

ifcont.i83:                                       ; preds = %err.cont.i82
  %ref.index.i84 = getelementptr i8, ptr %out.val.fca.0.load.pre, i64 %out.val.fca.1.load.pre
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i84, ptr nonnull readonly align 1 %spec.select.i52, i64 %other.fca.1.extract, i1 false)
  %err.flag2.i85 = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i86 = icmp eq i8 %err.flag2.i85, 0
  br i1 %err.raised3.not.i86, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit91", label %err.propagate11

"Str.String.appendN(Str.String*,Char*,UInt64).exit91": ; preds = %ifcont.i83
  %addtmp7.i89 = add i64 %out.val.fca.1.load.pre, %other.fca.1.extract
  %index.ptr.i90 = getelementptr i8, ptr %out.val.fca.0.load.pre, i64 %addtmp7.i89
  store i8 0, ptr %index.ptr.i90, align 1
  %err.flag9.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised10.not = icmp eq i8 %err.flag9.pr, 0
  br i1 %err.raised10.not, label %err.cont12, label %err.propagate11

err.propagate11:                                  ; preds = %ifcont.i83, %err.cont8, %"Str.String.appendN(Str.String*,Char*,UInt64).exit91"
  store i8 0, ptr @__omni_err_flag, align 1
  %11 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i92 = icmp eq ptr %11, null
  br i1 %eqtmp.i.i92, label %sc.rhs.i.i97, label %"Str.String.destructor(Str.String*).exit103"

sc.rhs.i.i97:                                     ; preds = %err.propagate11
  %12 = load ptr, ptr %out, align 8
  %netmp.not.i.i98 = icmp eq ptr %12, null
  br i1 %netmp.not.i.i98, label %"Str.String.destructor(Str.String*).exit103", label %then.i.i99

then.i.i99:                                       ; preds = %sc.rhs.i.i97
  tail call void @free(ptr nonnull %12)
  %err.flag.i.i100 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i101 = icmp eq i8 %err.flag.i.i100, 0
  br i1 %err.raised.not.i.i101, label %"Str.String.destructor(Str.String*).exit103", label %"Str.String.destructor(Str.String*).exit103.thread"

"Str.String.destructor(Str.String*).exit103":     ; preds = %err.propagate11, %sc.rhs.i.i97, %then.i.i99
  %eqtmp.i.i104 = icmp ne ptr %other.fca.3.extract, null
  %brmerge = select i1 %eqtmp.i.i104, i1 true, i1 %eqtmp.i51
  br i1 %brmerge, label %"Str.String.destructor(Str.String*).exit115", label %then.i.i111

"Str.String.destructor(Str.String*).exit103.thread": ; preds = %then.i.i99
  store i8 1, ptr @__omni_err_flag, align 1
  %eqtmp.i.i104138 = icmp ne ptr %other.fca.3.extract, null
  %brmerge139 = select i1 %eqtmp.i.i104138, i1 true, i1 %eqtmp.i51
  br i1 %brmerge139, label %"Str.String.destructor(Str.String*).exit115", label %then.i.i111

then.i.i111:                                      ; preds = %"Str.String.destructor(Str.String*).exit103.thread", %"Str.String.destructor(Str.String*).exit103"
  tail call void @free(ptr nonnull %other.fca.0.extract)
  br label %"Str.String.destructor(Str.String*).exit115"

"Str.String.destructor(Str.String*).exit115":     ; preds = %then.i.i111, %"Str.String.destructor(Str.String*).exit103.thread", %"Str.String.destructor(Str.String*).exit103"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont12:                                       ; preds = %err.cont.i82, %"Str.String.appendN(Str.String*,Char*,UInt64).exit91"
  %out.val.fca.1.load = phi i64 [ %out.val.fca.1.load.pre, %err.cont.i82 ], [ %addtmp7.i89, %"Str.String.appendN(Str.String*,Char*,UInt64).exit91" ]
  %out.val.fca.0.insert = insertvalue %Str.String poison, ptr %out.val.fca.0.load.pre, 0
  %out.val.fca.1.insert = insertvalue %Str.String %out.val.fca.0.insert, i64 %out.val.fca.1.load, 1
  %out.val.fca.2.load = load i64, ptr %.fca.2.gep, align 8
  %out.val.fca.2.insert = insertvalue %Str.String %out.val.fca.1.insert, i64 %out.val.fca.2.load, 2
  %out.val.fca.3.load = load ptr, ptr %.fca.3.gep, align 8
  %out.val.fca.3.insert = insertvalue %Str.String %out.val.fca.2.insert, ptr %out.val.fca.3.load, 3
  call void @"Str.String.destructor(Str.String*)"(ptr nonnull %other.addr)
  br label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define %Str.String @"Str.String.operator+(Str.String*,Str.String*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %other) local_unnamed_addr #11 {
entry:
  %out = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %out, i64 8
  %.fca.2.gep = getelementptr inbounds nuw i8, ptr %out, i64 16
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %out, i64 24
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %out, i8 0, i64 24, i1 false)
  %1 = load ptr, ptr %0, align 8
  store ptr %1, ptr %.fca.3.gep, align 8
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %2, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %2
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont12, %"Str.String.destructor(Str.String*).exit67", %"Str.String.destructor(Str.String*).exit26", %err.propagate
  %common.ret.op = phi %Str.String [ zeroinitializer, %err.propagate ], [ zeroinitializer, %"Str.String.destructor(Str.String*).exit26" ], [ %out.val.fca.3.insert, %err.cont12 ], [ zeroinitializer, %"Str.String.destructor(Str.String*).exit67" ]
  ret %Str.String %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %entry
  %3 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %4 = load i64, ptr %3, align 8
  %5 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %4)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i13 = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i13, label %err.cont.i, label %err.propagate3

err.cont.i:                                       ; preds = %err.cont
  %.pre = load i64, ptr %.fca.1.gep, align 8
  br i1 %5, label %ifcont.i, label %err.cont8

ifcont.i:                                         ; preds = %err.cont.i
  %6 = load ptr, ptr %out, align 8
  %ref.index.i = getelementptr i8, ptr %6, i64 %.pre
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %spec.select.i, i64 %4, i1 false)
  %err.flag2.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.i, 0
  br i1 %err.raised3.not.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit", label %err.propagate3

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %ifcont.i
  %addtmp7.i = add i64 %.pre, %4
  store i64 %addtmp7.i, ptr %.fca.1.gep, align 8
  %index.ptr.i = getelementptr i8, ptr %6, i64 %addtmp7.i
  store i8 0, ptr %index.ptr.i, align 1
  %err.flag1.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not = icmp eq i8 %err.flag1.pr, 0
  br i1 %err.raised2.not, label %err.cont8, label %err.propagate3

err.propagate3:                                   ; preds = %ifcont.i, %err.cont, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  store i8 0, ptr @__omni_err_flag, align 1
  %7 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i15 = icmp eq ptr %7, null
  br i1 %eqtmp.i.i15, label %sc.rhs.i.i20, label %"Str.String.destructor(Str.String*).exit26"

sc.rhs.i.i20:                                     ; preds = %err.propagate3
  %8 = load ptr, ptr %out, align 8
  %netmp.not.i.i21 = icmp eq ptr %8, null
  br i1 %netmp.not.i.i21, label %"Str.String.destructor(Str.String*).exit26", label %then.i.i22

then.i.i22:                                       ; preds = %sc.rhs.i.i20
  tail call void @free(ptr nonnull %8)
  br label %"Str.String.destructor(Str.String*).exit26"

"Str.String.destructor(Str.String*).exit26":      ; preds = %err.propagate3, %sc.rhs.i.i20, %then.i.i22
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont8:                                        ; preds = %err.cont.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  %9 = phi i64 [ %.pre, %err.cont.i ], [ %addtmp7.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit" ]
  %10 = load ptr, ptr %other, align 8
  %eqtmp.i27 = icmp eq ptr %10, null
  %spec.select.i28 = select i1 %eqtmp.i27, ptr @utf8str.32, ptr %10
  %11 = getelementptr inbounds nuw i8, ptr %other, i64 8
  %12 = load i64, ptr %11, align 8
  %addtmp.i41 = add i64 %9, %12
  %13 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %addtmp.i41)
  %err.flag.i42 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i43 = icmp eq i8 %err.flag.i42, 0
  br i1 %err.raised.not.i43, label %err.cont.i46, label %err.propagate11

err.cont.i46:                                     ; preds = %err.cont8
  %out.val.fca.0.load.pre = load ptr, ptr %out, align 8
  %out.val.fca.1.load.pre = load i64, ptr %.fca.1.gep, align 8
  br i1 %13, label %ifcont.i47, label %err.cont12

ifcont.i47:                                       ; preds = %err.cont.i46
  %ref.index.i48 = getelementptr i8, ptr %out.val.fca.0.load.pre, i64 %out.val.fca.1.load.pre
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i48, ptr nonnull readonly align 1 %spec.select.i28, i64 %12, i1 false)
  %err.flag2.i49 = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i50 = icmp eq i8 %err.flag2.i49, 0
  br i1 %err.raised3.not.i50, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit55", label %err.propagate11

"Str.String.appendN(Str.String*,Char*,UInt64).exit55": ; preds = %ifcont.i47
  %addtmp7.i53 = add i64 %out.val.fca.1.load.pre, %12
  %index.ptr.i54 = getelementptr i8, ptr %out.val.fca.0.load.pre, i64 %addtmp7.i53
  store i8 0, ptr %index.ptr.i54, align 1
  %err.flag9.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised10.not = icmp eq i8 %err.flag9.pr, 0
  br i1 %err.raised10.not, label %err.cont12, label %err.propagate11

err.propagate11:                                  ; preds = %ifcont.i47, %err.cont8, %"Str.String.appendN(Str.String*,Char*,UInt64).exit55"
  store i8 0, ptr @__omni_err_flag, align 1
  %14 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i56 = icmp eq ptr %14, null
  br i1 %eqtmp.i.i56, label %sc.rhs.i.i61, label %"Str.String.destructor(Str.String*).exit67"

sc.rhs.i.i61:                                     ; preds = %err.propagate11
  %15 = load ptr, ptr %out, align 8
  %netmp.not.i.i62 = icmp eq ptr %15, null
  br i1 %netmp.not.i.i62, label %"Str.String.destructor(Str.String*).exit67", label %then.i.i63

then.i.i63:                                       ; preds = %sc.rhs.i.i61
  tail call void @free(ptr nonnull %15)
  br label %"Str.String.destructor(Str.String*).exit67"

"Str.String.destructor(Str.String*).exit67":      ; preds = %err.propagate11, %sc.rhs.i.i61, %then.i.i63
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont12:                                       ; preds = %err.cont.i46, %"Str.String.appendN(Str.String*,Char*,UInt64).exit55"
  %out.val.fca.1.load = phi i64 [ %out.val.fca.1.load.pre, %err.cont.i46 ], [ %addtmp7.i53, %"Str.String.appendN(Str.String*,Char*,UInt64).exit55" ]
  %out.val.fca.0.insert = insertvalue %Str.String poison, ptr %out.val.fca.0.load.pre, 0
  %out.val.fca.1.insert = insertvalue %Str.String %out.val.fca.0.insert, i64 %out.val.fca.1.load, 1
  %out.val.fca.2.load = load i64, ptr %.fca.2.gep, align 8
  %out.val.fca.2.insert = insertvalue %Str.String %out.val.fca.1.insert, i64 %out.val.fca.2.load, 2
  %out.val.fca.3.load = load ptr, ptr %.fca.3.gep, align 8
  %out.val.fca.3.insert = insertvalue %Str.String %out.val.fca.2.insert, ptr %out.val.fca.3.load, 3
  br label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define %Str.String @"Str.String.concatLeft(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %prefix) local_unnamed_addr #11 {
entry:
  %out = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %out, i64 8
  %.fca.2.gep = getelementptr inbounds nuw i8, ptr %out, i64 16
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %out, i64 24
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %out, i8 0, i64 24, i1 false)
  %1 = load ptr, ptr %0, align 8
  store ptr %1, ptr %.fca.3.gep, align 8
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %entry
  %2 = tail call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %prefix)
  %3 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %2)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont.i.i, label %err.propagatethread-pre-split

err.cont.i.i:                                     ; preds = %err.cont.i
  %.pre = load i64, ptr %.fca.1.gep, align 8
  br i1 %3, label %ifcont.i.i, label %err.cont4

ifcont.i.i:                                       ; preds = %err.cont.i.i
  %4 = load ptr, ptr %out, align 8
  %ref.index.i.i = getelementptr i8, ptr %4, i64 %.pre
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i, ptr nonnull readonly align 1 %prefix, i64 %2, i1 false)
  %err.flag2.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i = icmp eq i8 %err.flag2.i.i, 0
  br i1 %err.raised3.not.i.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", label %err.propagatethread-pre-split

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i": ; preds = %ifcont.i.i
  %addtmp7.i.i = add i64 %.pre, %2
  store i64 %addtmp7.i.i, ptr %.fca.1.gep, align 8
  %index.ptr.i.i = getelementptr i8, ptr %4, i64 %addtmp7.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  %err.flag2.pr.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.pr.i, 0
  br i1 %err.raised3.not.i, label %err.cont4, label %err.propagatethread-pre-split

common.ret:                                       ; preds = %err.cont8, %"Str.String.destructor(Str.String*).exit41", %"Str.String.destructor(Str.String*).exit"
  %common.ret.op = phi %Str.String [ zeroinitializer, %"Str.String.destructor(Str.String*).exit" ], [ %out.val.fca.3.insert, %err.cont8 ], [ zeroinitializer, %"Str.String.destructor(Str.String*).exit41" ]
  ret %Str.String %common.ret.op

err.propagatethread-pre-split:                    ; preds = %err.cont.i, %ifcont.i.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i"
  %.pr = load ptr, ptr %.fca.3.gep, align 8
  br label %err.propagate

err.propagate:                                    ; preds = %err.propagatethread-pre-split, %entry
  %5 = phi ptr [ %.pr, %err.propagatethread-pre-split ], [ %1, %entry ]
  store i8 0, ptr @__omni_err_flag, align 1
  %eqtmp.i.i = icmp eq ptr %5, null
  br i1 %eqtmp.i.i, label %sc.rhs.i.i, label %"Str.String.destructor(Str.String*).exit"

sc.rhs.i.i:                                       ; preds = %err.propagate
  %6 = load ptr, ptr %out, align 8
  %netmp.not.i.i = icmp eq ptr %6, null
  br i1 %netmp.not.i.i, label %"Str.String.destructor(Str.String*).exit", label %then.i.i

then.i.i:                                         ; preds = %sc.rhs.i.i
  tail call void @free(ptr nonnull %6)
  br label %"Str.String.destructor(Str.String*).exit"

"Str.String.destructor(Str.String*).exit":        ; preds = %err.propagate, %sc.rhs.i.i, %then.i.i
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont4:                                        ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %err.cont.i.i
  %7 = phi i64 [ %addtmp7.i.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i" ], [ %.pre, %err.cont.i.i ]
  %8 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %8, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %8
  %9 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %10 = load i64, ptr %9, align 8
  %addtmp.i = add i64 %7, %10
  %11 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %addtmp.i)
  %err.flag.i24 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i25 = icmp eq i8 %err.flag.i24, 0
  br i1 %err.raised.not.i25, label %err.cont.i28, label %err.propagate7

err.cont.i28:                                     ; preds = %err.cont4
  %out.val.fca.0.load.pre = load ptr, ptr %out, align 8
  %out.val.fca.1.load.pre = load i64, ptr %.fca.1.gep, align 8
  br i1 %11, label %ifcont.i, label %err.cont8

ifcont.i:                                         ; preds = %err.cont.i28
  %ref.index.i = getelementptr i8, ptr %out.val.fca.0.load.pre, i64 %out.val.fca.1.load.pre
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %spec.select.i, i64 %10, i1 false)
  %err.flag2.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i29 = icmp eq i8 %err.flag2.i, 0
  br i1 %err.raised3.not.i29, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit", label %err.propagate7

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %ifcont.i
  %addtmp7.i = add i64 %out.val.fca.1.load.pre, %10
  %index.ptr.i = getelementptr i8, ptr %out.val.fca.0.load.pre, i64 %addtmp7.i
  store i8 0, ptr %index.ptr.i, align 1
  %err.flag5.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not = icmp eq i8 %err.flag5.pr, 0
  br i1 %err.raised6.not, label %err.cont8, label %err.propagate7

err.propagate7:                                   ; preds = %ifcont.i, %err.cont4, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  store i8 0, ptr @__omni_err_flag, align 1
  %12 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i30 = icmp eq ptr %12, null
  br i1 %eqtmp.i.i30, label %sc.rhs.i.i35, label %"Str.String.destructor(Str.String*).exit41"

sc.rhs.i.i35:                                     ; preds = %err.propagate7
  %13 = load ptr, ptr %out, align 8
  %netmp.not.i.i36 = icmp eq ptr %13, null
  br i1 %netmp.not.i.i36, label %"Str.String.destructor(Str.String*).exit41", label %then.i.i37

then.i.i37:                                       ; preds = %sc.rhs.i.i35
  tail call void @free(ptr nonnull %13)
  br label %"Str.String.destructor(Str.String*).exit41"

"Str.String.destructor(Str.String*).exit41":      ; preds = %err.propagate7, %sc.rhs.i.i35, %then.i.i37
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont8:                                        ; preds = %err.cont.i28, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  %out.val.fca.1.load = phi i64 [ %out.val.fca.1.load.pre, %err.cont.i28 ], [ %addtmp7.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit" ]
  %out.val.fca.0.insert = insertvalue %Str.String poison, ptr %out.val.fca.0.load.pre, 0
  %out.val.fca.1.insert = insertvalue %Str.String %out.val.fca.0.insert, i64 %out.val.fca.1.load, 1
  %out.val.fca.2.load = load i64, ptr %.fca.2.gep, align 8
  %out.val.fca.2.insert = insertvalue %Str.String %out.val.fca.1.insert, i64 %out.val.fca.2.load, 2
  %out.val.fca.3.load = load ptr, ptr %.fca.3.gep, align 8
  %out.val.fca.3.insert = insertvalue %Str.String %out.val.fca.2.insert, ptr %out.val.fca.3.load, 3
  br label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.set(Str.String*,Char*)"(ptr nofree captures(none) initializes((8, 16)) %this, ptr nofree readonly captures(none) %src) local_unnamed_addr #11 {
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
define noundef i1 @"Str.String.appendN(Str.String*,Char*,UInt64)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %src, i64 %n) local_unnamed_addr #11 {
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
define noundef i1 @"Str.String.append(Str.String*,Char*)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %src) local_unnamed_addr #11 {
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
define noundef i1 @"Str.String.appendString(Str.String*,Str.String*)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %other) local_unnamed_addr #11 {
entry:
  %0 = load ptr, ptr %other, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %0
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
define noundef i1 @"Str.String.appendChar(Str.String*,Char)"(ptr nofree captures(none) %this, i8 %c) local_unnamed_addr #11 {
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
define noundef i1 @"Str.String.appendInt(Str.String*,Int64)"(ptr nofree captures(none) %this, i64 %v) local_unnamed_addr #19 {
entry:
  %tmp = alloca [32 x i8], align 1
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(32) %tmp, i8 0, i64 32, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp, i64 32, ptr nonnull @utf8str.33, i64 %v)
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

; Function Attrs: nounwind
define noundef i1 @"Str.String.appendDouble(Str.String*,Double)"(ptr nofree captures(none) %this, double %v) local_unnamed_addr #19 {
entry:
  %tmp = alloca [64 x i8], align 1
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(64) %tmp, i8 0, i64 64, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp, i64 64, ptr nonnull @utf8str.34, double %v)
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

; Function Attrs: nounwind
define noundef i1 @"Str.String.appendDouble(Str.String*,Double,Int32)"(ptr nofree captures(none) %this, double %v, i32 %decimals) local_unnamed_addr #19 {
entry:
  %tmp = alloca [128 x i8], align 1
  %spec.store.select = tail call i32 @llvm.smax.i32(i32 %decimals, i32 0)
  %spec.store.select10 = tail call i32 @llvm.umin.i32(i32 %spec.store.select, i32 30)
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(128) %tmp, i8 0, i64 128, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp, i64 128, ptr nonnull @utf8str.35, i32 %spec.store.select10, double %v)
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
define noundef i1 @"Str.String.appendBool(Str.String*,Bool)"(ptr nofree captures(none) %this, i1 %v) local_unnamed_addr #11 {
entry:
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %v, label %then, label %ifcont

then:                                             ; preds = %entry
  br i1 %err.raised.not.i, label %err.cont.i, label %common.ret.sink.split

err.cont.i:                                       ; preds = %then
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %addtmp.i.i = add i64 %1, 4
  %2 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp.i.i)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont.i.i, label %common.ret.sink.split

err.cont.i.i:                                     ; preds = %err.cont.i
  br i1 %2, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", label %common.ret

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i": ; preds = %err.cont.i.i
  %3 = load ptr, ptr %this, align 8
  %4 = load i64, ptr %0, align 8
  %ref.index.i.i = getelementptr i8, ptr %3, i64 %4
  store i32 1702195828, ptr %ref.index.i.i, align 1
  %5 = load i64, ptr %0, align 8
  %addtmp7.i.i = add i64 %5, 4
  store i64 %addtmp7.i.i, ptr %0, align 8
  %6 = load ptr, ptr %this, align 8
  %index.ptr.i.i = getelementptr i8, ptr %6, i64 %addtmp7.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  %err.flag2.pr.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.pr.i, 0
  br i1 %err.raised3.not.i, label %common.ret, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %ifcont, %err.cont.i9, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i18", %then, %err.cont.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %common.ret.sink.split, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i18", %err.cont.i.i13, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %err.cont.i.i
  %common.ret.op = phi i1 [ false, %err.cont.i.i13 ], [ true, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i" ], [ true, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i18" ], [ false, %err.cont.i.i ], [ false, %common.ret.sink.split ]
  ret i1 %common.ret.op

ifcont:                                           ; preds = %entry
  br i1 %err.raised.not.i, label %err.cont.i9, label %common.ret.sink.split

err.cont.i9:                                      ; preds = %ifcont
  %7 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %8 = load i64, ptr %7, align 8
  %addtmp.i.i10 = add i64 %8, 5
  %9 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp.i.i10)
  %err.flag.i.i11 = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i12 = icmp eq i8 %err.flag.i.i11, 0
  br i1 %err.raised.not.i.i12, label %err.cont.i.i13, label %common.ret.sink.split

err.cont.i.i13:                                   ; preds = %err.cont.i9
  br i1 %9, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i18", label %common.ret

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i18": ; preds = %err.cont.i.i13
  %10 = load ptr, ptr %this, align 8
  %11 = load i64, ptr %7, align 8
  %ref.index.i.i15 = getelementptr i8, ptr %10, i64 %11
  tail call void @llvm.memcpy.p0.p0.i64(ptr noundef nonnull align 1 dereferenceable(5) %ref.index.i.i15, ptr noundef nonnull readonly align 1 dereferenceable(5) @utf8str.37, i64 5, i1 false)
  %12 = load i64, ptr %7, align 8
  %addtmp7.i.i19 = add i64 %12, 5
  store i64 %addtmp7.i.i19, ptr %7, align 8
  %13 = load ptr, ptr %this, align 8
  %index.ptr.i.i20 = getelementptr i8, ptr %13, i64 %addtmp7.i.i19
  store i8 0, ptr %index.ptr.i.i20, align 1
  %err.flag2.pr.i21 = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i22 = icmp eq i8 %err.flag2.pr.i21, 0
  br i1 %err.raised3.not.i22, label %common.ret, label %common.ret.sink.split
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.clone(Str.String*,Str.String*)"(ptr nofree readonly captures(none) %this, ptr nofree captures(none) initializes((8, 16)) %out) local_unnamed_addr #11 {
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
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %2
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

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define %Str.String @"Str.String.copy(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #11 {
entry:
  %out = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %out, i64 8
  %.fca.2.gep = getelementptr inbounds nuw i8, ptr %out, i64 16
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %out, i64 24
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %out, i8 0, i64 24, i1 false)
  %1 = load ptr, ptr %0, align 8
  store ptr %1, ptr %.fca.3.gep, align 8
  %2 = load ptr, ptr %this, align 8
  %netmp.not = icmp eq ptr %2, null
  br i1 %netmp.not, label %ifcont, label %then

then:                                             ; preds = %entry
  %3 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %4 = load i64, ptr %3, align 8
  %5 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %4)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %then
  %out.val.fca.0.load.pre = load ptr, ptr %out, align 8
  %out.val.fca.1.load.pre = load i64, ptr %.fca.1.gep, align 8
  br i1 %5, label %ifcont.i, label %ifcont

ifcont.i:                                         ; preds = %err.cont.i
  %ref.index.i = getelementptr i8, ptr %out.val.fca.0.load.pre, i64 %out.val.fca.1.load.pre
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %2, i64 %4, i1 false)
  %err.flag2.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i = icmp eq i8 %err.flag2.i, 0
  br i1 %err.raised3.not.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit", label %err.propagate

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %ifcont.i
  %addtmp7.i = add i64 %out.val.fca.1.load.pre, %4
  %index.ptr.i = getelementptr i8, ptr %out.val.fca.0.load.pre, i64 %addtmp7.i
  store i8 0, ptr %index.ptr.i, align 1
  %err.flag.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag.pr, 0
  br i1 %err.raised.not, label %ifcont, label %err.propagate

common.ret:                                       ; preds = %ifcont, %"Str.String.destructor(Str.String*).exit"
  %common.ret.op = phi %Str.String [ zeroinitializer, %"Str.String.destructor(Str.String*).exit" ], [ %out.val.fca.3.insert, %ifcont ]
  ret %Str.String %common.ret.op

err.propagate:                                    ; preds = %ifcont.i, %then, %"Str.String.appendN(Str.String*,Char*,UInt64).exit"
  store i8 0, ptr @__omni_err_flag, align 1
  %6 = load ptr, ptr %.fca.3.gep, align 8
  %eqtmp.i.i = icmp eq ptr %6, null
  br i1 %eqtmp.i.i, label %sc.rhs.i.i, label %"Str.String.destructor(Str.String*).exit"

sc.rhs.i.i:                                       ; preds = %err.propagate
  %7 = load ptr, ptr %out, align 8
  %netmp.not.i.i = icmp eq ptr %7, null
  br i1 %netmp.not.i.i, label %"Str.String.destructor(Str.String*).exit", label %then.i.i

then.i.i:                                         ; preds = %sc.rhs.i.i
  tail call void @free(ptr nonnull %7)
  br label %"Str.String.destructor(Str.String*).exit"

"Str.String.destructor(Str.String*).exit":        ; preds = %err.propagate, %sc.rhs.i.i, %then.i.i
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

ifcont:                                           ; preds = %err.cont.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit", %entry
  %out.val.fca.1.load = phi i64 [ %out.val.fca.1.load.pre, %err.cont.i ], [ %addtmp7.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit" ], [ 0, %entry ]
  %out.val.fca.0.load = phi ptr [ %out.val.fca.0.load.pre, %err.cont.i ], [ %out.val.fca.0.load.pre, %"Str.String.appendN(Str.String*,Char*,UInt64).exit" ], [ null, %entry ]
  %out.val.fca.0.insert = insertvalue %Str.String poison, ptr %out.val.fca.0.load, 0
  %out.val.fca.1.insert = insertvalue %Str.String %out.val.fca.0.insert, i64 %out.val.fca.1.load, 1
  %out.val.fca.2.load = load i64, ptr %.fca.2.gep, align 8
  %out.val.fca.2.insert = insertvalue %Str.String %out.val.fca.1.insert, i64 %out.val.fca.2.load, 2
  %out.val.fca.3.load = load ptr, ptr %.fca.3.gep, align 8
  %out.val.fca.3.insert = insertvalue %Str.String %out.val.fca.2.insert, ptr %out.val.fca.3.load, 3
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.equals(Str.String*,Str.String*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %other) local_unnamed_addr #17 {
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
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %4
  %5 = load ptr, ptr %other, align 8
  %eqtmp.i9 = icmp eq ptr %5, null
  %spec.select.i10 = select i1 %eqtmp.i9, ptr @utf8str.32, ptr %5
  %6 = tail call i32 @memcmp(ptr nonnull %spec.select.i, ptr nonnull %spec.select.i10, i64 %1)
  %eqtmp = icmp eq i32 %6, 0
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.equalsC(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %s) local_unnamed_addr #17 {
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
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %0
  %1 = tail call i32 @strcmp(ptr noundef nonnull dereferenceable(1) %spec.select.i, ptr noundef nonnull dereferenceable(1) %s)
  %eqtmp = icmp eq i32 %1, 0
  br label %common.ret
}

define noundef i1 @"Str.String.equalsIgnoreCase(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont17, %err.cont5, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %err.cont21, %common.ret.sink.split, %for.cond.preheader, %err.cont
  %common.ret.op = phi i1 [ false, %err.cont ], [ false, %common.ret.sink.split ], [ true, %for.cond.preheader ], [ %netmp22.not, %err.cont21 ]
  ret i1 %common.ret.op

err.cont:                                         ; preds = %entry
  %0 = tail call i64 @strlen(ptr noundef nonnull dereferenceable(1) %s)
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %2 = load i64, ptr %1, align 8
  %netmp.not = icmp eq i64 %0, %2
  br i1 %netmp.not, label %for.cond.preheader, label %common.ret

for.cond.preheader:                               ; preds = %err.cont
  %ulttmp31.not = icmp eq i64 %0, 0
  br i1 %ulttmp31.not, label %common.ret, label %err.cont5

err.cont5:                                        ; preds = %for.cond.preheader, %err.cont21
  %i.032 = phi i32 [ %addtmp, %err.cont21 ], [ 0, %for.cond.preheader ]
  %sext = sext i32 %i.032 to i64
  %3 = load ptr, ptr %this, align 8
  %index.ptr = getelementptr i8, ptr %3, i64 %sext
  %load.index = load i8, ptr %index.ptr, align 1
  %int.cast.i = zext i8 %load.index to i32
  %4 = tail call i32 @tolower(i32 %int.cast.i)
  %err.flag6 = load i8, ptr @__omni_err_flag, align 1
  %err.raised7.not = icmp eq i8 %err.flag6, 0
  br i1 %err.raised7.not, label %err.cont17, label %common.ret.sink.split

err.cont17:                                       ; preds = %err.cont5
  %index.ptr12 = getelementptr i8, ptr %s, i64 %sext
  %load.index13 = load i8, ptr %index.ptr12, align 1
  %int.cast.i30 = zext i8 %load.index13 to i32
  %5 = tail call i32 @tolower(i32 %int.cast.i30)
  %err.flag18 = load i8, ptr @__omni_err_flag, align 1
  %err.raised19.not = icmp eq i8 %err.flag18, 0
  br i1 %err.raised19.not, label %err.cont21, label %common.ret.sink.split

err.cont21:                                       ; preds = %err.cont17
  %netmp22.not = icmp eq i32 %4, %5
  %addtmp = add i32 %i.032, 1
  %widen = zext i32 %addtmp to i64
  %ulttmp = icmp ugt i64 %0, %widen
  %or.cond = and i1 %netmp22.not, %ulttmp
  br i1 %or.cond, label %err.cont5, label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.startsWith(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %prefix) local_unnamed_addr #17 {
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
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %3
  %4 = tail call i32 @memcmp(ptr nonnull %spec.select.i, ptr nonnull %prefix, i64 %0)
  %eqtmp = icmp eq i32 %4, 0
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.endsWith(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %suffix) local_unnamed_addr #17 {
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
define i64 @"Str.String.indexOf(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %needle) local_unnamed_addr #17 {
entry:
  %0 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %0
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
define i1 @"Str.String.contains(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %needle) local_unnamed_addr #17 {
entry:
  %0 = load ptr, ptr %this, align 8
  %eqtmp.i.i = icmp eq ptr %0, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.32, ptr %0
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
define noundef i1 @"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*)"(ptr nofree readonly captures(none) %this, i64 %start, i64 %count, ptr nofree captures(none) %out) local_unnamed_addr #11 {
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

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define %Str.String @"Str.String.substr(Str.String*,UInt64,UInt64)"(ptr nofree readonly captures(none) %this, i64 %start, i64 %count) local_unnamed_addr #11 {
entry:
  %out = alloca %Str.String, align 8
  %.fca.1.gep = getelementptr inbounds nuw i8, ptr %out, i64 8
  %.fca.2.gep = getelementptr inbounds nuw i8, ptr %out, i64 16
  %.fca.3.gep = getelementptr inbounds nuw i8, ptr %out, i64 24
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 24
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %out, i8 0, i64 24, i1 false)
  %1 = load ptr, ptr %0, align 8
  store ptr %1, ptr %.fca.3.gep, align 8
  %2 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %3 = load i64, ptr %2, align 8
  %ugttmp.i = icmp ugt i64 %start, %3
  br i1 %ugttmp.i, label %"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit", label %"Str.String.clear(Str.String*).exit.i"

"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit.thread8": ; preds = %"Str.String.clear(Str.String*).exit.i", %err.cont.i, %ifcont.i.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i"
  %.pre = load ptr, ptr %.fca.3.gep, align 8
  br label %err.propagate

"Str.String.clear(Str.String*).exit.i":           ; preds = %entry
  %addtmp.i = add i64 %count, %start
  %ugttmp2.i = icmp ugt i64 %addtmp.i, %3
  %subtmp.i = sub nuw i64 %3, %start
  %spec.select.i = select i1 %ugttmp2.i, i64 %subtmp.i, i64 %count
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit.thread8"

err.cont.i:                                       ; preds = %"Str.String.clear(Str.String*).exit.i"
  %4 = load ptr, ptr %this, align 8
  %ref.index.i = getelementptr i8, ptr %4, i64 %start
  %5 = call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %spec.select.i)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont.i.i, label %"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit.thread8"

err.cont.i.i:                                     ; preds = %err.cont.i
  %out.val.fca.0.load.pre = load ptr, ptr %out, align 8
  %out.val.fca.1.load.pre = load i64, ptr %.fca.1.gep, align 8
  br i1 %5, label %ifcont.i.i, label %err.cont

ifcont.i.i:                                       ; preds = %err.cont.i.i
  %ref.index.i.i = getelementptr i8, ptr %out.val.fca.0.load.pre, i64 %out.val.fca.1.load.pre
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i, ptr readonly align 1 %ref.index.i, i64 %spec.select.i, i1 false)
  %err.flag2.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised3.not.i.i = icmp eq i8 %err.flag2.i.i, 0
  br i1 %err.raised3.not.i.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", label %"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit.thread8"

"Str.String.appendN(Str.String*,Char*,UInt64).exit.i": ; preds = %ifcont.i.i
  %addtmp7.i.i = add i64 %out.val.fca.1.load.pre, %spec.select.i
  %index.ptr.i.i = getelementptr i8, ptr %out.val.fca.0.load.pre, i64 %addtmp7.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  %err.flag10.pr.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised11.not.i = icmp eq i8 %err.flag10.pr.i, 0
  br i1 %err.raised11.not.i, label %err.cont, label %"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit.thread8"

"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit": ; preds = %entry
  %err.flag.pr = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag.pr, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %"Str.String.destructor(Str.String*).exit"
  %common.ret.op = phi %Str.String [ zeroinitializer, %"Str.String.destructor(Str.String*).exit" ], [ %out.val.fca.3.insert, %err.cont ]
  ret %Str.String %common.ret.op

err.propagate:                                    ; preds = %"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit.thread8", %"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit"
  %6 = phi ptr [ %.pre, %"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit.thread8" ], [ %1, %"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit" ]
  store i8 0, ptr @__omni_err_flag, align 1
  %eqtmp.i.i = icmp eq ptr %6, null
  br i1 %eqtmp.i.i, label %sc.rhs.i.i, label %"Str.String.destructor(Str.String*).exit"

sc.rhs.i.i:                                       ; preds = %err.propagate
  %7 = load ptr, ptr %out, align 8
  %netmp.not.i.i2 = icmp eq ptr %7, null
  br i1 %netmp.not.i.i2, label %"Str.String.destructor(Str.String*).exit", label %then.i.i3

then.i.i3:                                        ; preds = %sc.rhs.i.i
  tail call void @free(ptr nonnull %7)
  br label %"Str.String.destructor(Str.String*).exit"

"Str.String.destructor(Str.String*).exit":        ; preds = %err.propagate, %sc.rhs.i.i, %then.i.i3
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i", %err.cont.i.i, %"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit"
  %out.val.fca.1.load = phi i64 [ %addtmp7.i.i, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i" ], [ %out.val.fca.1.load.pre, %err.cont.i.i ], [ 0, %"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit" ]
  %out.val.fca.0.load = phi ptr [ %out.val.fca.0.load.pre, %"Str.String.appendN(Str.String*,Char*,UInt64).exit.i" ], [ %out.val.fca.0.load.pre, %err.cont.i.i ], [ null, %"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*).exit" ]
  %out.val.fca.0.insert = insertvalue %Str.String poison, ptr %out.val.fca.0.load, 0
  %out.val.fca.1.insert = insertvalue %Str.String %out.val.fca.0.insert, i64 %out.val.fca.1.load, 1
  %out.val.fca.2.load = load i64, ptr %.fca.2.gep, align 8
  %out.val.fca.2.insert = insertvalue %Str.String %out.val.fca.1.insert, i64 %out.val.fca.2.load, 2
  %out.val.fca.3.load = load ptr, ptr %.fca.3.gep, align 8
  %out.val.fca.3.insert = insertvalue %Str.String %out.val.fca.2.insert, ptr %out.val.fca.3.load, 3
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define noundef i1 @"Str.String.parseInt(Str.String*,Int64*)"(ptr nofree readonly captures(none) %this, ptr nofree writeonly captures(none) %out) local_unnamed_addr #20 {
entry:
  %end = alloca ptr, align 8
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp = icmp eq i64 %1, 0
  br i1 %eqtmp, label %common.ret, label %ifcont

common.ret:                                       ; preds = %while.end, %err.cont8, %entry, %ifcont29, %err.propagate3, %err.propagate
  %common.ret.op = phi i1 [ true, %ifcont29 ], [ false, %err.propagate ], [ false, %err.propagate3 ], [ false, %while.end ], [ false, %entry ], [ false, %err.cont8 ]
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
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %2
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
  %eqtmp.i33 = icmp eq ptr %4, null
  %spec.select.i34 = select i1 %eqtmp.i33, ptr @utf8str.32, ptr %4
  %eqtmp9 = icmp eq ptr %end.val, %spec.select.i34
  br i1 %eqtmp9, label %common.ret, label %err.cont16

err.cont16:                                       ; preds = %err.cont8, %while.body
  %ptradd36 = phi ptr [ %ptradd, %while.body ], [ %end.val, %err.cont8 ]
  %load.deref = load i8, ptr %ptradd36, align 1
  switch i8 %load.deref, label %while.end [
    i8 32, label %while.body
    i8 13, label %while.body
    i8 10, label %while.body
    i8 9, label %while.body
  ]

while.body:                                       ; preds = %err.cont16, %err.cont16, %err.cont16, %err.cont16
  %ptradd = getelementptr i8, ptr %ptradd36, i64 1
  br label %err.cont16

while.end:                                        ; preds = %err.cont16
  %netmp.not = icmp ne i8 %load.deref, 0
  %5 = add i64 %3, -9223372036854775807
  %lortmp = icmp ult i64 %5, 2
  %or.cond = select i1 %netmp.not, i1 true, i1 %lortmp
  br i1 %or.cond, label %common.ret, label %ifcont29

ifcont29:                                         ; preds = %while.end
  store i64 %3, ptr %out, align 8
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define noundef i1 @"Str.String.parseDouble(Str.String*,Double*)"(ptr nofree readonly captures(none) %this, ptr nofree writeonly captures(none) %out) local_unnamed_addr #20 {
entry:
  %end = alloca ptr, align 8
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp = icmp eq i64 %1, 0
  br i1 %eqtmp, label %common.ret, label %ifcont

common.ret:                                       ; preds = %err.cont.i.i46, %err.cont.i.i, %while.end, %err.cont19, %entry, %ifcont38, %err.propagate14, %err.propagate
  %common.ret.op = phi i1 [ true, %ifcont38 ], [ false, %err.propagate ], [ false, %err.cont19 ], [ false, %entry ], [ false, %err.cont.i.i ], [ false, %err.propagate14 ], [ false, %while.end ], [ false, %err.cont.i.i46 ]
  ret i1 %common.ret.op

ifcont:                                           ; preds = %entry
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i.i.i = icmp eq ptr %2, null
  %spec.select.i.i.i = select i1 %eqtmp.i.i.i, ptr @utf8str.32, ptr %2
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %err.cont.i.i, label %err.propagate

err.cont.i.i:                                     ; preds = %ifcont
  %strchr = tail call ptr @strchr(ptr noundef nonnull dereferenceable(1) %spec.select.i.i.i, i32 120)
  %eqtmp.i.i = icmp ne ptr %strchr, null
  %ptrtoint.i.i = ptrtoint ptr %strchr to i64
  %ptrtoint10.i.i = ptrtoint ptr %spec.select.i.i.i to i64
  %subtmp.i.i = sub i64 %ptrtoint.i.i, %ptrtoint10.i.i
  %3 = icmp sgt i64 %subtmp.i.i, -1
  %or.cond72 = select i1 %eqtmp.i.i, i1 %3, i1 false
  br i1 %or.cond72, label %common.ret, label %err.cont.i.i46

err.propagate:                                    ; preds = %ifcont
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont.i.i46:                                   ; preds = %err.cont.i.i
  %strchr70 = tail call ptr @strchr(ptr noundef nonnull dereferenceable(1) %spec.select.i.i.i, i32 88)
  %eqtmp.i.i47 = icmp ne ptr %strchr70, null
  %ptrtoint.i.i49 = ptrtoint ptr %strchr70 to i64
  %ptrtoint10.i.i50 = ptrtoint ptr %spec.select.i.i.i to i64
  %subtmp.i.i51 = sub i64 %ptrtoint.i.i49, %ptrtoint10.i.i50
  %4 = icmp sgt i64 %subtmp.i.i51, -1
  %or.cond73 = select i1 %eqtmp.i.i47, i1 %4, i1 false
  br i1 %or.cond73, label %common.ret, label %err.cont11

err.cont11:                                       ; preds = %err.cont.i.i46
  store ptr null, ptr %end, align 8
  %5 = call double @strtod(ptr nonnull %spec.select.i.i.i, ptr nonnull %end)
  %err.flag12 = load i8, ptr @__omni_err_flag, align 1
  %err.raised13.not = icmp eq i8 %err.flag12, 0
  br i1 %err.raised13.not, label %err.cont19, label %err.propagate14

err.propagate14:                                  ; preds = %err.cont11
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont19:                                       ; preds = %err.cont11
  %end.val = load ptr, ptr %end, align 8
  %6 = load ptr, ptr %this, align 8
  %eqtmp.i53 = icmp eq ptr %6, null
  %spec.select.i54 = select i1 %eqtmp.i53, ptr @utf8str.32, ptr %6
  %eqtmp20 = icmp eq ptr %end.val, %spec.select.i54
  br i1 %eqtmp20, label %common.ret, label %err.cont27

err.cont27:                                       ; preds = %err.cont19, %while.body
  %ptradd71 = phi ptr [ %ptradd, %while.body ], [ %end.val, %err.cont19 ]
  %load.deref = load i8, ptr %ptradd71, align 1
  switch i8 %load.deref, label %while.end [
    i8 32, label %while.body
    i8 13, label %while.body
    i8 10, label %while.body
    i8 9, label %while.body
  ]

while.body:                                       ; preds = %err.cont27, %err.cont27, %err.cont27, %err.cont27
  %ptradd = getelementptr i8, ptr %ptradd71, i64 1
  br label %err.cont27

while.end:                                        ; preds = %err.cont27
  %netmp.not = icmp ne i8 %load.deref, 0
  %fsubtmp = fsub double %5, %5
  %fnetmp = fcmp une double %fsubtmp, 0.000000e+00
  %or.cond = select i1 %netmp.not, i1 true, i1 %fnetmp
  br i1 %or.cond, label %common.ret, label %ifcont38

ifcont38:                                         ; preds = %while.end
  store double %5, ptr %out, align 8
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define i1 @"Str.String.isInt(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #20 {
entry:
  %end.i = alloca ptr, align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %end.i)
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp.i = icmp eq i64 %1, 0
  %err.flag.pr.pre = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag.pr.pre, 0
  br i1 %eqtmp.i, label %"Str.String.parseInt(Str.String*,Int64*).exit", label %ifcont.i

ifcont.i:                                         ; preds = %entry
  store ptr null, ptr %end.i, align 8
  br i1 %err.raised.not, label %err.cont.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread"

err.cont.i:                                       ; preds = %ifcont.i
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i.i = icmp eq ptr %2, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.32, ptr %2
  %3 = call i64 @strtoll(ptr nonnull %spec.select.i.i, ptr nonnull %end.i, i32 10)
  %err.flag1.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i = icmp eq i8 %err.flag1.i, 0
  br i1 %err.raised2.not.i, label %err.cont8.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread"

err.cont8.i:                                      ; preds = %err.cont.i
  %end.val.i = load ptr, ptr %end.i, align 8
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i33.i = icmp eq ptr %4, null
  %spec.select.i34.i = select i1 %eqtmp.i33.i, ptr @utf8str.32, ptr %4
  %eqtmp9.i = icmp eq ptr %end.val.i, %spec.select.i34.i
  br i1 %eqtmp9.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread5", label %err.cont16.i

err.cont16.i:                                     ; preds = %err.cont8.i, %while.body.i
  %ptradd36.i = phi ptr [ %ptradd.i, %while.body.i ], [ %end.val.i, %err.cont8.i ]
  %load.deref.i = load i8, ptr %ptradd36.i, align 1
  switch i8 %load.deref.i, label %while.end.i [
    i8 32, label %while.body.i
    i8 13, label %while.body.i
    i8 10, label %while.body.i
    i8 9, label %while.body.i
  ]

while.body.i:                                     ; preds = %err.cont16.i, %err.cont16.i, %err.cont16.i, %err.cont16.i
  %ptradd.i = getelementptr i8, ptr %ptradd36.i, i64 1
  br label %err.cont16.i

while.end.i:                                      ; preds = %err.cont16.i
  %netmp.not.i = icmp eq i8 %load.deref.i, 0
  %5 = add i64 %3, 9223372036854775807
  %lortmp.i = icmp ult i64 %5, -2
  %or.cond.i.not = select i1 %netmp.not.i, i1 %lortmp.i, i1 false
  br label %"Str.String.parseInt(Str.String*,Int64*).exit.thread5"

"Str.String.parseInt(Str.String*,Int64*).exit.thread": ; preds = %err.cont.i, %ifcont.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br label %err.propagate

"Str.String.parseInt(Str.String*,Int64*).exit.thread5": ; preds = %err.cont8.i, %while.end.i
  %common.ret.op.i.ph.ph = phi i1 [ %or.cond.i.not, %while.end.i ], [ false, %err.cont8.i ]
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br label %common.ret

"Str.String.parseInt(Str.String*,Int64*).exit":   ; preds = %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.thread5", %"Str.String.parseInt(Str.String*,Int64*).exit", %err.propagate
  %common.ret.op = phi i1 [ false, %err.propagate ], [ false, %"Str.String.parseInt(Str.String*,Int64*).exit" ], [ %common.ret.op.i.ph.ph, %"Str.String.parseInt(Str.String*,Int64*).exit.thread5" ]
  ret i1 %common.ret.op

err.propagate:                                    ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.thread", %"Str.String.parseInt(Str.String*,Int64*).exit"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define noundef i1 @"Str.String.isNumber(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #20 {
entry:
  %v = alloca double, align 8
  %0 = call i1 @"Str.String.parseDouble(Str.String*,Double*)"(ptr %this, ptr nonnull %v)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %entry, %err.propagate
  %common.ret.op = phi i1 [ false, %err.propagate ], [ %0, %entry ]
  ret i1 %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define i64 @"Str.String.toLong(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #20 {
entry:
  %end.i.i = alloca ptr, align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %end.i.i)
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp.i.i = icmp eq i64 %1, 0
  %err.flag.pr.pre.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.pr.pre.i, 0
  br i1 %eqtmp.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.i", label %ifcont.i.i

ifcont.i.i:                                       ; preds = %entry
  store ptr null, ptr %end.i.i, align 8
  br i1 %err.raised.not.i, label %err.cont.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread.i"

err.cont.i.i:                                     ; preds = %ifcont.i.i
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i.i.i = icmp eq ptr %2, null
  %spec.select.i.i.i = select i1 %eqtmp.i.i.i, ptr @utf8str.32, ptr %2
  %3 = call i64 @strtoll(ptr nonnull %spec.select.i.i.i, ptr nonnull %end.i.i, i32 10)
  %err.flag1.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i = icmp eq i8 %err.flag1.i.i, 0
  br i1 %err.raised2.not.i.i, label %err.cont8.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread.i"

err.cont8.i.i:                                    ; preds = %err.cont.i.i
  %end.val.i.i = load ptr, ptr %end.i.i, align 8
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i33.i.i = icmp eq ptr %4, null
  %spec.select.i34.i.i = select i1 %eqtmp.i33.i.i, ptr @utf8str.32, ptr %4
  %eqtmp9.i.i = icmp eq ptr %end.val.i.i, %spec.select.i34.i.i
  br i1 %eqtmp9.i.i, label %"Str.String.toLong(Str.String*,Int64).exit", label %err.cont16.i.i

err.cont16.i.i:                                   ; preds = %err.cont8.i.i, %while.body.i.i
  %ptradd36.i.i = phi ptr [ %ptradd.i.i, %while.body.i.i ], [ %end.val.i.i, %err.cont8.i.i ]
  %load.deref.i.i = load i8, ptr %ptradd36.i.i, align 1
  switch i8 %load.deref.i.i, label %while.end.i.i [
    i8 32, label %while.body.i.i
    i8 13, label %while.body.i.i
    i8 10, label %while.body.i.i
    i8 9, label %while.body.i.i
  ]

while.body.i.i:                                   ; preds = %err.cont16.i.i, %err.cont16.i.i, %err.cont16.i.i, %err.cont16.i.i
  %ptradd.i.i = getelementptr i8, ptr %ptradd36.i.i, i64 1
  br label %err.cont16.i.i

while.end.i.i:                                    ; preds = %err.cont16.i.i
  %netmp.not.i.i = icmp ne i8 %load.deref.i.i, 0
  %5 = add i64 %3, -9223372036854775807
  %lortmp.i.i = icmp ult i64 %5, 2
  %or.cond.i.i = select i1 %netmp.not.i.i, i1 true, i1 %lortmp.i.i
  %spec.select.i = select i1 %or.cond.i.i, i64 0, i64 %3
  br label %"Str.String.toLong(Str.String*,Int64).exit"

"Str.String.parseInt(Str.String*,Int64*).exit.thread.i": ; preds = %err.cont.i.i, %ifcont.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  br label %err.propagate

"Str.String.parseInt(Str.String*,Int64*).exit.i": ; preds = %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  br i1 %err.raised.not.i, label %common.ret, label %err.propagate

"Str.String.toLong(Str.String*,Int64).exit":      ; preds = %err.cont8.i.i, %while.end.i.i
  %v.0.ph.ph.i = phi i64 [ 0, %err.cont8.i.i ], [ %spec.select.i, %while.end.i.i ]
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  br label %common.ret

common.ret:                                       ; preds = %"Str.String.toLong(Str.String*,Int64).exit", %"Str.String.parseInt(Str.String*,Int64*).exit.i", %err.propagate
  %common.ret.op = phi i64 [ 0, %err.propagate ], [ %v.0.ph.ph.i, %"Str.String.toLong(Str.String*,Int64).exit" ], [ 0, %"Str.String.parseInt(Str.String*,Int64*).exit.i" ]
  ret i64 %common.ret.op

err.propagate:                                    ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.i", %"Str.String.parseInt(Str.String*,Int64*).exit.thread.i"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define i64 @"Str.String.toLong(Str.String*,Int64)"(ptr nofree readonly captures(none) %this, i64 %fallback) local_unnamed_addr #20 {
entry:
  %end.i = alloca ptr, align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %end.i)
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp.i = icmp eq i64 %1, 0
  %err.flag.pr.pre = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag.pr.pre, 0
  br i1 %eqtmp.i, label %"Str.String.parseInt(Str.String*,Int64*).exit", label %ifcont.i

ifcont.i:                                         ; preds = %entry
  store ptr null, ptr %end.i, align 8
  br i1 %err.raised.not, label %err.cont.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread"

err.cont.i:                                       ; preds = %ifcont.i
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i.i = icmp eq ptr %2, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.32, ptr %2
  %3 = call i64 @strtoll(ptr nonnull %spec.select.i.i, ptr nonnull %end.i, i32 10)
  %err.flag1.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i = icmp eq i8 %err.flag1.i, 0
  br i1 %err.raised2.not.i, label %err.cont8.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread"

err.cont8.i:                                      ; preds = %err.cont.i
  %end.val.i = load ptr, ptr %end.i, align 8
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i33.i = icmp eq ptr %4, null
  %spec.select.i34.i = select i1 %eqtmp.i33.i, ptr @utf8str.32, ptr %4
  %eqtmp9.i = icmp eq ptr %end.val.i, %spec.select.i34.i
  br i1 %eqtmp9.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread5", label %err.cont16.i

err.cont16.i:                                     ; preds = %err.cont8.i, %while.body.i
  %ptradd36.i = phi ptr [ %ptradd.i, %while.body.i ], [ %end.val.i, %err.cont8.i ]
  %load.deref.i = load i8, ptr %ptradd36.i, align 1
  switch i8 %load.deref.i, label %while.end.i [
    i8 32, label %while.body.i
    i8 13, label %while.body.i
    i8 10, label %while.body.i
    i8 9, label %while.body.i
  ]

while.body.i:                                     ; preds = %err.cont16.i, %err.cont16.i, %err.cont16.i, %err.cont16.i
  %ptradd.i = getelementptr i8, ptr %ptradd36.i, i64 1
  br label %err.cont16.i

while.end.i:                                      ; preds = %err.cont16.i
  %netmp.not.i = icmp ne i8 %load.deref.i, 0
  %5 = add i64 %3, -9223372036854775807
  %lortmp.i = icmp ult i64 %5, 2
  %or.cond.i = select i1 %netmp.not.i, i1 true, i1 %lortmp.i
  %spec.select = select i1 %or.cond.i, i64 %fallback, i64 %3
  br label %"Str.String.parseInt(Str.String*,Int64*).exit.thread5"

"Str.String.parseInt(Str.String*,Int64*).exit.thread": ; preds = %err.cont.i, %ifcont.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br label %err.propagate

"Str.String.parseInt(Str.String*,Int64*).exit.thread5": ; preds = %while.end.i, %err.cont8.i
  %v.0.ph.ph = phi i64 [ %fallback, %err.cont8.i ], [ %spec.select, %while.end.i ]
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br label %common.ret

"Str.String.parseInt(Str.String*,Int64*).exit":   ; preds = %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.thread5", %"Str.String.parseInt(Str.String*,Int64*).exit", %err.propagate
  %common.ret.op = phi i64 [ 0, %err.propagate ], [ %fallback, %"Str.String.parseInt(Str.String*,Int64*).exit" ], [ %v.0.ph.ph, %"Str.String.parseInt(Str.String*,Int64*).exit.thread5" ]
  ret i64 %common.ret.op

err.propagate:                                    ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.thread", %"Str.String.parseInt(Str.String*,Int64*).exit"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define i32 @"Str.String.toInt(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #20 {
entry:
  %end.i.i = alloca ptr, align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %end.i.i)
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp.i.i = icmp eq i64 %1, 0
  %err.flag.pr.pre.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.pr.pre.i, 0
  br i1 %eqtmp.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.i", label %ifcont.i.i

ifcont.i.i:                                       ; preds = %entry
  store ptr null, ptr %end.i.i, align 8
  br i1 %err.raised.not.i, label %err.cont.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread.i"

err.cont.i.i:                                     ; preds = %ifcont.i.i
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i.i.i = icmp eq ptr %2, null
  %spec.select.i.i.i = select i1 %eqtmp.i.i.i, ptr @utf8str.32, ptr %2
  %3 = call i64 @strtoll(ptr nonnull %spec.select.i.i.i, ptr nonnull %end.i.i, i32 10)
  %err.flag1.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i = icmp eq i8 %err.flag1.i.i, 0
  br i1 %err.raised2.not.i.i, label %err.cont8.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread.i"

err.cont8.i.i:                                    ; preds = %err.cont.i.i
  %end.val.i.i = load ptr, ptr %end.i.i, align 8
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i33.i.i = icmp eq ptr %4, null
  %spec.select.i34.i.i = select i1 %eqtmp.i33.i.i, ptr @utf8str.32, ptr %4
  %eqtmp9.i.i = icmp eq ptr %end.val.i.i, %spec.select.i34.i.i
  br i1 %eqtmp9.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread23.i", label %err.cont16.i.i

err.cont16.i.i:                                   ; preds = %err.cont8.i.i, %while.body.i.i
  %ptradd36.i.i = phi ptr [ %ptradd.i.i, %while.body.i.i ], [ %end.val.i.i, %err.cont8.i.i ]
  %load.deref.i.i = load i8, ptr %ptradd36.i.i, align 1
  switch i8 %load.deref.i.i, label %while.end.i.i [
    i8 32, label %while.body.i.i
    i8 13, label %while.body.i.i
    i8 10, label %while.body.i.i
    i8 9, label %while.body.i.i
  ]

while.body.i.i:                                   ; preds = %err.cont16.i.i, %err.cont16.i.i, %err.cont16.i.i, %err.cont16.i.i
  %ptradd.i.i = getelementptr i8, ptr %ptradd36.i.i, i64 1
  br label %err.cont16.i.i

while.end.i.i:                                    ; preds = %err.cont16.i.i
  %netmp.not.i.i = icmp ne i8 %load.deref.i.i, 0
  %5 = add i64 %3, -9223372036854775807
  %lortmp.i.i = icmp ult i64 %5, 2
  %or.cond.i.i = select i1 %netmp.not.i.i, i1 true, i1 %lortmp.i.i
  br i1 %or.cond.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread23.i", label %ifcont.i

"Str.String.parseInt(Str.String*,Int64*).exit.thread.i": ; preds = %err.cont.i.i, %ifcont.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  br label %err.propagate

"Str.String.parseInt(Str.String*,Int64*).exit.thread23.i": ; preds = %while.end.i.i, %err.cont8.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  br label %common.ret

"Str.String.parseInt(Str.String*,Int64*).exit.i": ; preds = %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  br i1 %err.raised.not.i, label %common.ret, label %err.propagate

ifcont.i:                                         ; preds = %while.end.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  %6 = add i64 %3, -2147483648
  %lortmp.i = icmp ult i64 %6, -4294967296
  %int.cast.i = trunc nsw i64 %3 to i32
  %spec.select.i = select i1 %lortmp.i, i32 0, i32 %int.cast.i
  br label %common.ret

common.ret:                                       ; preds = %ifcont.i, %"Str.String.parseInt(Str.String*,Int64*).exit.thread23.i", %"Str.String.parseInt(Str.String*,Int64*).exit.i", %err.propagate
  %common.ret.op = phi i32 [ 0, %err.propagate ], [ 0, %"Str.String.parseInt(Str.String*,Int64*).exit.i" ], [ 0, %"Str.String.parseInt(Str.String*,Int64*).exit.thread23.i" ], [ %spec.select.i, %ifcont.i ]
  ret i32 %common.ret.op

err.propagate:                                    ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.i", %"Str.String.parseInt(Str.String*,Int64*).exit.thread.i"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define i32 @"Str.String.toInt(Str.String*,Int32)"(ptr nofree readonly captures(none) %this, i32 %fallback) local_unnamed_addr #20 {
entry:
  %end.i = alloca ptr, align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %end.i)
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp.i = icmp eq i64 %1, 0
  %err.flag.pr.pre = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag.pr.pre, 0
  br i1 %eqtmp.i, label %"Str.String.parseInt(Str.String*,Int64*).exit", label %ifcont.i

ifcont.i:                                         ; preds = %entry
  store ptr null, ptr %end.i, align 8
  br i1 %err.raised.not, label %err.cont.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread"

err.cont.i:                                       ; preds = %ifcont.i
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i.i = icmp eq ptr %2, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.32, ptr %2
  %3 = call i64 @strtoll(ptr nonnull %spec.select.i.i, ptr nonnull %end.i, i32 10)
  %err.flag1.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i = icmp eq i8 %err.flag1.i, 0
  br i1 %err.raised2.not.i, label %err.cont8.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread"

err.cont8.i:                                      ; preds = %err.cont.i
  %end.val.i = load ptr, ptr %end.i, align 8
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i33.i = icmp eq ptr %4, null
  %spec.select.i34.i = select i1 %eqtmp.i33.i, ptr @utf8str.32, ptr %4
  %eqtmp9.i = icmp eq ptr %end.val.i, %spec.select.i34.i
  br i1 %eqtmp9.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread23", label %err.cont16.i

err.cont16.i:                                     ; preds = %err.cont8.i, %while.body.i
  %ptradd36.i = phi ptr [ %ptradd.i, %while.body.i ], [ %end.val.i, %err.cont8.i ]
  %load.deref.i = load i8, ptr %ptradd36.i, align 1
  switch i8 %load.deref.i, label %while.end.i [
    i8 32, label %while.body.i
    i8 13, label %while.body.i
    i8 10, label %while.body.i
    i8 9, label %while.body.i
  ]

while.body.i:                                     ; preds = %err.cont16.i, %err.cont16.i, %err.cont16.i, %err.cont16.i
  %ptradd.i = getelementptr i8, ptr %ptradd36.i, i64 1
  br label %err.cont16.i

while.end.i:                                      ; preds = %err.cont16.i
  %netmp.not.i = icmp ne i8 %load.deref.i, 0
  %5 = add i64 %3, -9223372036854775807
  %lortmp.i = icmp ult i64 %5, 2
  %or.cond.i = select i1 %netmp.not.i, i1 true, i1 %lortmp.i
  br i1 %or.cond.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread23", label %ifcont

"Str.String.parseInt(Str.String*,Int64*).exit.thread": ; preds = %err.cont.i, %ifcont.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br label %err.propagate

"Str.String.parseInt(Str.String*,Int64*).exit.thread23": ; preds = %err.cont8.i, %while.end.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br label %common.ret

"Str.String.parseInt(Str.String*,Int64*).exit":   ; preds = %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.thread23", %"Str.String.parseInt(Str.String*,Int64*).exit", %ifcont, %err.propagate
  %common.ret.op = phi i32 [ 0, %err.propagate ], [ %spec.select, %ifcont ], [ %fallback, %"Str.String.parseInt(Str.String*,Int64*).exit" ], [ %fallback, %"Str.String.parseInt(Str.String*,Int64*).exit.thread23" ]
  ret i32 %common.ret.op

err.propagate:                                    ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.thread", %"Str.String.parseInt(Str.String*,Int64*).exit"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

ifcont:                                           ; preds = %while.end.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  %6 = add i64 %3, -2147483648
  %lortmp = icmp ult i64 %6, -4294967296
  %int.cast = trunc nsw i64 %3 to i32
  %spec.select = select i1 %lortmp, i32 %fallback, i32 %int.cast
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define double @"Str.String.toDouble(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #20 {
entry:
  %v.i = alloca double, align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %v.i)
  store double 0.000000e+00, ptr %v.i, align 8
  %0 = call i1 @"Str.String.parseDouble(Str.String*,Double*)"(ptr readonly %this, ptr nonnull %v.i)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %"Str.String.toDouble(Str.String*,Double).exit.thread", label %err.propagate

"Str.String.toDouble(Str.String*,Double).exit.thread": ; preds = %entry
  %v.val.i = load double, ptr %v.i, align 8
  call void @llvm.lifetime.end.p0(ptr nonnull %v.i)
  br label %common.ret

common.ret:                                       ; preds = %"Str.String.toDouble(Str.String*,Double).exit.thread", %err.propagate
  %common.ret.op = phi double [ 0.000000e+00, %err.propagate ], [ %v.val.i, %"Str.String.toDouble(Str.String*,Double).exit.thread" ]
  ret double %common.ret.op

err.propagate:                                    ; preds = %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %v.i)
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define double @"Str.String.toDouble(Str.String*,Double)"(ptr nofree readonly captures(none) %this, double %fallback) local_unnamed_addr #20 {
entry:
  %v = alloca double, align 8
  store double %fallback, ptr %v, align 8
  %0 = call i1 @"Str.String.parseDouble(Str.String*,Double*)"(ptr %this, ptr nonnull %v)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %err.propagate
  %common.ret.op = phi double [ 0.000000e+00, %err.propagate ], [ %v.val, %err.cont ]
  ret double %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %entry
  %v.val = load double, ptr %v, align 8
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define { i1, i64 } @"Str.String.tryLong(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #20 {
entry:
  %end.i = alloca ptr, align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %end.i)
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp.i = icmp eq i64 %1, 0
  %err.flag.pr.pre = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag.pr.pre, 0
  br i1 %eqtmp.i, label %"Str.String.parseInt(Str.String*,Int64*).exit", label %ifcont.i

ifcont.i:                                         ; preds = %entry
  store ptr null, ptr %end.i, align 8
  br i1 %err.raised.not, label %err.cont.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread"

err.cont.i:                                       ; preds = %ifcont.i
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i.i = icmp eq ptr %2, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.32, ptr %2
  %3 = call i64 @strtoll(ptr nonnull %spec.select.i.i, ptr nonnull %end.i, i32 10)
  %err.flag1.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i = icmp eq i8 %err.flag1.i, 0
  br i1 %err.raised2.not.i, label %err.cont8.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread"

err.cont8.i:                                      ; preds = %err.cont.i
  %end.val.i = load ptr, ptr %end.i, align 8
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i33.i = icmp eq ptr %4, null
  %spec.select.i34.i = select i1 %eqtmp.i33.i, ptr @utf8str.32, ptr %4
  %eqtmp9.i = icmp eq ptr %end.val.i, %spec.select.i34.i
  br i1 %eqtmp9.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread16", label %err.cont16.i

err.cont16.i:                                     ; preds = %err.cont8.i, %while.body.i
  %ptradd36.i = phi ptr [ %ptradd.i, %while.body.i ], [ %end.val.i, %err.cont8.i ]
  %load.deref.i = load i8, ptr %ptradd36.i, align 1
  switch i8 %load.deref.i, label %while.end.i [
    i8 32, label %while.body.i
    i8 13, label %while.body.i
    i8 10, label %while.body.i
    i8 9, label %while.body.i
  ]

while.body.i:                                     ; preds = %err.cont16.i, %err.cont16.i, %err.cont16.i, %err.cont16.i
  %ptradd.i = getelementptr i8, ptr %ptradd36.i, i64 1
  br label %err.cont16.i

while.end.i:                                      ; preds = %err.cont16.i
  %netmp.not.i = icmp ne i8 %load.deref.i, 0
  %5 = add i64 %3, -9223372036854775807
  %lortmp.i = icmp ult i64 %5, 2
  %or.cond.i = select i1 %netmp.not.i, i1 true, i1 %lortmp.i
  br i1 %or.cond.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread16", label %ifcont

"Str.String.parseInt(Str.String*,Int64*).exit.thread": ; preds = %err.cont.i, %ifcont.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br label %err.propagate

"Str.String.parseInt(Str.String*,Int64*).exit.thread16": ; preds = %err.cont8.i, %while.end.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br label %common.ret

"Str.String.parseInt(Str.String*,Int64*).exit":   ; preds = %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.thread16", %"Str.String.parseInt(Str.String*,Int64*).exit", %ifcont, %err.propagate
  %common.ret.op = phi { i1, i64 } [ zeroinitializer, %err.propagate ], [ %6, %ifcont ], [ { i1 false, i64 undef }, %"Str.String.parseInt(Str.String*,Int64*).exit" ], [ { i1 false, i64 undef }, %"Str.String.parseInt(Str.String*,Int64*).exit.thread16" ]
  ret { i1, i64 } %common.ret.op

err.propagate:                                    ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.thread", %"Str.String.parseInt(Str.String*,Int64*).exit"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

ifcont:                                           ; preds = %while.end.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  %6 = insertvalue { i1, i64 } { i1 true, i64 undef }, i64 %3, 1
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define { i1, i32 } @"Str.String.tryInt(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #20 {
entry:
  %end.i = alloca ptr, align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %end.i)
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp.i = icmp eq i64 %1, 0
  %err.flag.pr.pre = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag.pr.pre, 0
  br i1 %eqtmp.i, label %"Str.String.parseInt(Str.String*,Int64*).exit", label %ifcont.i

ifcont.i:                                         ; preds = %entry
  store ptr null, ptr %end.i, align 8
  br i1 %err.raised.not, label %err.cont.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread"

err.cont.i:                                       ; preds = %ifcont.i
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i.i = icmp eq ptr %2, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.32, ptr %2
  %3 = call i64 @strtoll(ptr nonnull %spec.select.i.i, ptr nonnull %end.i, i32 10)
  %err.flag1.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i = icmp eq i8 %err.flag1.i, 0
  br i1 %err.raised2.not.i, label %err.cont8.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread"

err.cont8.i:                                      ; preds = %err.cont.i
  %end.val.i = load ptr, ptr %end.i, align 8
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i33.i = icmp eq ptr %4, null
  %spec.select.i34.i = select i1 %eqtmp.i33.i, ptr @utf8str.32, ptr %4
  %eqtmp9.i = icmp eq ptr %end.val.i, %spec.select.i34.i
  br i1 %eqtmp9.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread21", label %err.cont16.i

err.cont16.i:                                     ; preds = %err.cont8.i, %while.body.i
  %ptradd36.i = phi ptr [ %ptradd.i, %while.body.i ], [ %end.val.i, %err.cont8.i ]
  %load.deref.i = load i8, ptr %ptradd36.i, align 1
  switch i8 %load.deref.i, label %while.end.i [
    i8 32, label %while.body.i
    i8 13, label %while.body.i
    i8 10, label %while.body.i
    i8 9, label %while.body.i
  ]

while.body.i:                                     ; preds = %err.cont16.i, %err.cont16.i, %err.cont16.i, %err.cont16.i
  %ptradd.i = getelementptr i8, ptr %ptradd36.i, i64 1
  br label %err.cont16.i

while.end.i:                                      ; preds = %err.cont16.i
  %netmp.not.i = icmp ne i8 %load.deref.i, 0
  %5 = add i64 %3, -9223372036854775807
  %lortmp.i = icmp ult i64 %5, 2
  %or.cond.i = select i1 %netmp.not.i, i1 true, i1 %lortmp.i
  br i1 %or.cond.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread21", label %ifcont

"Str.String.parseInt(Str.String*,Int64*).exit.thread": ; preds = %err.cont.i, %ifcont.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br label %err.propagate

"Str.String.parseInt(Str.String*,Int64*).exit.thread21": ; preds = %err.cont8.i, %while.end.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br label %common.ret

"Str.String.parseInt(Str.String*,Int64*).exit":   ; preds = %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.thread21", %"Str.String.parseInt(Str.String*,Int64*).exit", %ifcont, %ifcont4, %err.propagate
  %common.ret.op = phi { i1, i32 } [ zeroinitializer, %err.propagate ], [ %nullable_value, %ifcont4 ], [ { i1 false, i32 undef }, %ifcont ], [ { i1 false, i32 undef }, %"Str.String.parseInt(Str.String*,Int64*).exit" ], [ { i1 false, i32 undef }, %"Str.String.parseInt(Str.String*,Int64*).exit.thread21" ]
  ret { i1, i32 } %common.ret.op

err.propagate:                                    ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.thread", %"Str.String.parseInt(Str.String*,Int64*).exit"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

ifcont:                                           ; preds = %while.end.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i)
  %6 = add i64 %3, -2147483648
  %lortmp = icmp ult i64 %6, -4294967296
  br i1 %lortmp, label %common.ret, label %ifcont4

ifcont4:                                          ; preds = %ifcont
  %int.cast = trunc nsw i64 %3 to i32
  %nullable_value = insertvalue { i1, i32 } { i1 true, i32 undef }, i32 %int.cast, 1
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define { i1, double } @"Str.String.tryDouble(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #20 {
entry:
  %v = alloca double, align 8
  store double 0.000000e+00, ptr %v, align 8
  %0 = call i1 @"Str.String.parseDouble(Str.String*,Double*)"(ptr %this, ptr nonnull %v)
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %err.propagate

common.ret:                                       ; preds = %err.cont, %ifcont, %err.propagate
  %common.ret.op = phi { i1, double } [ zeroinitializer, %err.propagate ], [ %1, %ifcont ], [ { i1 false, double undef }, %err.cont ]
  ret { i1, double } %common.ret.op

err.propagate:                                    ; preds = %entry
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

err.cont:                                         ; preds = %entry
  br i1 %0, label %ifcont, label %common.ret

ifcont:                                           ; preds = %err.cont
  %v.val = load double, ptr %v, align 8
  %1 = insertvalue { i1, double } { i1 true, double undef }, double %v.val, 1
  br label %common.ret
}

; Function Attrs: nofree norecurse nosync nounwind memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define { i1, i8 } @"Str.String.tryChar(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #16 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ulttmp15.not = icmp eq i64 %1, 0
  br i1 %ulttmp15.not, label %common.ret, label %for.body.lr.ph

for.body.lr.ph:                                   ; preds = %entry
  %2 = load ptr, ptr %this, align 8
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %for.body, label %err.propagate

for.body:                                         ; preds = %for.body.lr.ph, %ifcont
  %i.016 = phi i32 [ %addtmp, %ifcont ], [ 0, %for.body.lr.ph ]
  %sext = sext i32 %i.016 to i64
  %index.ptr = getelementptr i8, ptr %2, i64 %sext
  %load.index = load i8, ptr %index.ptr, align 1
  switch i8 %load.index, label %then [
    i8 32, label %ifcont
    i8 13, label %ifcont
    i8 10, label %ifcont
    i8 9, label %ifcont
  ]

common.ret:                                       ; preds = %ifcont, %entry, %then, %err.propagate
  %common.ret.op = phi { i1, i8 } [ zeroinitializer, %err.propagate ], [ %nullable_value, %then ], [ { i1 false, i8 undef }, %entry ], [ { i1 false, i8 undef }, %ifcont ]
  ret { i1, i8 } %common.ret.op

err.propagate:                                    ; preds = %for.body.lr.ph
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

then:                                             ; preds = %for.body
  %nullable_value = insertvalue { i1, i8 } { i1 true, i8 undef }, i8 %load.index, 1
  br label %common.ret

ifcont:                                           ; preds = %for.body, %for.body, %for.body, %for.body
  %addtmp = add i32 %i.016, 1
  %widen = zext i32 %addtmp to i64
  %ulttmp = icmp ugt i64 %1, %widen
  br i1 %ulttmp, label %for.body, label %common.ret
}

; Function Attrs: nofree norecurse nosync nounwind memory(readwrite, inaccessiblemem: none, target_mem: none)
define void @"Str.String.trim(Str.String*)"(ptr nofree captures(none) %this) local_unnamed_addr #21 {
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
  %ulttmp13.not = icmp eq i64 %1, 0
  br i1 %ulttmp13.not, label %common.ret, label %for.body

for.body:                                         ; preds = %entry, %err.cont8
  %i.014 = phi i32 [ %addtmp, %err.cont8 ], [ 0, %entry ]
  %2 = load ptr, ptr %this, align 8
  %sext = sext i32 %i.014 to i64
  %index.ptr = getelementptr i8, ptr %2, i64 %sext
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %for.body
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %err.cont8, %common.ret.sink.split, %entry
  ret void

err.cont:                                         ; preds = %for.body
  %load.index = load i8, ptr %index.ptr, align 1
  %int.cast.i = zext i8 %load.index to i32
  %3 = tail call i32 @toupper(i32 %int.cast.i)
  %err.flag5 = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not = icmp eq i8 %err.flag5, 0
  br i1 %err.raised6.not, label %err.cont8, label %common.ret.sink.split

err.cont8:                                        ; preds = %err.cont
  %int.cast = trunc i32 %3 to i8
  store i8 %int.cast, ptr %index.ptr, align 1
  %addtmp = add i32 %i.014, 1
  %widen = zext i32 %addtmp to i64
  %ulttmp = icmp ugt i64 %1, %widen
  br i1 %ulttmp, label %for.body, label %common.ret
}

define void @"Str.String.toLower(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ulttmp13.not = icmp eq i64 %1, 0
  br i1 %ulttmp13.not, label %common.ret, label %for.body

for.body:                                         ; preds = %entry, %err.cont8
  %i.014 = phi i32 [ %addtmp, %err.cont8 ], [ 0, %entry ]
  %2 = load ptr, ptr %this, align 8
  %sext = sext i32 %i.014 to i64
  %index.ptr = getelementptr i8, ptr %2, i64 %sext
  %err.flag = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not = icmp eq i8 %err.flag, 0
  br i1 %err.raised.not, label %err.cont, label %common.ret.sink.split

common.ret.sink.split:                            ; preds = %err.cont, %for.body
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret

common.ret:                                       ; preds = %err.cont8, %common.ret.sink.split, %entry
  ret void

err.cont:                                         ; preds = %for.body
  %load.index = load i8, ptr %index.ptr, align 1
  %int.cast.i = zext i8 %load.index to i32
  %3 = tail call i32 @tolower(i32 %int.cast.i)
  %err.flag5 = load i8, ptr @__omni_err_flag, align 1
  %err.raised6.not = icmp eq i8 %err.flag5, 0
  br i1 %err.raised6.not, label %err.cont8, label %common.ret.sink.split

err.cont8:                                        ; preds = %err.cont
  %int.cast = trunc i32 %3 to i8
  store i8 %int.cast, ptr %index.ptr, align 1
  %addtmp = add i32 %i.014, 1
  %widen = zext i32 %addtmp to i64
  %ulttmp = icmp ugt i64 %1, %widen
  br i1 %ulttmp, label %for.body, label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.replace(Str.String*,Char*,Char*)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %find, ptr nofree readonly captures(none) %with) local_unnamed_addr #11 {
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
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.32, ptr %3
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

; Function Attrs: nofree norecurse nounwind
define { i1, i64 } @"Str.String.operatoras:Int64?(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #20 {
entry:
  %end.i.i = alloca ptr, align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %end.i.i)
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp.i.i = icmp eq i64 %1, 0
  %err.flag.pr.pre.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.pr.pre.i, 0
  br i1 %eqtmp.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.i", label %ifcont.i.i

ifcont.i.i:                                       ; preds = %entry
  store ptr null, ptr %end.i.i, align 8
  br i1 %err.raised.not.i, label %err.cont.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread.i"

err.cont.i.i:                                     ; preds = %ifcont.i.i
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i.i.i = icmp eq ptr %2, null
  %spec.select.i.i.i = select i1 %eqtmp.i.i.i, ptr @utf8str.32, ptr %2
  %3 = call i64 @strtoll(ptr nonnull %spec.select.i.i.i, ptr nonnull %end.i.i, i32 10)
  %err.flag1.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i = icmp eq i8 %err.flag1.i.i, 0
  br i1 %err.raised2.not.i.i, label %err.cont8.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread.i"

err.cont8.i.i:                                    ; preds = %err.cont.i.i
  %end.val.i.i = load ptr, ptr %end.i.i, align 8
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i33.i.i = icmp eq ptr %4, null
  %spec.select.i34.i.i = select i1 %eqtmp.i33.i.i, ptr @utf8str.32, ptr %4
  %eqtmp9.i.i = icmp eq ptr %end.val.i.i, %spec.select.i34.i.i
  br i1 %eqtmp9.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread16.i", label %err.cont16.i.i

err.cont16.i.i:                                   ; preds = %err.cont8.i.i, %while.body.i.i
  %ptradd36.i.i = phi ptr [ %ptradd.i.i, %while.body.i.i ], [ %end.val.i.i, %err.cont8.i.i ]
  %load.deref.i.i = load i8, ptr %ptradd36.i.i, align 1
  switch i8 %load.deref.i.i, label %while.end.i.i [
    i8 32, label %while.body.i.i
    i8 13, label %while.body.i.i
    i8 10, label %while.body.i.i
    i8 9, label %while.body.i.i
  ]

while.body.i.i:                                   ; preds = %err.cont16.i.i, %err.cont16.i.i, %err.cont16.i.i, %err.cont16.i.i
  %ptradd.i.i = getelementptr i8, ptr %ptradd36.i.i, i64 1
  br label %err.cont16.i.i

while.end.i.i:                                    ; preds = %err.cont16.i.i
  %netmp.not.i.i = icmp ne i8 %load.deref.i.i, 0
  %5 = add i64 %3, -9223372036854775807
  %lortmp.i.i = icmp ult i64 %5, 2
  %or.cond.i.i = select i1 %netmp.not.i.i, i1 true, i1 %lortmp.i.i
  br i1 %or.cond.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread16.i", label %ifcont.i

"Str.String.parseInt(Str.String*,Int64*).exit.thread.i": ; preds = %err.cont.i.i, %ifcont.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  br label %err.propagate

"Str.String.parseInt(Str.String*,Int64*).exit.thread16.i": ; preds = %while.end.i.i, %err.cont8.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  br label %common.ret

"Str.String.parseInt(Str.String*,Int64*).exit.i": ; preds = %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  br i1 %err.raised.not.i, label %common.ret, label %err.propagate

ifcont.i:                                         ; preds = %while.end.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  %6 = insertvalue { i1, i64 } { i1 true, i64 undef }, i64 %3, 1
  br label %common.ret

common.ret:                                       ; preds = %ifcont.i, %"Str.String.parseInt(Str.String*,Int64*).exit.thread16.i", %"Str.String.parseInt(Str.String*,Int64*).exit.i", %err.propagate
  %common.ret.op = phi { i1, i64 } [ zeroinitializer, %err.propagate ], [ { i1 false, i64 undef }, %"Str.String.parseInt(Str.String*,Int64*).exit.i" ], [ { i1 false, i64 undef }, %"Str.String.parseInt(Str.String*,Int64*).exit.thread16.i" ], [ %6, %ifcont.i ]
  ret { i1, i64 } %common.ret.op

err.propagate:                                    ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.i", %"Str.String.parseInt(Str.String*,Int64*).exit.thread.i"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define { i1, i32 } @"Str.String.operatoras:Int32?(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #20 {
entry:
  %end.i.i = alloca ptr, align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %end.i.i)
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp.i.i = icmp eq i64 %1, 0
  %err.flag.pr.pre.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.pr.pre.i, 0
  br i1 %eqtmp.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.i", label %ifcont.i.i

ifcont.i.i:                                       ; preds = %entry
  store ptr null, ptr %end.i.i, align 8
  br i1 %err.raised.not.i, label %err.cont.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread.i"

err.cont.i.i:                                     ; preds = %ifcont.i.i
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i.i.i = icmp eq ptr %2, null
  %spec.select.i.i.i = select i1 %eqtmp.i.i.i, ptr @utf8str.32, ptr %2
  %3 = call i64 @strtoll(ptr nonnull %spec.select.i.i.i, ptr nonnull %end.i.i, i32 10)
  %err.flag1.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised2.not.i.i = icmp eq i8 %err.flag1.i.i, 0
  br i1 %err.raised2.not.i.i, label %err.cont8.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread.i"

err.cont8.i.i:                                    ; preds = %err.cont.i.i
  %end.val.i.i = load ptr, ptr %end.i.i, align 8
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i33.i.i = icmp eq ptr %4, null
  %spec.select.i34.i.i = select i1 %eqtmp.i33.i.i, ptr @utf8str.32, ptr %4
  %eqtmp9.i.i = icmp eq ptr %end.val.i.i, %spec.select.i34.i.i
  br i1 %eqtmp9.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread21.i", label %err.cont16.i.i

err.cont16.i.i:                                   ; preds = %err.cont8.i.i, %while.body.i.i
  %ptradd36.i.i = phi ptr [ %ptradd.i.i, %while.body.i.i ], [ %end.val.i.i, %err.cont8.i.i ]
  %load.deref.i.i = load i8, ptr %ptradd36.i.i, align 1
  switch i8 %load.deref.i.i, label %while.end.i.i [
    i8 32, label %while.body.i.i
    i8 13, label %while.body.i.i
    i8 10, label %while.body.i.i
    i8 9, label %while.body.i.i
  ]

while.body.i.i:                                   ; preds = %err.cont16.i.i, %err.cont16.i.i, %err.cont16.i.i, %err.cont16.i.i
  %ptradd.i.i = getelementptr i8, ptr %ptradd36.i.i, i64 1
  br label %err.cont16.i.i

while.end.i.i:                                    ; preds = %err.cont16.i.i
  %netmp.not.i.i = icmp ne i8 %load.deref.i.i, 0
  %5 = add i64 %3, -9223372036854775807
  %lortmp.i.i = icmp ult i64 %5, 2
  %or.cond.i.i = select i1 %netmp.not.i.i, i1 true, i1 %lortmp.i.i
  br i1 %or.cond.i.i, label %"Str.String.parseInt(Str.String*,Int64*).exit.thread21.i", label %ifcont.i

"Str.String.parseInt(Str.String*,Int64*).exit.thread.i": ; preds = %err.cont.i.i, %ifcont.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  br label %err.propagate

"Str.String.parseInt(Str.String*,Int64*).exit.thread21.i": ; preds = %while.end.i.i, %err.cont8.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  br label %common.ret

"Str.String.parseInt(Str.String*,Int64*).exit.i": ; preds = %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  br i1 %err.raised.not.i, label %common.ret, label %err.propagate

ifcont.i:                                         ; preds = %while.end.i.i
  call void @llvm.lifetime.end.p0(ptr nonnull %end.i.i)
  %6 = add i64 %3, -2147483648
  %lortmp.i = icmp ult i64 %6, -4294967296
  br i1 %lortmp.i, label %common.ret, label %ifcont4.i

ifcont4.i:                                        ; preds = %ifcont.i
  %int.cast.i = trunc nsw i64 %3 to i32
  %nullable_value.i = insertvalue { i1, i32 } { i1 true, i32 undef }, i32 %int.cast.i, 1
  br label %common.ret

common.ret:                                       ; preds = %ifcont4.i, %ifcont.i, %"Str.String.parseInt(Str.String*,Int64*).exit.thread21.i", %"Str.String.parseInt(Str.String*,Int64*).exit.i", %err.propagate
  %common.ret.op = phi { i1, i32 } [ zeroinitializer, %err.propagate ], [ { i1 false, i32 undef }, %"Str.String.parseInt(Str.String*,Int64*).exit.i" ], [ { i1 false, i32 undef }, %"Str.String.parseInt(Str.String*,Int64*).exit.thread21.i" ], [ { i1 false, i32 undef }, %ifcont.i ], [ %nullable_value.i, %ifcont4.i ]
  ret { i1, i32 } %common.ret.op

err.propagate:                                    ; preds = %"Str.String.parseInt(Str.String*,Int64*).exit.i", %"Str.String.parseInt(Str.String*,Int64*).exit.thread.i"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nofree norecurse nounwind
define { i1, double } @"Str.String.operatoras:Double?(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #20 {
entry:
  %v.i = alloca double, align 8
  call void @llvm.lifetime.start.p0(ptr nonnull %v.i)
  store double 0.000000e+00, ptr %v.i, align 8
  %0 = call i1 @"Str.String.parseDouble(Str.String*,Double*)"(ptr readonly %this, ptr nonnull %v.i)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont.i, label %err.propagate

err.cont.i:                                       ; preds = %entry
  br i1 %0, label %"Str.String.tryDouble(Str.String*).exit", label %"Str.String.tryDouble(Str.String*).exit.thread"

"Str.String.tryDouble(Str.String*).exit.thread":  ; preds = %err.cont.i
  call void @llvm.lifetime.end.p0(ptr nonnull %v.i)
  br label %common.ret

"Str.String.tryDouble(Str.String*).exit":         ; preds = %err.cont.i
  %v.val.i = load double, ptr %v.i, align 8
  %1 = insertvalue { i1, double } { i1 true, double undef }, double %v.val.i, 1
  call void @llvm.lifetime.end.p0(ptr nonnull %v.i)
  br label %common.ret

common.ret:                                       ; preds = %"Str.String.tryDouble(Str.String*).exit", %"Str.String.tryDouble(Str.String*).exit.thread", %err.propagate
  %common.ret.op = phi { i1, double } [ zeroinitializer, %err.propagate ], [ %1, %"Str.String.tryDouble(Str.String*).exit" ], [ { i1 false, double undef }, %"Str.String.tryDouble(Str.String*).exit.thread" ]
  ret { i1, double } %common.ret.op

err.propagate:                                    ; preds = %entry
  call void @llvm.lifetime.end.p0(ptr nonnull %v.i)
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: nofree norecurse nosync nounwind memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none)
define { i1, i8 } @"Str.String.operatoras:Char?(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr #16 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ulttmp15.not.i = icmp eq i64 %1, 0
  %err.flag.pr.pre = load i8, ptr @__omni_err_flag, align 1
  br i1 %ulttmp15.not.i, label %"Str.String.tryChar(Str.String*).exit", label %for.body.lr.ph.i

for.body.lr.ph.i:                                 ; preds = %entry
  %2 = load ptr, ptr %this, align 8
  %err.raised.not.i = icmp eq i8 %err.flag.pr.pre, 0
  br i1 %err.raised.not.i, label %for.body.i, label %err.propagate

for.body.i:                                       ; preds = %for.body.lr.ph.i, %ifcont.i
  %i.016.i = phi i32 [ %addtmp.i, %ifcont.i ], [ 0, %for.body.lr.ph.i ]
  %sext.i = sext i32 %i.016.i to i64
  %index.ptr.i = getelementptr i8, ptr %2, i64 %sext.i
  %load.index.i = load i8, ptr %index.ptr.i, align 1
  switch i8 %load.index.i, label %then.i [
    i8 32, label %ifcont.i
    i8 13, label %ifcont.i
    i8 10, label %ifcont.i
    i8 9, label %ifcont.i
  ]

then.i:                                           ; preds = %for.body.i
  %nullable_value.i = insertvalue { i1, i8 } { i1 true, i8 undef }, i8 %load.index.i, 1
  br label %"Str.String.tryChar(Str.String*).exit"

ifcont.i:                                         ; preds = %for.body.i, %for.body.i, %for.body.i, %for.body.i
  %addtmp.i = add i32 %i.016.i, 1
  %widen.i = zext i32 %addtmp.i to i64
  %ulttmp.i = icmp ugt i64 %1, %widen.i
  br i1 %ulttmp.i, label %for.body.i, label %"Str.String.tryChar(Str.String*).exit"

"Str.String.tryChar(Str.String*).exit":           ; preds = %ifcont.i, %entry, %then.i
  %common.ret.op.i.ph = phi { i1, i8 } [ %nullable_value.i, %then.i ], [ { i1 false, i8 undef }, %entry ], [ { i1 false, i8 undef }, %ifcont.i ]
  %err.raised.not = icmp eq i8 %err.flag.pr.pre, 0
  br i1 %err.raised.not, label %common.ret, label %err.propagate

common.ret:                                       ; preds = %"Str.String.tryChar(Str.String*).exit", %err.propagate
  %common.ret.op = phi { i1, i8 } [ zeroinitializer, %err.propagate ], [ %common.ret.op.i.ph, %"Str.String.tryChar(Str.String*).exit" ]
  ret { i1, i8 } %common.ret.op

err.propagate:                                    ; preds = %for.body.lr.ph.i, %"Str.String.tryChar(Str.String*).exit"
  store i8 1, ptr @__omni_err_flag, align 1
  br label %common.ret
}

; Function Attrs: mustprogress nofree nounwind willreturn memory(readwrite, target_mem: none)
define %omni.closure @"makeAdder(A.Arena*,Int32)"(ptr nofree captures(none) %a, i32 %k) local_unnamed_addr #9 {
entry:
  %0 = load ptr, ptr %a, align 8
  %eqtmp.i = icmp eq ptr %0, null
  br i1 %eqtmp.i, label %then.i, label %sc.rhs.i

sc.rhs.i:                                         ; preds = %entry
  %1 = getelementptr inbounds nuw i8, ptr %a, i64 8
  %2 = load i64, ptr %1, align 8
  %addtmp1.i = add i64 %2, 32
  %3 = getelementptr inbounds nuw i8, ptr %a, i64 16
  %4 = load i64, ptr %3, align 8
  %ugttmp.i = icmp ugt i64 %addtmp1.i, %4
  br i1 %ugttmp.i, label %then.i, label %ifcont17.i

then.i:                                           ; preds = %sc.rhs.i, %entry
  %5 = tail call dereferenceable_or_null(65536) ptr @malloc(i64 65536)
  call void @llvm.assume(i1 true) [ "nonnull"(ptr %5) ]
  %ptrtoint.i = ptrtoint ptr %0 to i64
  store i64 %ptrtoint.i, ptr %5, align 8
  store ptr %5, ptr %a, align 8
  %6 = getelementptr inbounds nuw i8, ptr %a, i64 16
  store i64 65536, ptr %6, align 8
  br label %ifcont17.i

ifcont17.i:                                       ; preds = %sc.rhs.i, %then.i
  %addtmp21.pre-phi.i = phi i64 [ 48, %then.i ], [ %addtmp1.i, %sc.rhs.i ]
  %7 = phi i64 [ 16, %then.i ], [ %2, %sc.rhs.i ]
  %8 = phi ptr [ %5, %then.i ], [ %0, %sc.rhs.i ]
  %ptrtoint18.i = ptrtoint ptr %8 to i64
  %9 = getelementptr inbounds nuw i8, ptr %a, i64 8
  %addtmp19.i = add i64 %7, %ptrtoint18.i
  %inttoptr.i = inttoptr i64 %addtmp19.i to ptr
  store i64 %addtmp21.pre-phi.i, ptr %9, align 8
  %10 = getelementptr inbounds nuw i8, ptr %inttoptr.i, i64 8
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(24) %10, i8 0, i64 24, i1 false)
  %11 = getelementptr inbounds nuw i8, ptr %inttoptr.i, i64 16
  store i32 %k, ptr %11, align 1
  store ptr %11, ptr %inttoptr.i, align 8
  %ret.load.unpack = load ptr, ptr @"addK(Int32)", align 8
  %12 = insertvalue %omni.closure poison, ptr %ret.load.unpack, 0
  %ret.load.unpack1 = load ptr, ptr getelementptr inbounds nuw (i8, ptr @"addK(Int32)", i64 8), align 8
  %ret.load2 = insertvalue %omni.closure %12, ptr %ret.load.unpack1, 1
  ret %omni.closure %ret.load2
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none)
define i32 @"addK(Int32)"(ptr nofree readonly captures(none) %env, i32 %x) local_unnamed_addr #18 {
entry:
  %cap.0 = load ptr, ptr %env, align 8
  %k.val = load i32, ptr %cap.0, align 4
  %addtmp = add i32 %k.val, %x
  ret i32 %addtmp
}

declare i32 @_setmode(i32, i32) local_unnamed_addr

define range(i32 0, 2) i32 @main() local_unnamed_addr {
entry:
  %0 = tail call i32 @_setmode(i32 0, i32 32768)
  %1 = tail call i32 @_setmode(i32 1, i32 32768)
  %2 = tail call i32 @_setmode(i32 2, i32 32768)
  %err.flag.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i = icmp eq i8 %err.flag.i, 0
  br i1 %err.raised.not.i, label %err.cont5.i, label %uncaught

err.cont5.i:                                      ; preds = %entry
  %3 = tail call dereferenceable_or_null(65536) ptr @malloc(i64 65536)
  call void @llvm.assume(i1 true) [ "nonnull"(ptr %3) ]
  store i64 0, ptr %3, align 8
  %ptrtoint18.i.i.i = ptrtoint ptr %3 to i64
  %addtmp19.i.i.i = add i64 %ptrtoint18.i.i.i, 16
  %inttoptr.i.i.i = inttoptr i64 %addtmp19.i.i.i to ptr
  %4 = getelementptr inbounds nuw i8, ptr %inttoptr.i.i.i, i64 8
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(24) %4, i8 0, i64 24, i1 false)
  %5 = getelementptr inbounds nuw i8, ptr %inttoptr.i.i.i, i64 16
  store i32 10, ptr %5, align 1
  store ptr %5, ptr %inttoptr.i.i.i, align 8
  %ret.load.unpack1.i.i = load ptr, ptr getelementptr inbounds nuw (i8, ptr @"addK(Int32)", i64 8), align 8
  %ret.load.unpack.i.i = load ptr, ptr @"addK(Int32)", align 8
  %6 = tail call i32 %ret.load.unpack.i.i(ptr %ret.load.unpack1.i.i, i32 5), !inline_history !7
  %err.flag6.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised7.not.i = icmp eq i8 %err.flag6.i, 0
  br i1 %err.raised7.not.i, label %err.cont9.i, label %uncaught

err.cont9.i:                                      ; preds = %err.cont5.i
  %int.cast.i.i = sext i32 %6 to i64
  tail call void @"Console.println(Int64)"(i64 %int.cast.i.i)
  %err.flag.i.i = load i8, ptr @__omni_err_flag, align 1
  %err.raised.not.i.i = icmp eq i8 %err.flag.i.i, 0
  br i1 %err.raised.not.i.i, label %common.ret, label %uncaught

common.ret:                                       ; preds = %err.cont9.i, %uncaught
  %common.ret.op = phi i32 [ 1, %uncaught ], [ 0, %err.cont9.i ]
  ret i32 %common.ret.op

uncaught:                                         ; preds = %err.cont9.i, %err.cont5.i, %entry
  store i8 1, ptr @__omni_err_flag, align 1
  %7 = tail call i32 @_write(i32 2, ptr nonnull @uncaught.msg.41, i32 58)
  br label %common.ret
}

declare i32 @_write(i32, ptr, i32) local_unnamed_addr

define range(i32 0, 2) i32 @main.40() local_unnamed_addr {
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
  %4 = tail call i32 @_write(i32 2, ptr nonnull @uncaught.msg.41, i32 58)
  br label %common.ret
}

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: write)
declare void @llvm.memset.p0.i64(ptr writeonly captures(none), i8, i64, i1 immarg) #22

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.memcpy.p0.p0.i64(ptr noalias writeonly captures(none), ptr noalias readonly captures(none), i64, i1 immarg) #23

; Function Attrs: nocallback nocreateundeforpoison nofree nosync nounwind speculatable willreturn memory(none)
declare i32 @llvm.smax.i32(i32, i32) #24

; Function Attrs: nocallback nocreateundeforpoison nofree nosync nounwind speculatable willreturn memory(none)
declare i32 @llvm.umin.i32(i32, i32) #24

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.memmove.p0.p0.i64(ptr writeonly captures(none), ptr readonly captures(none), i64, i1 immarg) #23

; Function Attrs: nofree nounwind
declare noundef i64 @fwrite(ptr noundef readonly captures(none), i64 noundef, i64 noundef, ptr noundef captures(none)) local_unnamed_addr #6

; Function Attrs: nofree nounwind
declare noundef i32 @fputc(i32 noundef, ptr noundef captures(none)) local_unnamed_addr #6

; Function Attrs: nocallback nocreateundeforpoison nofree nosync nounwind speculatable willreturn memory(none)
declare i64 @llvm.umax.i64(i64, i64) #24

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.start.p0(ptr captures(none)) #23

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.end.p0(ptr captures(none)) #23

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: read)
declare ptr @strchr(ptr, i32) local_unnamed_addr #25

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(inaccessiblemem: write)
declare void @llvm.assume(i1 noundef) #26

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
attributes #11 = { nounwind memory(readwrite, target_mem: none) }
attributes #12 = { nounwind memory(readwrite, target_mem: none) "os.copyctor" }
attributes #13 = { mustprogress nounwind willreturn memory(readwrite, target_mem: none) }
attributes #14 = { mustprogress nofree norecurse nosync nounwind willreturn memory(write, argmem: readwrite, inaccessiblemem: none, target_mem: none) }
attributes #15 = { mustprogress nofree norecurse nosync nounwind willreturn memory(argmem: read) }
attributes #16 = { nofree norecurse nosync nounwind memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none) }
attributes #17 = { mustprogress nofree norecurse nosync nounwind willreturn memory(readwrite, argmem: read, inaccessiblemem: none, target_mem: none) }
attributes #18 = { mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none) }
attributes #19 = { nounwind }
attributes #20 = { nofree norecurse nounwind }
attributes #21 = { nofree norecurse nosync nounwind memory(readwrite, inaccessiblemem: none, target_mem: none) }
attributes #22 = { nocallback nofree nosync nounwind willreturn memory(argmem: write) }
attributes #23 = { nocallback nofree nosync nounwind willreturn memory(argmem: readwrite) }
attributes #24 = { nocallback nocreateundeforpoison nofree nosync nounwind speculatable willreturn memory(none) }
attributes #25 = { nocallback nofree nosync nounwind willreturn memory(argmem: read) }
attributes #26 = { nocallback nofree nosync nounwind willreturn memory(inaccessiblemem: write) }

!llvm.module.flags = !{!0, !1, !2, !3}

!0 = !{i32 2, !"source.file", !"tests\\probes\\closures\\move01_copy_semantics.os"}
!1 = !{i32 2, !"language.standard", !"latest"}
!2 = !{i32 2, !"compile.mode", !"aot"}
!3 = !{i32 2, !"safety.level", i32 0}
!4 = distinct !{!4, !5}
!5 = !{!"llvm.loop.peeled.count", i32 1}
!6 = distinct !{null}
!7 = distinct !{null}
