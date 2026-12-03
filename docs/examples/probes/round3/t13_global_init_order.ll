; ModuleID = '.\docs\examples\probes\round3\t13_global_init_order.os'
source_filename = ".\\docs\\examples\\probes\\round3\\t13_global_init_order.os"
target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-unknown-windows-gnu"

@Console.colorSet = internal unnamed_addr global i1 false
@Console.useColor = internal unnamed_addr global i1 true
@GC = internal unnamed_addr global i1 false
@__interp_buf = internal global [4096 x i8] zeroinitializer
@__interp_idx = internal unnamed_addr global i32 0
@.interp.fmt = private unnamed_addr constant [22 x i8] c"file level: GC = %lld\00", align 1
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
@.interp.fmt.19 = private unnamed_addr constant [6 x i8] c"%s ok\00", align 1
@.interp.null.20 = private unnamed_addr constant [7 x i8] c"(null)\00", align 1
@.interp.fmt.21 = private unnamed_addr constant [27 x i8] c"%s FAIL got %lld want %lld\00", align 1
@.interp.fmt.22 = private unnamed_addr constant [22 x i8] c"in main:    GC = %lld\00", align 1

define noundef i32 @__top_level__() local_unnamed_addr {
entry:
  store i1 true, ptr @GC, align 1
  %interp.idx = load i32, ptr @__interp_idx, align 4
  %0 = add i32 %interp.idx, 1
  store i32 %0, ptr @__interp_idx, align 4
  %interp.slot = shl i32 %interp.idx, 9
  %1 = and i32 %interp.slot, 3584
  %2 = zext nneg i32 %1 to i64
  %interp.buf = getelementptr i8, ptr @__interp_buf, i64 %2
  %interp.len = tail call i32 (ptr, i64, ptr, ...) @os_snprintf(ptr %interp.buf, i64 512, ptr nonnull @.interp.fmt, i64 260)
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %4 = tail call i32 @fputs(ptr readonly %interp.buf, ptr %3)
  %5 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i = tail call i32 @fputc(i32 10, ptr %5)
  ret i32 0
}

; Function Attrs: mustprogress nofree nounwind willreturn allockind("alloc,uninitialized") allocsize(0) memory(inaccessiblemem: readwrite, errnomem: write)
declare noalias noundef ptr @malloc(i64 noundef) local_unnamed_addr #0

; Function Attrs: mustprogress nounwind willreturn allockind("free") memory(argmem: readwrite, inaccessiblemem: readwrite)
declare void @free(ptr allocptr noundef captures(none)) local_unnamed_addr #1

; Function Attrs: mustprogress nounwind willreturn allockind("realloc") allocsize(1) memory(argmem: readwrite, inaccessiblemem: readwrite, errnomem: write)
declare noalias noundef ptr @realloc(ptr allocptr captures(none), i64 noundef) local_unnamed_addr #2

; Function Attrs: mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: read)
declare i32 @memcmp(ptr captures(none), ptr captures(none), i64) local_unnamed_addr #3

; Function Attrs: mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: read)
declare i64 @strlen(ptr captures(none)) local_unnamed_addr #3

; Function Attrs: mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: read)
declare i32 @strcmp(ptr captures(none), ptr captures(none)) local_unnamed_addr #3

; Function Attrs: mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: read)
declare ptr @strstr(ptr, ptr captures(none)) local_unnamed_addr #3

; Function Attrs: mustprogress nocallback nofree nounwind willreturn
declare i64 @strtoll(ptr readonly, ptr captures(none), i32) local_unnamed_addr #4

; Function Attrs: nofree nounwind
declare noundef i32 @snprintf(ptr noalias noundef writeonly captures(none), i64 noundef, ptr noundef readonly captures(none), ...) local_unnamed_addr #5

declare i32 @toupper(i32) local_unnamed_addr

declare i32 @tolower(i32) local_unnamed_addr

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(none)
define i1 @"Str.isSpaceChar(Int32)"(i32 %c) local_unnamed_addr #6 {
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
  ret ptr %0
}

define ptr @"C.stdout()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  ret ptr %0
}

define ptr @"C.stderr()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 2)
  ret ptr %0
}

; Function Attrs: nofree nounwind
declare noundef i32 @fputs(ptr noundef readonly captures(none), ptr noundef captures(none)) local_unnamed_addr #5

; Function Attrs: nofree nounwind
declare noundef i32 @fgetc(ptr noundef captures(none)) local_unnamed_addr #5

; Function Attrs: nofree nounwind
declare noundef i32 @fflush(ptr noundef captures(none)) local_unnamed_addr #5

define void @"Sink.sinkWrite(Int32,Char*)"(i32 %level, ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %getmp = icmp sgt i32 %level, 1
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  br i1 %getmp, label %then, label %ifcont

then:                                             ; preds = %entry
  %1 = tail call i32 @fflush(ptr %0)
  %2 = tail call ptr @__acrt_iob_func(i32 2)
  br label %ifcont

ifcont:                                           ; preds = %entry, %then
  %.sink = phi ptr [ %2, %then ], [ %0, %entry ]
  %3 = tail call i32 @fputs(ptr %s, ptr %.sink)
  ret void
}

define void @"Sink.sinkFlush()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %1 = tail call i32 @fflush(ptr %0)
  ret void
}

define noundef i32 @"Sink.sinkReadChar()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 0)
  %1 = tail call i32 @fgetc(ptr %0)
  ret i32 %1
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
  ret ptr %0
}

define ptr @"Console.err()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 2)
  ret ptr %0
}

define void @"Console.print(Char*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %1 = tail call i32 @fputs(ptr readonly %s, ptr %0)
  ret void
}

define void @"Console.println(Char*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %1 = tail call i32 @fputs(ptr readonly %s, ptr %0)
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc = tail call i32 @fputc(i32 10, ptr %2)
  ret void
}

define void @"Console.println(Int64)"(i64 %v) local_unnamed_addr {
entry:
  %tmp.i = alloca [32 x i8], align 1
  call void @llvm.lifetime.start.p0(ptr nonnull %tmp.i)
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(32) %tmp.i, i8 0, i64 32, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp.i, i64 32, ptr nonnull @utf8str.18, i64 %v)
  %1 = call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %tmp.i)
  br label %while.cond.i

while.cond.i:                                     ; preds = %entry, %while.cond.i
  %newCap.0.i = phi i64 [ %multmp.i, %while.cond.i ], [ 16, %entry ]
  %ulttmp.i.not = icmp ugt i64 %newCap.0.i, %1
  %multmp.i = shl i64 %newCap.0.i, 1
  br i1 %ulttmp.i.not, label %ifcont18.i, label %while.cond.i

ifcont18.i:                                       ; preds = %while.cond.i
  %malloc = tail call ptr @malloc(i64 %newCap.0.i)
  %eqtmp20.i = icmp eq ptr %malloc, null
  br i1 %eqtmp20.i, label %sc.rhs.i, label %ifcont23.i

ifcont23.i:                                       ; preds = %ifcont18.i
  store i8 0, ptr %malloc, align 1
  call void @llvm.memcpy.p0.p0.i64(ptr nonnull align 1 %malloc, ptr nonnull readonly align 1 %tmp.i, i64 %1, i1 false)
  %index.ptr.i.i.i = getelementptr i8, ptr %malloc, i64 %1
  store i8 0, ptr %index.ptr.i.i.i, align 1
  br label %sc.rhs.i

sc.rhs.i:                                         ; preds = %ifcont23.i, %ifcont18.i
  call void @llvm.lifetime.end.p0(ptr nonnull %tmp.i)
  %eqtmp.i.i = icmp eq ptr %malloc, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.17, ptr %malloc
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %3 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i.i, ptr %2)
  %4 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i.i = tail call i32 @fputc(i32 10, ptr %4)
  br i1 %eqtmp.i.i, label %"Str.String.destructor(Str.String*).exit", label %then.i

then.i:                                           ; preds = %sc.rhs.i
  tail call void @free(ptr nonnull %malloc)
  br label %"Str.String.destructor(Str.String*).exit"

"Str.String.destructor(Str.String*).exit":        ; preds = %sc.rhs.i, %then.i
  ret void
}

define void @"Console.println(Double)"(double %v) local_unnamed_addr {
entry:
  %b = alloca [64 x i8], align 1
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(64) %b, i8 0, i64 64, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %b, i64 64, ptr nonnull @utf8str.4, double %v)
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %2 = call i32 @fputs(ptr nonnull readonly %b, ptr %1)
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i = tail call i32 @fputc(i32 10, ptr %3)
  ret void
}

define void @"Console.println(Bool)"(i1 %v) local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  br i1 %v, label %then, label %else

then:                                             ; preds = %entry
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.5, i64 4, i64 1, ptr %0)
  br label %ifcont

else:                                             ; preds = %entry
  %2 = tail call i64 @fwrite(ptr nonnull @utf8str.6, i64 5, i64 1, ptr %0)
  br label %ifcont

ifcont:                                           ; preds = %else, %then
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i1 = tail call i32 @fputc(i32 10, ptr %3)
  ret void
}

define void @"Console.println(Str.String*)"(ptr nofree readonly captures(none) %v) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %v, align 8
  %eqtmp.i.i = icmp eq ptr %0, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.17, ptr %0
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %2 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i.i, ptr %1)
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i.i = tail call i32 @fputc(i32 10, ptr %3)
  ret void
}

define void @"Console.print(Int64)"(i64 %v) local_unnamed_addr {
entry:
  %tmp.i = alloca [32 x i8], align 1
  call void @llvm.lifetime.start.p0(ptr nonnull %tmp.i)
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(32) %tmp.i, i8 0, i64 32, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp.i, i64 32, ptr nonnull @utf8str.18, i64 %v)
  %1 = call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %tmp.i)
  br label %while.cond.i

while.cond.i:                                     ; preds = %entry, %while.cond.i
  %newCap.0.i = phi i64 [ %multmp.i, %while.cond.i ], [ 16, %entry ]
  %ulttmp.i.not = icmp ugt i64 %newCap.0.i, %1
  %multmp.i = shl i64 %newCap.0.i, 1
  br i1 %ulttmp.i.not, label %ifcont18.i, label %while.cond.i

ifcont18.i:                                       ; preds = %while.cond.i
  %malloc = tail call ptr @malloc(i64 %newCap.0.i)
  %eqtmp20.i = icmp eq ptr %malloc, null
  br i1 %eqtmp20.i, label %sc.rhs.i, label %ifcont23.i

ifcont23.i:                                       ; preds = %ifcont18.i
  store i8 0, ptr %malloc, align 1
  call void @llvm.memcpy.p0.p0.i64(ptr nonnull align 1 %malloc, ptr nonnull readonly align 1 %tmp.i, i64 %1, i1 false)
  %index.ptr.i.i.i = getelementptr i8, ptr %malloc, i64 %1
  store i8 0, ptr %index.ptr.i.i.i, align 1
  br label %sc.rhs.i

sc.rhs.i:                                         ; preds = %ifcont23.i, %ifcont18.i
  call void @llvm.lifetime.end.p0(ptr nonnull %tmp.i)
  %eqtmp.i.i = icmp eq ptr %malloc, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.17, ptr %malloc
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %3 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i.i, ptr %2)
  br i1 %eqtmp.i.i, label %"Str.String.destructor(Str.String*).exit", label %then.i

then.i:                                           ; preds = %sc.rhs.i
  tail call void @free(ptr nonnull %malloc)
  br label %"Str.String.destructor(Str.String*).exit"

"Str.String.destructor(Str.String*).exit":        ; preds = %sc.rhs.i, %then.i
  ret void
}

define void @"Console.print(Double)"(double %v) local_unnamed_addr {
entry:
  %b = alloca [64 x i8], align 1
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(64) %b, i8 0, i64 64, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %b, i64 64, ptr nonnull @utf8str.4, double %v)
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %2 = call i32 @fputs(ptr nonnull readonly %b, ptr %1)
  ret void
}

define void @"Console.print(Bool)"(i1 %v) local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  br i1 %v, label %then, label %else

then:                                             ; preds = %entry
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.5, i64 4, i64 1, ptr %0)
  br label %ifcont

else:                                             ; preds = %entry
  %2 = tail call i64 @fwrite(ptr nonnull @utf8str.6, i64 5, i64 1, ptr %0)
  br label %ifcont

ifcont:                                           ; preds = %else, %then
  ret void
}

define void @"Console.print(Str.String*)"(ptr nofree readonly captures(none) %v) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %v, align 8
  %eqtmp.i.i = icmp eq ptr %0, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.17, ptr %0
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %2 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i.i, ptr %1)
  ret void
}

define void @"Console.print(Int32)"(i32 %v) local_unnamed_addr {
entry:
  %int.cast = sext i32 %v to i64
  tail call void @"Console.print(Int64)"(i64 %int.cast)
  ret void
}

define void @"Console.print(UInt32)"(i32 %v) local_unnamed_addr {
entry:
  %int.cast = zext i32 %v to i64
  tail call void @"Console.print(Int64)"(i64 %int.cast)
  ret void
}

define void @"Console.print(UInt64)"(i64 %v) local_unnamed_addr {
entry:
  tail call void @"Console.print(Int64)"(i64 %v)
  ret void
}

define void @"Console.print(Float)"(float %v) local_unnamed_addr {
entry:
  %b.i = alloca [64 x i8], align 1
  %fpext = fpext float %v to double
  call void @llvm.lifetime.start.p0(ptr nonnull %b.i)
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(64) %b.i, i8 0, i64 64, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %b.i, i64 64, ptr nonnull @utf8str.4, double %fpext)
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %2 = call i32 @fputs(ptr nonnull readonly %b.i, ptr %1)
  call void @llvm.lifetime.end.p0(ptr nonnull %b.i)
  ret void
}

define void @"Console.log(Int64)"(i64 %v) local_unnamed_addr {
entry:
  tail call void @"Console.println(Int64)"(i64 %v)
  ret void
}

define void @"Console.log(Double)"(double %v) local_unnamed_addr {
entry:
  %b.i = alloca [64 x i8], align 1
  call void @llvm.lifetime.start.p0(ptr nonnull %b.i)
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(64) %b.i, i8 0, i64 64, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %b.i, i64 64, ptr nonnull @utf8str.4, double %v)
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %2 = call i32 @fputs(ptr nonnull readonly %b.i, ptr %1)
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i.i = tail call i32 @fputc(i32 10, ptr %3)
  call void @llvm.lifetime.end.p0(ptr nonnull %b.i)
  ret void
}

define void @"Console.log(Bool)"(i1 %v) local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  br i1 %v, label %then.i, label %else.i

then.i:                                           ; preds = %entry
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.5, i64 4, i64 1, ptr %0)
  br label %"Console.println(Bool).exit"

else.i:                                           ; preds = %entry
  %2 = tail call i64 @fwrite(ptr nonnull @utf8str.6, i64 5, i64 1, ptr %0)
  br label %"Console.println(Bool).exit"

"Console.println(Bool).exit":                     ; preds = %then.i, %else.i
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i1.i = tail call i32 @fputc(i32 10, ptr %3)
  ret void
}

define void @"Console.log(Str.String*)"(ptr nofree readonly captures(none) %v) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %v, align 8
  %eqtmp.i.i.i = icmp eq ptr %0, null
  %spec.select.i.i.i = select i1 %eqtmp.i.i.i, ptr @utf8str.17, ptr %0
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %2 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i.i.i, ptr %1)
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i.i.i = tail call i32 @fputc(i32 10, ptr %3)
  ret void
}

define void @"Console.log(Char*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %1 = tail call i32 @fputs(ptr readonly %s, ptr %0)
  %2 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i = tail call i32 @fputc(i32 10, ptr %2)
  ret void
}

define void @"Console.log(Int32)"(i32 %v) local_unnamed_addr {
entry:
  %int.cast = sext i32 %v to i64
  tail call void @"Console.println(Int64)"(i64 %int.cast)
  ret void
}

define void @"Console.log(UInt32)"(i32 %v) local_unnamed_addr {
entry:
  %int.cast = zext i32 %v to i64
  tail call void @"Console.println(Int64)"(i64 %int.cast)
  ret void
}

define void @"Console.log(UInt64)"(i64 %v) local_unnamed_addr {
entry:
  tail call void @"Console.println(Int64)"(i64 %v)
  ret void
}

define void @"Console.log(Float)"(float %v) local_unnamed_addr {
entry:
  %b.i = alloca [64 x i8], align 1
  %fpext = fpext float %v to double
  call void @llvm.lifetime.start.p0(ptr nonnull %b.i)
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(64) %b.i, i8 0, i64 64, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %b.i, i64 64, ptr nonnull @utf8str.4, double %fpext)
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %2 = call i32 @fputs(ptr nonnull readonly %b.i, ptr %1)
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i.i = tail call i32 @fputc(i32 10, ptr %3)
  call void @llvm.lifetime.end.p0(ptr nonnull %b.i)
  ret void
}

define void @"Console.info(Char*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %Console.colorSet.val.i = load i1, ptr @Console.colorSet, align 1
  %Console.useColor.val.i = load i1, ptr @Console.useColor, align 1
  %not.Console.colorSet.val.i = xor i1 %Console.colorSet.val.i, true
  %common.ret.op.i = select i1 %not.Console.colorSet.val.i, i1 true, i1 %Console.useColor.val.i
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  br i1 %common.ret.op.i, label %then, label %else

then:                                             ; preds = %entry
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.7, i64 16, i64 1, ptr %0)
  br label %ifcont

else:                                             ; preds = %entry
  %2 = tail call i64 @fwrite(ptr nonnull @utf8str.8, i64 7, i64 1, ptr %0)
  br label %ifcont

ifcont:                                           ; preds = %else, %then
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %4 = tail call i32 @fputs(ptr readonly %s, ptr %3)
  %5 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc = tail call i32 @fputc(i32 10, ptr %5)
  ret void
}

define void @"Console.warn(Char*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %Console.colorSet.val.i = load i1, ptr @Console.colorSet, align 1
  %Console.useColor.val.i = load i1, ptr @Console.useColor, align 1
  %not.Console.colorSet.val.i = xor i1 %Console.colorSet.val.i, true
  %common.ret.op.i = select i1 %not.Console.colorSet.val.i, i1 true, i1 %Console.useColor.val.i
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %1 = tail call i32 @fflush(ptr %0)
  %2 = tail call ptr @__acrt_iob_func(i32 2)
  br i1 %common.ret.op.i, label %then, label %else

then:                                             ; preds = %entry
  %3 = tail call i64 @fwrite(ptr nonnull @utf8str.10, i64 16, i64 1, ptr %2)
  br label %ifcont

else:                                             ; preds = %entry
  %4 = tail call i64 @fwrite(ptr nonnull @utf8str.11, i64 7, i64 1, ptr %2)
  br label %ifcont

ifcont:                                           ; preds = %else, %then
  %5 = tail call ptr @__acrt_iob_func(i32 1)
  %6 = tail call i32 @fflush(ptr %5)
  %7 = tail call ptr @__acrt_iob_func(i32 2)
  %8 = tail call i32 @fputs(ptr readonly %s, ptr %7)
  %9 = tail call ptr @__acrt_iob_func(i32 1)
  %10 = tail call i32 @fflush(ptr %9)
  %11 = tail call ptr @__acrt_iob_func(i32 2)
  %fputc = tail call i32 @fputc(i32 10, ptr %11)
  ret void
}

define void @"Console.error(Char*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %Console.colorSet.val.i = load i1, ptr @Console.colorSet, align 1
  %Console.useColor.val.i = load i1, ptr @Console.useColor, align 1
  %not.Console.colorSet.val.i = xor i1 %Console.colorSet.val.i, true
  %common.ret.op.i = select i1 %not.Console.colorSet.val.i, i1 true, i1 %Console.useColor.val.i
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %1 = tail call i32 @fflush(ptr %0)
  %2 = tail call ptr @__acrt_iob_func(i32 2)
  br i1 %common.ret.op.i, label %then, label %else

then:                                             ; preds = %entry
  %3 = tail call i64 @fwrite(ptr nonnull @utf8str.13, i64 17, i64 1, ptr %2)
  br label %ifcont

else:                                             ; preds = %entry
  %4 = tail call i64 @fwrite(ptr nonnull @utf8str.14, i64 8, i64 1, ptr %2)
  br label %ifcont

ifcont:                                           ; preds = %else, %then
  %5 = tail call ptr @__acrt_iob_func(i32 1)
  %6 = tail call i32 @fflush(ptr %5)
  %7 = tail call ptr @__acrt_iob_func(i32 2)
  %8 = tail call i32 @fputs(ptr readonly %s, ptr %7)
  %9 = tail call ptr @__acrt_iob_func(i32 1)
  %10 = tail call i32 @fflush(ptr %9)
  %11 = tail call ptr @__acrt_iob_func(i32 2)
  %fputc = tail call i32 @fputc(i32 10, ptr %11)
  ret void
}

define void @"Console.printString(Str.String*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %s, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %2 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i, ptr %1)
  ret void
}

define void @"Console.printlnString(Str.String*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %s, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  %1 = tail call ptr @__acrt_iob_func(i32 1)
  %2 = tail call i32 @fputs(ptr nonnull readonly %spec.select.i, ptr %1)
  %3 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i = tail call i32 @fputc(i32 10, ptr %3)
  ret void
}

define void @"Console.infoString(Str.String*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %s, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  tail call void @"Console.info(Char*)"(ptr nonnull %spec.select.i)
  ret void
}

define void @"Console.warnString(Str.String*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %s, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  tail call void @"Console.warn(Char*)"(ptr nonnull %spec.select.i)
  ret void
}

define void @"Console.errorString(Str.String*)"(ptr nofree readonly captures(none) %s) local_unnamed_addr {
entry:
  %0 = load ptr, ptr %s, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  tail call void @"Console.error(Char*)"(ptr nonnull %spec.select.i)
  ret void
}

define void @"Console.flush()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %1 = tail call i32 @fflush(ptr %0)
  ret void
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
  %2 = tail call ptr @__acrt_iob_func(i32 0)
  %3 = tail call noundef i32 @fgetc(ptr %2)
  %lttmp40 = icmp sgt i32 %3, -1
  br i1 %lttmp40, label %else, label %common.ret

else:                                             ; preds = %"Str.String.clear(Str.String*).exit", %ifcont7
  %4 = phi i32 [ %12, %ifcont7 ], [ %3, %"Str.String.clear(Str.String*).exit" ]
  %eqtmp = icmp eq i32 %4, 10
  br i1 %eqtmp, label %ifcont12, label %else4

else4:                                            ; preds = %else
  %5 = load i64, ptr %0, align 8
  %addtmp.i = add i64 %5, 1
  %6 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %addtmp.i)
  br i1 %6, label %ifcont.i, label %ifcont7

ifcont.i:                                         ; preds = %else4
  %int.cast = trunc i32 %4 to i8
  %7 = load ptr, ptr %out, align 8
  %8 = load i64, ptr %0, align 8
  %index.ptr.i = getelementptr i8, ptr %7, i64 %8
  store i8 %int.cast, ptr %index.ptr.i, align 1
  %9 = load i64, ptr %0, align 8
  %addtmp1.i = add i64 %9, 1
  store i64 %addtmp1.i, ptr %0, align 8
  %10 = load ptr, ptr %out, align 8
  %index.ptr2.i = getelementptr i8, ptr %10, i64 %addtmp1.i
  store i8 0, ptr %index.ptr2.i, align 1
  br label %ifcont7

ifcont7:                                          ; preds = %ifcont.i, %else4
  %11 = tail call ptr @__acrt_iob_func(i32 0)
  %12 = tail call noundef i32 @fgetc(ptr %11)
  %lttmp = icmp slt i32 %12, 0
  br i1 %lttmp, label %ifcont12, label %else

common.ret:                                       ; preds = %"Str.String.clear(Str.String*).exit", %then.i27, %ifcont12, %sc.rhs
  %gotAny.1.ph36 = phi i1 [ true, %then.i27 ], [ true, %ifcont12 ], [ true, %sc.rhs ], [ false, %"Str.String.clear(Str.String*).exit" ]
  ret i1 %gotAny.1.ph36

ifcont12:                                         ; preds = %else, %ifcont7
  %13 = load i64, ptr %0, align 8
  %ugttmp.not = icmp eq i64 %13, 0
  br i1 %ugttmp.not, label %common.ret, label %sc.rhs

sc.rhs:                                           ; preds = %ifcont12
  %14 = load ptr, ptr %out, align 8
  %15 = getelementptr i8, ptr %14, i64 %13
  %index.ptr = getelementptr i8, ptr %15, i64 -1
  %load.index = load i8, ptr %index.ptr, align 1
  %eqtmp16 = icmp eq i8 %load.index, 13
  br i1 %eqtmp16, label %then.i27, label %common.ret

then.i27:                                         ; preds = %sc.rhs
  %subtmp21 = add i64 %13, -1
  store i64 %subtmp21, ptr %0, align 8
  %index.ptr.i28 = getelementptr i8, ptr %14, i64 %subtmp21
  store i8 0, ptr %index.ptr.i28, align 1
  br label %common.ret
}

define void @"Console.clear()"() local_unnamed_addr {
entry:
  %0 = tail call ptr @__acrt_iob_func(i32 1)
  %1 = tail call i64 @fwrite(ptr nonnull @utf8str.16, i64 7, i64 1, ptr %0)
  ret void
}

; Function Attrs: mustprogress nofree nounwind willreturn memory(write, argmem: readwrite, inaccessiblemem: readwrite, target_mem: none)
define ptr @"A.Arena.alloc(A.Arena*,UInt64)"(ptr nofree captures(none) %this, i64 %n) local_unnamed_addr #9 {
entry:
  %addtmp = add i64 %n, 15
  %udivtmp30 = and i64 %addtmp, -16
  %0 = load ptr, ptr %this, align 8
  %eqtmp = icmp eq ptr %0, null
  br i1 %eqtmp, label %then, label %sc.rhs

sc.rhs:                                           ; preds = %entry
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %2 = load i64, ptr %1, align 8
  %addtmp1 = add i64 %2, %udivtmp30
  %3 = getelementptr inbounds nuw i8, ptr %this, i64 16
  %4 = load i64, ptr %3, align 8
  %ugttmp = icmp ugt i64 %addtmp1, %4
  br i1 %ugttmp, label %then, label %ifcont17

then:                                             ; preds = %entry, %sc.rhs
  %addtmp3 = add i64 %udivtmp30, 16
  %spec.select = tail call i64 @llvm.umax.i64(i64 %addtmp3, i64 65536)
  %5 = tail call ptr @malloc(i64 %spec.select)
  %eqtmp10 = icmp eq ptr %5, null
  br i1 %eqtmp10, label %common.ret, label %ifcont13

common.ret:                                       ; preds = %then, %ifcont17
  %common.ret.op = phi ptr [ %inttoptr, %ifcont17 ], [ null, %then ]
  ret ptr %common.ret.op

ifcont13:                                         ; preds = %then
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
  tail call void @llvm.memset.p0.i64(ptr align 1 %inttoptr, i8 0, i64 %udivtmp30, i1 false)
  br label %common.ret
}

; Function Attrs: mustprogress nofree nounwind willreturn memory(write, argmem: readwrite, inaccessiblemem: readwrite, target_mem: none)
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
  br i1 %ugttmp.i, label %then.i, label %"A.Arena.alloc(A.Arena*,UInt64).exit"

then.i:                                           ; preds = %sc.rhs.i, %entry
  %5 = tail call dereferenceable_or_null(65536) ptr @malloc(i64 65536)
  %eqtmp10.i = icmp eq ptr %5, null
  br i1 %eqtmp10.i, label %common.ret, label %ifcont13.i

ifcont13.i:                                       ; preds = %then.i
  %ptrtoint.i = ptrtoint ptr %0 to i64
  store i64 %ptrtoint.i, ptr %5, align 8
  store ptr %5, ptr %this, align 8
  %6 = getelementptr inbounds nuw i8, ptr %this, i64 16
  store i64 65536, ptr %6, align 8
  br label %"A.Arena.alloc(A.Arena*,UInt64).exit"

"A.Arena.alloc(A.Arena*,UInt64).exit":            ; preds = %sc.rhs.i, %ifcont13.i
  %addtmp21.pre-phi.i = phi i64 [ 48, %ifcont13.i ], [ %addtmp1.i, %sc.rhs.i ]
  %7 = phi i64 [ 16, %ifcont13.i ], [ %2, %sc.rhs.i ]
  %8 = phi ptr [ %5, %ifcont13.i ], [ %0, %sc.rhs.i ]
  %ptrtoint18.i = ptrtoint ptr %8 to i64
  %9 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %addtmp19.i = add i64 %7, %ptrtoint18.i
  %inttoptr.i = inttoptr i64 %addtmp19.i to ptr
  store i64 %addtmp21.pre-phi.i, ptr %9, align 8
  %10 = getelementptr inbounds nuw i8, ptr %inttoptr.i, i64 16
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(16) %10, i8 0, i64 16, i1 false)
  %ptrtoint = ptrtoint ptr %obj to i64
  store i64 %ptrtoint, ptr %inttoptr.i, align 8
  %index.ptr2 = getelementptr i8, ptr %inttoptr.i, i64 8
  %ptrtoint3 = ptrtoint ptr %fn to i64
  store i64 %ptrtoint3, ptr %index.ptr2, align 8
  %index.ptr5 = getelementptr i8, ptr %inttoptr.i, i64 16
  %11 = getelementptr inbounds nuw i8, ptr %this, i64 24
  %12 = load ptr, ptr %11, align 8
  %ptrtoint6 = ptrtoint ptr %12 to i64
  store i64 %ptrtoint6, ptr %index.ptr5, align 8
  store ptr %inttoptr.i, ptr %11, align 8
  br label %common.ret

common.ret:                                       ; preds = %then.i, %"A.Arena.alloc(A.Arena*,UInt64).exit"
  ret void
}

define void @"A.Arena.destroy(A.Arena*)"(ptr nofree captures(none) %this) local_unnamed_addr {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 24
  %1 = load ptr, ptr %0, align 8
  %netmp.not21 = icmp eq ptr %1, null
  br i1 %netmp.not21, label %while.end, label %while.body

while.body:                                       ; preds = %entry, %while.body
  %d.022 = phi ptr [ %inttoptr9, %while.body ], [ %1, %entry ]
  %index.ptr = getelementptr i8, ptr %d.022, i64 8
  %load.index = load i64, ptr %index.ptr, align 8
  %inttoptr = inttoptr i64 %load.index to ptr
  %load.index4 = load i64, ptr %d.022, align 8
  %inttoptr5 = inttoptr i64 %load.index4 to ptr
  tail call void %inttoptr(ptr %inttoptr5), !inline_history !4
  %index.ptr7 = getelementptr i8, ptr %d.022, i64 16
  %load.index8 = load i64, ptr %index.ptr7, align 8
  %inttoptr9 = inttoptr i64 %load.index8 to ptr
  %netmp.not = icmp eq i64 %load.index8, 0
  br i1 %netmp.not, label %while.end, label %while.body

while.end:                                        ; preds = %while.body, %entry
  store ptr null, ptr %0, align 8
  %2 = load ptr, ptr %this, align 8
  %netmp11.not23 = icmp eq ptr %2, null
  br i1 %netmp11.not23, label %while.end20, label %while.body13

while.body13:                                     ; preds = %while.end, %while.body13
  %b.024 = phi ptr [ %inttoptr18, %while.body13 ], [ %2, %while.end ]
  %load.index17 = load i64, ptr %b.024, align 8
  %inttoptr18 = inttoptr i64 %load.index17 to ptr
  tail call void @free(ptr nonnull %b.024)
  %netmp11.not = icmp eq i64 %load.index17, 0
  br i1 %netmp11.not, label %while.end20, label %while.body13

while.end20:                                      ; preds = %while.body13, %while.end
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %this, i8 0, i64 24, i1 false)
  ret void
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
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %this, i8 0, i64 24, i1 false)
  %3 = load ptr, ptr %2, align 8
  store ptr %3, ptr %1, align 8
  %4 = load ptr, ptr %o, align 8
  %netmp.not = icmp eq ptr %4, null
  br i1 %netmp.not, label %ifcont, label %then

then:                                             ; preds = %entry
  %5 = getelementptr inbounds nuw i8, ptr %o, i64 8
  %6 = load i64, ptr %5, align 8
  %7 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %this, i64 %6)
  br i1 %7, label %ifcont.i, label %ifcont

ifcont.i:                                         ; preds = %then
  %8 = load ptr, ptr %this, align 8
  %9 = load i64, ptr %0, align 8
  %ref.index.i = getelementptr i8, ptr %8, i64 %9
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %4, i64 %6, i1 false)
  %10 = load i64, ptr %0, align 8
  %addtmp3.i = add i64 %10, %6
  store i64 %addtmp3.i, ptr %0, align 8
  %11 = load ptr, ptr %this, align 8
  %index.ptr.i = getelementptr i8, ptr %11, i64 %addtmp3.i
  store i8 0, ptr %index.ptr.i, align 1
  br label %ifcont

ifcont:                                           ; preds = %ifcont.i, %then, %entry
  ret void
}

; Function Attrs: mustprogress nounwind willreturn memory(readwrite, target_mem: none)
define void @"Str.String.destructor(Str.String*)"(ptr nofree captures(none) initializes((8, 24)) %this) local_unnamed_addr #12 {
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
  br label %"Str.String.free(Str.String*).exit"

"Str.String.free(Str.String*).exit":              ; preds = %entry, %sc.rhs.i, %then.i
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %this, i8 0, i64 24, i1 false)
  ret void
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nofree captures(none) %this, i64 %n) local_unnamed_addr #13 {
entry:
  %addtmp = add i64 %n, 1
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 16
  %1 = load i64, ptr %0, align 8
  %uletmp.not = icmp ugt i64 %addtmp, %1
  br i1 %uletmp.not, label %ifcont, label %common.ret

common.ret:                                       ; preds = %then.i, %"A.Arena.alloc(A.Arena*,UInt64).exit", %ifcont18, %entry, %ifcont23
  %common.ret.op = phi i1 [ true, %ifcont23 ], [ true, %entry ], [ false, %ifcont18 ], [ false, %"A.Arena.alloc(A.Arena*,UInt64).exit" ], [ false, %then.i ]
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
  br i1 %netmp.not, label %ifcont18, label %then8

then8:                                            ; preds = %while.end
  %addtmp.i = add i64 %newCap.0, 15
  %udivtmp30.i = and i64 %addtmp.i, -16
  %4 = load ptr, ptr %3, align 8
  %eqtmp.i = icmp eq ptr %4, null
  br i1 %eqtmp.i, label %then.i, label %sc.rhs.i

sc.rhs.i:                                         ; preds = %then8
  %5 = getelementptr inbounds nuw i8, ptr %3, i64 8
  %6 = load i64, ptr %5, align 8
  %addtmp1.i = add i64 %6, %udivtmp30.i
  %7 = getelementptr inbounds nuw i8, ptr %3, i64 16
  %8 = load i64, ptr %7, align 8
  %ugttmp.i = icmp ugt i64 %addtmp1.i, %8
  br i1 %ugttmp.i, label %then.i, label %"A.Arena.alloc(A.Arena*,UInt64).exit"

then.i:                                           ; preds = %sc.rhs.i, %then8
  %addtmp3.i = add i64 %udivtmp30.i, 16
  %spec.select.i = tail call i64 @llvm.umax.i64(i64 %addtmp3.i, i64 65536)
  %9 = tail call ptr @malloc(i64 %spec.select.i)
  %eqtmp10.i = icmp eq ptr %9, null
  br i1 %eqtmp10.i, label %common.ret, label %ifcont13.i

ifcont13.i:                                       ; preds = %then.i
  %ptrtoint.i = ptrtoint ptr %4 to i64
  store i64 %ptrtoint.i, ptr %9, align 8
  store ptr %9, ptr %3, align 8
  %10 = getelementptr inbounds nuw i8, ptr %3, i64 16
  store i64 %spec.select.i, ptr %10, align 8
  br label %"A.Arena.alloc(A.Arena*,UInt64).exit"

"A.Arena.alloc(A.Arena*,UInt64).exit":            ; preds = %sc.rhs.i, %ifcont13.i
  %addtmp21.pre-phi.i = phi i64 [ %addtmp3.i, %ifcont13.i ], [ %addtmp1.i, %sc.rhs.i ]
  %11 = phi i64 [ 16, %ifcont13.i ], [ %6, %sc.rhs.i ]
  %12 = phi ptr [ %9, %ifcont13.i ], [ %4, %sc.rhs.i ]
  %ptrtoint18.i = ptrtoint ptr %12 to i64
  %13 = getelementptr inbounds nuw i8, ptr %3, i64 8
  %addtmp19.i = add i64 %11, %ptrtoint18.i
  %inttoptr.i = inttoptr i64 %addtmp19.i to ptr
  store i64 %addtmp21.pre-phi.i, ptr %13, align 8
  tail call void @llvm.memset.p0.i64(ptr align 1 %inttoptr.i, i8 0, i64 %udivtmp30.i, i1 false)
  %netmp10.not = icmp eq i64 %addtmp19.i, 0
  br i1 %netmp10.not, label %common.ret, label %sc.rhs

sc.rhs:                                           ; preds = %"A.Arena.alloc(A.Arena*,UInt64).exit"
  %14 = load ptr, ptr %this, align 8
  %netmp11.not = icmp eq ptr %14, null
  br i1 %netmp11.not, label %ifcont23, label %then13

then13:                                           ; preds = %sc.rhs
  %15 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %16 = load i64, ptr %15, align 8
  %addtmp15 = add i64 %16, 1
  tail call void @llvm.memcpy.p0.p0.i64(ptr nonnull align 1 %inttoptr.i, ptr nonnull align 1 %14, i64 %addtmp15, i1 false)
  br label %ifcont23

ifcont18:                                         ; preds = %while.end
  %17 = load ptr, ptr %this, align 8
  %18 = tail call ptr @realloc(ptr %17, i64 %newCap.0)
  %eqtmp20 = icmp eq ptr %18, null
  br i1 %eqtmp20, label %common.ret, label %ifcont23

ifcont23:                                         ; preds = %sc.rhs, %then13, %ifcont18
  %p.041 = phi ptr [ %18, %ifcont18 ], [ %inttoptr.i, %then13 ], [ %inttoptr.i, %sc.rhs ]
  store ptr %p.041, ptr %this, align 8
  store i64 %newCap.0, ptr %0, align 8
  %19 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %20 = load i64, ptr %19, align 8
  %index.ptr = getelementptr i8, ptr %p.041, i64 %20
  store i8 0, ptr %index.ptr, align 1
  br label %common.ret
}

; Function Attrs: mustprogress nounwind willreturn memory(readwrite, target_mem: none)
define void @"Str.String.free(Str.String*)"(ptr nofree captures(none) initializes((8, 24)) %this) local_unnamed_addr #12 {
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
  br label %ifcont

ifcont:                                           ; preds = %entry, %then, %sc.rhs
  tail call void @llvm.memset.p0.i64(ptr noundef nonnull align 8 dereferenceable(24) %this, i8 0, i64 24, i1 false)
  ret void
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

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.operator==(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %other) local_unnamed_addr #16 {
entry:
  %0 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  %1 = tail call i32 @strcmp(ptr noundef nonnull dereferenceable(1) %spec.select.i, ptr noundef nonnull dereferenceable(1) %other)
  %eqtmp = icmp eq i32 %1, 0
  ret i1 %eqtmp
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none)
define i8 @"Str.String.operator[](Str.String*,UInt64)"(ptr nofree readonly captures(none) %this, i64 %i) local_unnamed_addr #16 {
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
  %0 = tail call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %src)
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %2 = load i64, ptr %1, align 8
  %addtmp.i.i = add i64 %2, %0
  %3 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp.i.i)
  br i1 %3, label %ifcont.i.i, label %"Str.String.append(Str.String*,Char*).exit"

ifcont.i.i:                                       ; preds = %entry
  %4 = load ptr, ptr %this, align 8
  %5 = load i64, ptr %1, align 8
  %ref.index.i.i = getelementptr i8, ptr %4, i64 %5
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i, ptr nonnull readonly align 1 %src, i64 %0, i1 false)
  %6 = load i64, ptr %1, align 8
  %addtmp3.i.i = add i64 %6, %0
  store i64 %addtmp3.i.i, ptr %1, align 8
  %7 = load ptr, ptr %this, align 8
  %index.ptr.i.i = getelementptr i8, ptr %7, i64 %addtmp3.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  br label %"Str.String.append(Str.String*,Char*).exit"

"Str.String.append(Str.String*,Char*).exit":      ; preds = %entry, %ifcont.i.i
  ret void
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
  %.pre = load i64, ptr %0, align 8
  br label %"Str.String.clear(Str.String*).exit"

"Str.String.clear(Str.String*).exit":             ; preds = %entry, %then.i
  %2 = phi i64 [ 0, %entry ], [ %.pre, %then.i ]
  %3 = tail call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %src)
  %addtmp.i.i = add i64 %2, %3
  %4 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %this, i64 %addtmp.i.i)
  br i1 %4, label %ifcont.i.i, label %"Str.String.append(Str.String*,Char*).exit"

ifcont.i.i:                                       ; preds = %"Str.String.clear(Str.String*).exit"
  %5 = load ptr, ptr %this, align 8
  %6 = load i64, ptr %0, align 8
  %ref.index.i.i = getelementptr i8, ptr %5, i64 %6
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i, ptr nonnull readonly align 1 %src, i64 %3, i1 false)
  %7 = load i64, ptr %0, align 8
  %addtmp3.i.i = add i64 %7, %3
  store i64 %addtmp3.i.i, ptr %0, align 8
  %8 = load ptr, ptr %this, align 8
  %index.ptr.i.i = getelementptr i8, ptr %8, i64 %addtmp3.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  br label %"Str.String.append(Str.String*,Char*).exit"

"Str.String.append(Str.String*,Char*).exit":      ; preds = %"Str.String.clear(Str.String*).exit", %ifcont.i.i
  ret i1 %4
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.appendN(Str.String*,Char*,UInt64)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %src, i64 %n) local_unnamed_addr #13 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %addtmp = add i64 %1, %n
  %2 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp)
  br i1 %2, label %ifcont, label %common.ret

common.ret:                                       ; preds = %entry, %ifcont
  ret i1 %2

ifcont:                                           ; preds = %entry
  %3 = load ptr, ptr %this, align 8
  %4 = load i64, ptr %0, align 8
  %ref.index = getelementptr i8, ptr %3, i64 %4
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index, ptr align 1 %src, i64 %n, i1 false)
  %5 = load i64, ptr %0, align 8
  %addtmp3 = add i64 %5, %n
  store i64 %addtmp3, ptr %0, align 8
  %6 = load ptr, ptr %this, align 8
  %index.ptr = getelementptr i8, ptr %6, i64 %addtmp3
  store i8 0, ptr %index.ptr, align 1
  br label %common.ret
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.append(Str.String*,Char*)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %src) local_unnamed_addr #13 {
entry:
  %0 = tail call i64 @strlen(ptr noundef nonnull dereferenceable(1) %src)
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %2 = load i64, ptr %1, align 8
  %addtmp.i = add i64 %2, %0
  %3 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp.i)
  br i1 %3, label %ifcont.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit"

ifcont.i:                                         ; preds = %entry
  %4 = load ptr, ptr %this, align 8
  %5 = load i64, ptr %1, align 8
  %ref.index.i = getelementptr i8, ptr %4, i64 %5
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %src, i64 %0, i1 false)
  %6 = load i64, ptr %1, align 8
  %addtmp3.i = add i64 %6, %0
  store i64 %addtmp3.i, ptr %1, align 8
  %7 = load ptr, ptr %this, align 8
  %index.ptr.i = getelementptr i8, ptr %7, i64 %addtmp3.i
  store i8 0, ptr %index.ptr.i, align 1
  br label %"Str.String.appendN(Str.String*,Char*,UInt64).exit"

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %entry, %ifcont.i
  ret i1 %3
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.appendString(Str.String*,Str.String*)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %other) local_unnamed_addr #13 {
entry:
  %0 = load ptr, ptr %other, align 8
  %1 = getelementptr inbounds nuw i8, ptr %other, i64 8
  %2 = load i64, ptr %1, align 8
  %3 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %4 = load i64, ptr %3, align 8
  %addtmp.i = add i64 %4, %2
  %5 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp.i)
  br i1 %5, label %ifcont.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit"

ifcont.i:                                         ; preds = %entry
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  %6 = load ptr, ptr %this, align 8
  %7 = load i64, ptr %3, align 8
  %ref.index.i = getelementptr i8, ptr %6, i64 %7
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %spec.select.i, i64 %2, i1 false)
  %8 = load i64, ptr %3, align 8
  %addtmp3.i = add i64 %8, %2
  store i64 %addtmp3.i, ptr %3, align 8
  %9 = load ptr, ptr %this, align 8
  %index.ptr.i = getelementptr i8, ptr %9, i64 %addtmp3.i
  store i8 0, ptr %index.ptr.i, align 1
  br label %"Str.String.appendN(Str.String*,Char*,UInt64).exit"

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %entry, %ifcont.i
  ret i1 %5
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.appendChar(Str.String*,Char)"(ptr nofree captures(none) %this, i8 %c) local_unnamed_addr #13 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %addtmp = add i64 %1, 1
  %2 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp)
  br i1 %2, label %ifcont, label %common.ret

common.ret:                                       ; preds = %entry, %ifcont
  ret i1 %2

ifcont:                                           ; preds = %entry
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
define noundef i1 @"Str.String.appendInt(Str.String*,Int64)"(ptr nofree captures(none) %this, i64 %v) local_unnamed_addr #17 {
entry:
  %tmp = alloca [32 x i8], align 1
  call void @llvm.memset.p0.i64(ptr noundef nonnull align 1 dereferenceable(32) %tmp, i8 0, i64 32, i1 false)
  %0 = call i32 (ptr, i64, ptr, ...) @snprintf(ptr nonnull dereferenceable(1) %tmp, i64 32, ptr nonnull @utf8str.18, i64 %v)
  %1 = call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %tmp)
  %2 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %3 = load i64, ptr %2, align 8
  %addtmp.i.i = add i64 %3, %1
  %4 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr %this, i64 %addtmp.i.i)
  br i1 %4, label %ifcont.i.i, label %"Str.String.append(Str.String*,Char*).exit"

ifcont.i.i:                                       ; preds = %entry
  %5 = load ptr, ptr %this, align 8
  %6 = load i64, ptr %2, align 8
  %ref.index.i.i = getelementptr i8, ptr %5, i64 %6
  call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i, ptr nonnull readonly align 1 %tmp, i64 %1, i1 false)
  %7 = load i64, ptr %2, align 8
  %addtmp3.i.i = add i64 %7, %1
  store i64 %addtmp3.i.i, ptr %2, align 8
  %8 = load ptr, ptr %this, align 8
  %index.ptr.i.i = getelementptr i8, ptr %8, i64 %addtmp3.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  br label %"Str.String.append(Str.String*,Char*).exit"

"Str.String.append(Str.String*,Char*).exit":      ; preds = %entry, %ifcont.i.i
  ret i1 %4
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
  %.pre = load i64, ptr %0, align 8
  br label %"Str.String.clear(Str.String*).exit"

"Str.String.clear(Str.String*).exit":             ; preds = %entry, %then.i
  %2 = phi i64 [ 0, %entry ], [ %.pre, %then.i ]
  %3 = load ptr, ptr %this, align 8
  %4 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %5 = load i64, ptr %4, align 8
  %addtmp.i = add i64 %2, %5
  %6 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %addtmp.i)
  br i1 %6, label %ifcont.i, label %"Str.String.appendN(Str.String*,Char*,UInt64).exit"

ifcont.i:                                         ; preds = %"Str.String.clear(Str.String*).exit"
  %eqtmp.i = icmp eq ptr %3, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %3
  %7 = load ptr, ptr %out, align 8
  %8 = load i64, ptr %0, align 8
  %ref.index.i = getelementptr i8, ptr %7, i64 %8
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %spec.select.i, i64 %5, i1 false)
  %9 = load i64, ptr %0, align 8
  %addtmp3.i = add i64 %9, %5
  store i64 %addtmp3.i, ptr %0, align 8
  %10 = load ptr, ptr %out, align 8
  %index.ptr.i = getelementptr i8, ptr %10, i64 %addtmp3.i
  store i8 0, ptr %index.ptr.i, align 1
  br label %"Str.String.appendN(Str.String*,Char*,UInt64).exit"

"Str.String.appendN(Str.String*,Char*,UInt64).exit": ; preds = %"Str.String.clear(Str.String*).exit", %ifcont.i
  ret i1 %6
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.equals(Str.String*,Str.String*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %other) local_unnamed_addr #16 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %2 = getelementptr inbounds nuw i8, ptr %other, i64 8
  %3 = load i64, ptr %2, align 8
  %netmp.not = icmp eq i64 %1, %3
  br i1 %netmp.not, label %ifcont, label %common.ret

common.ret:                                       ; preds = %entry, %ifcont
  %common.ret.op = phi i1 [ %eqtmp, %ifcont ], [ false, %entry ]
  ret i1 %common.ret.op

ifcont:                                           ; preds = %entry
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %4, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %4
  %5 = load ptr, ptr %other, align 8
  %eqtmp.i1 = icmp eq ptr %5, null
  %spec.select.i2 = select i1 %eqtmp.i1, ptr @utf8str.17, ptr %5
  %6 = tail call i32 @memcmp(ptr nonnull %spec.select.i, ptr nonnull %spec.select.i2, i64 %1)
  %eqtmp = icmp eq i32 %6, 0
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.equalsC(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %s) local_unnamed_addr #16 {
entry:
  %0 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  %1 = tail call i32 @strcmp(ptr noundef nonnull dereferenceable(1) %spec.select.i, ptr noundef nonnull dereferenceable(1) %s)
  %eqtmp = icmp eq i32 %1, 0
  ret i1 %eqtmp
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.startsWith(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %prefix) local_unnamed_addr #16 {
entry:
  %0 = tail call i64 @strlen(ptr noundef nonnull dereferenceable(1) %prefix)
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %2 = load i64, ptr %1, align 8
  %ugttmp = icmp ugt i64 %0, %2
  br i1 %ugttmp, label %common.ret, label %ifcont

common.ret:                                       ; preds = %entry, %ifcont
  %common.ret.op = phi i1 [ %eqtmp, %ifcont ], [ false, %entry ]
  ret i1 %common.ret.op

ifcont:                                           ; preds = %entry
  %3 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %3, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %3
  %4 = tail call i32 @memcmp(ptr nonnull %spec.select.i, ptr nonnull %prefix, i64 %0)
  %eqtmp = icmp eq i32 %4, 0
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.endsWith(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %suffix) local_unnamed_addr #16 {
entry:
  %0 = tail call i64 @strlen(ptr noundef nonnull dereferenceable(1) %suffix)
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %2 = load i64, ptr %1, align 8
  %ugttmp = icmp ugt i64 %0, %2
  br i1 %ugttmp, label %common.ret, label %ifcont

common.ret:                                       ; preds = %entry, %ifcont
  %common.ret.op = phi i1 [ %eqtmp, %ifcont ], [ false, %entry ]
  ret i1 %common.ret.op

ifcont:                                           ; preds = %entry
  %3 = load ptr, ptr %this, align 8
  %subtmp = sub nuw i64 %2, %0
  %ref.index = getelementptr i8, ptr %3, i64 %subtmp
  %4 = tail call i32 @memcmp(ptr %ref.index, ptr nonnull %suffix, i64 %0)
  %eqtmp = icmp eq i32 %4, 0
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none)
define i64 @"Str.String.indexOf(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %needle) local_unnamed_addr #16 {
entry:
  %0 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %0, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %0
  %1 = tail call ptr @strstr(ptr noundef nonnull dereferenceable(1) %spec.select.i, ptr noundef nonnull dereferenceable(1) %needle)
  %eqtmp = icmp eq ptr %1, null
  %ptrtoint = ptrtoint ptr %1 to i64
  %ptrtoint2 = ptrtoint ptr %spec.select.i to i64
  %subtmp = sub i64 %ptrtoint, %ptrtoint2
  %common.ret.op = select i1 %eqtmp, i64 -1, i64 %subtmp
  ret i64 %common.ret.op
}

; Function Attrs: mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none)
define i1 @"Str.String.contains(Str.String*,Char*)"(ptr nofree readonly captures(none) %this, ptr nofree readonly captures(none) %needle) local_unnamed_addr #16 {
entry:
  %0 = load ptr, ptr %this, align 8
  %eqtmp.i.i = icmp eq ptr %0, null
  %spec.select.i.i = select i1 %eqtmp.i.i, ptr @utf8str.17, ptr %0
  %1 = tail call ptr @strstr(ptr noundef nonnull dereferenceable(1) %spec.select.i.i, ptr noundef nonnull readonly dereferenceable(1) %needle)
  %eqtmp.i = icmp ne ptr %1, null
  %ptrtoint.i = ptrtoint ptr %1 to i64
  %ptrtoint2.i = ptrtoint ptr %spec.select.i.i to i64
  %subtmp.i = sub i64 %ptrtoint.i, %ptrtoint2.i
  %getmp1 = icmp sgt i64 %subtmp.i, -1
  %getmp = select i1 %eqtmp.i, i1 %getmp1, i1 false
  ret i1 %getmp
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.substring(Str.String*,UInt64,UInt64,Str.String*)"(ptr nofree readonly captures(none) %this, i64 %start, i64 %count, ptr nofree captures(none) %out) local_unnamed_addr #13 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ugttmp = icmp ugt i64 %start, %1
  br i1 %ugttmp, label %common.ret, label %ifcont

common.ret:                                       ; preds = %ifcont.i, %"Str.String.clear(Str.String*).exit", %entry
  %common.ret.op = phi i1 [ false, %entry ], [ false, %"Str.String.clear(Str.String*).exit" ], [ true, %ifcont.i ]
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
  %.pre = load i64, ptr %2, align 8
  br label %"Str.String.clear(Str.String*).exit"

"Str.String.clear(Str.String*).exit":             ; preds = %ifcont, %then.i
  %4 = phi i64 [ 0, %ifcont ], [ %.pre, %then.i ]
  %5 = load ptr, ptr %this, align 8
  %addtmp.i = add i64 %4, %spec.select
  %6 = tail call i1 @"Str.String.reserve(Str.String*,UInt64)"(ptr nonnull %out, i64 %addtmp.i)
  br i1 %6, label %ifcont.i, label %common.ret

ifcont.i:                                         ; preds = %"Str.String.clear(Str.String*).exit"
  %ref.index = getelementptr i8, ptr %5, i64 %start
  %7 = load ptr, ptr %out, align 8
  %8 = load i64, ptr %2, align 8
  %ref.index.i = getelementptr i8, ptr %7, i64 %8
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr readonly align 1 %ref.index, i64 %spec.select, i1 false)
  %9 = load i64, ptr %2, align 8
  %addtmp3.i = add i64 %9, %spec.select
  store i64 %addtmp3.i, ptr %2, align 8
  %10 = load ptr, ptr %out, align 8
  %index.ptr.i = getelementptr i8, ptr %10, i64 %addtmp3.i
  store i8 0, ptr %index.ptr.i, align 1
  br label %common.ret
}

; Function Attrs: mustprogress nofree norecurse nounwind willreturn
define noundef i1 @"Str.String.parseInt(Str.String*,Int64*)"(ptr nofree readonly captures(none) %this, ptr nofree writeonly captures(none) %out) local_unnamed_addr #18 {
entry:
  %end = alloca ptr, align 8
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %eqtmp = icmp eq i64 %1, 0
  br i1 %eqtmp, label %common.ret, label %ifcont

common.ret:                                       ; preds = %ifcont4, %ifcont, %entry, %ifcont7
  %common.ret.op = phi i1 [ true, %ifcont7 ], [ false, %entry ], [ false, %ifcont ], [ false, %ifcont4 ]
  ret i1 %common.ret.op

ifcont:                                           ; preds = %entry
  store ptr null, ptr %end, align 8
  %2 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %2, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %2
  %3 = call i64 @strtoll(ptr nonnull %spec.select.i, ptr nonnull %end, i32 10)
  %end.val = load ptr, ptr %end, align 8
  %4 = load ptr, ptr %this, align 8
  %eqtmp.i8 = icmp eq ptr %4, null
  %spec.select.i9 = select i1 %eqtmp.i8, ptr @utf8str.17, ptr %4
  %eqtmp1 = icmp eq ptr %end.val, %spec.select.i9
  br i1 %eqtmp1, label %common.ret, label %ifcont4

ifcont4:                                          ; preds = %ifcont
  %load.deref = load i8, ptr %end.val, align 1
  %netmp.not = icmp eq i8 %load.deref, 0
  br i1 %netmp.not, label %ifcont7, label %common.ret

ifcont7:                                          ; preds = %ifcont4
  store i64 %3, ptr %out, align 8
  br label %common.ret
}

; Function Attrs: nofree norecurse nosync nounwind memory(readwrite, inaccessiblemem: none, target_mem: none)
define void @"Str.String.trim(Str.String*)"(ptr nofree captures(none) %this) local_unnamed_addr #19 {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ulttmp55.not = icmp eq i64 %1, 0
  %.pre64.pre.pre = load ptr, ptr %this, align 8
  br i1 %ulttmp55.not, label %ifcont, label %sc.rhs

sc.rhs:                                           ; preds = %entry, %while.body
  %start.056 = phi i64 [ %addtmp, %while.body ], [ 0, %entry ]
  %index.ptr = getelementptr i8, ptr %.pre64.pre.pre, i64 %start.056
  %load.index = load i8, ptr %index.ptr, align 1
  switch i8 %load.index, label %while.end [
    i8 32, label %while.body
    i8 13, label %while.body
    i8 10, label %while.body
    i8 9, label %while.body
  ]

while.body:                                       ; preds = %sc.rhs, %sc.rhs, %sc.rhs, %sc.rhs
  %addtmp = add nuw i64 %start.056, 1
  %exitcond.not = icmp eq i64 %addtmp, %1
  br i1 %exitcond.not, label %ifcont, label %sc.rhs

while.end:                                        ; preds = %sc.rhs
  %ugttmp60 = icmp ugt i64 %1, %start.056
  br i1 %ugttmp60, label %sc.rhs6, label %while.end18

sc.rhs6:                                          ; preds = %while.end, %while.body15
  %end.061 = phi i64 [ %subtmp17, %while.body15 ], [ %1, %while.end ]
  %2 = getelementptr i8, ptr %.pre64.pre.pre, i64 %end.061
  %index.ptr9 = getelementptr i8, ptr %2, i64 -1
  %load.index10 = load i8, ptr %index.ptr9, align 1
  switch i8 %load.index10, label %while.end18 [
    i8 32, label %while.body15
    i8 13, label %while.body15
    i8 10, label %while.body15
    i8 9, label %while.body15
  ]

while.body15:                                     ; preds = %sc.rhs6, %sc.rhs6, %sc.rhs6, %sc.rhs6
  %subtmp17 = add i64 %end.061, -1
  %ugttmp = icmp ugt i64 %subtmp17, %start.056
  br i1 %ugttmp, label %sc.rhs6, label %ifcont

while.end18:                                      ; preds = %sc.rhs6, %while.end
  %end.0.lcssa = phi i64 [ %1, %while.end ], [ %end.061, %sc.rhs6 ]
  %subtmp21 = sub i64 %end.0.lcssa, %start.056
  %ugttmp23 = icmp ne i64 %start.056, 0
  %ugttmp27 = icmp ne i64 %end.0.lcssa, %start.056
  %landtmp29 = and i1 %ugttmp23, %ugttmp27
  br i1 %landtmp29, label %then, label %then33

then:                                             ; preds = %while.end18
  %ref.index = getelementptr i8, ptr %.pre64.pre.pre, i64 %start.056
  tail call void @llvm.memmove.p0.p0.i64(ptr nonnull align 1 %.pre64.pre.pre, ptr align 1 %ref.index, i64 %subtmp21, i1 false)
  %.pre = load ptr, ptr %this, align 8
  br label %ifcont

ifcont:                                           ; preds = %while.body, %while.body15, %entry, %then
  %subtmp2175 = phi i64 [ %subtmp21, %then ], [ 0, %entry ], [ 0, %while.body15 ], [ 0, %while.body ]
  %3 = phi ptr [ %.pre, %then ], [ %.pre64.pre.pre, %entry ], [ %.pre64.pre.pre, %while.body15 ], [ %.pre64.pre.pre, %while.body ]
  %netmp.not = icmp eq ptr %3, null
  br i1 %netmp.not, label %ifcont37, label %then33

then33:                                           ; preds = %while.end18, %ifcont
  %4 = phi ptr [ %3, %ifcont ], [ %.pre64.pre.pre, %while.end18 ]
  %subtmp217585 = phi i64 [ %subtmp2175, %ifcont ], [ %subtmp21, %while.end18 ]
  store i64 %subtmp217585, ptr %0, align 8
  %index.ptr36 = getelementptr i8, ptr %4, i64 %subtmp217585
  store i8 0, ptr %index.ptr36, align 1
  br label %ifcont37

ifcont37:                                         ; preds = %then33, %ifcont
  ret void
}

define void @"Str.String.toUpper(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ulttmp9.not = icmp eq i64 %1, 0
  br i1 %ulttmp9.not, label %for.end, label %for.body

for.body:                                         ; preds = %entry, %for.body
  %i.010 = phi i64 [ %incdec, %for.body ], [ 0, %entry ]
  %2 = load ptr, ptr %this, align 8
  %index.ptr = getelementptr i8, ptr %2, i64 %i.010
  %load.index = load i8, ptr %index.ptr, align 1
  %int.cast = sext i8 %load.index to i32
  %3 = tail call i32 @toupper(i32 %int.cast)
  %int.cast4 = trunc i32 %3 to i8
  store i8 %int.cast4, ptr %index.ptr, align 1
  %incdec = add nuw i64 %i.010, 1
  %4 = load i64, ptr %0, align 8
  %ulttmp = icmp ult i64 %incdec, %4
  br i1 %ulttmp, label %for.body, label %for.end

for.end:                                          ; preds = %for.body, %entry
  ret void
}

define void @"Str.String.toLower(Str.String*)"(ptr nofree readonly captures(none) %this) local_unnamed_addr {
entry:
  %0 = getelementptr inbounds nuw i8, ptr %this, i64 8
  %1 = load i64, ptr %0, align 8
  %ulttmp9.not = icmp eq i64 %1, 0
  br i1 %ulttmp9.not, label %for.end, label %for.body

for.body:                                         ; preds = %entry, %for.body
  %i.010 = phi i64 [ %incdec, %for.body ], [ 0, %entry ]
  %2 = load ptr, ptr %this, align 8
  %index.ptr = getelementptr i8, ptr %2, i64 %i.010
  %load.index = load i8, ptr %index.ptr, align 1
  %int.cast = sext i8 %load.index to i32
  %3 = tail call i32 @tolower(i32 %int.cast)
  %int.cast4 = trunc i32 %3 to i8
  store i8 %int.cast4, ptr %index.ptr, align 1
  %incdec = add nuw i64 %i.010, 1
  %4 = load i64, ptr %0, align 8
  %ulttmp = icmp ult i64 %incdec, %4
  br i1 %ulttmp, label %for.body, label %for.end

for.end:                                          ; preds = %for.body, %entry
  ret void
}

; Function Attrs: nounwind memory(readwrite, target_mem: none)
define noundef i1 @"Str.String.replace(Str.String*,Char*,Char*)"(ptr nofree captures(none) %this, ptr nofree readonly captures(none) %find, ptr nofree readonly captures(none) %with) local_unnamed_addr #13 {
entry:
  %0 = tail call i64 @strlen(ptr noundef nonnull dereferenceable(1) %find)
  %eqtmp = icmp eq i64 %0, 0
  br i1 %eqtmp, label %common.ret, label %ifcont

common.ret:                                       ; preds = %then.i.i128, %"A.Arena.alloc(A.Arena*,UInt64).exit.i115", %"A.Arena.alloc(A.Arena*,UInt64).exit.i74", %then.i.i87, %then.i.i53, %"A.Arena.alloc(A.Arena*,UInt64).exit.i", %ifcont31, %then.i.i, %then21, %entry
  %common.ret.op = phi i1 [ false, %then.i.i ], [ false, %entry ], [ false, %then21 ], [ true, %ifcont31 ], [ false, %"A.Arena.alloc(A.Arena*,UInt64).exit.i" ], [ false, %then.i.i53 ], [ false, %then.i.i87 ], [ false, %"A.Arena.alloc(A.Arena*,UInt64).exit.i74" ], [ false, %"A.Arena.alloc(A.Arena*,UInt64).exit.i115" ], [ false, %then.i.i128 ]
  ret i1 %common.ret.op

ifcont:                                           ; preds = %entry
  %1 = getelementptr inbounds nuw i8, ptr %this, i64 24
  %2 = load ptr, ptr %1, align 8
  %3 = load ptr, ptr %this, align 8
  %eqtmp.i = icmp eq ptr %3, null
  %spec.select.i = select i1 %eqtmp.i, ptr @utf8str.17, ptr %3
  %netmp.not.i66 = icmp eq ptr %2, null
  %4 = getelementptr inbounds nuw i8, ptr %2, i64 8
  %5 = getelementptr inbounds nuw i8, ptr %2, i64 16
  %6 = tail call ptr @strstr(ptr noundef nonnull dereferenceable(1) %spec.select.i, ptr noundef nonnull dereferenceable(1) %find)
  %eqtmp2.not291 = icmp eq ptr %6, null
  br i1 %eqtmp2.not291, label %then4, label %else

then4:                                            ; preds = %ifcont16, %ifcont
  %cur.0216.lcssa = phi ptr [ %spec.select.i, %ifcont ], [ %ref.index, %ifcont16 ]
  %result.sroa.43.0215.lcssa = phi i64 [ 0, %ifcont ], [ %result.sroa.43.5, %ifcont16 ]
  %result.sroa.22.0214.lcssa = phi i64 [ 0, %ifcont ], [ %addtmp.i.i35, %ifcont16 ]
  %result.sroa.0.0213.lcssa = phi ptr [ null, %ifcont ], [ %result.sroa.0.5, %ifcont16 ]
  %7 = tail call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %cur.0216.lcssa)
  %addtmp.i.i = add i64 %7, %result.sroa.22.0214.lcssa
  %addtmp.i46 = add i64 %addtmp.i.i, 1
  %uletmp.not.i = icmp ugt i64 %addtmp.i46, %result.sroa.43.0215.lcssa
  br i1 %uletmp.not.i, label %ifcont.i47, label %while.end

ifcont.i47:                                       ; preds = %then4
  %eqtmp.i48 = icmp eq i64 %result.sroa.43.0215.lcssa, 0
  %spec.store.select.i = select i1 %eqtmp.i48, i64 16, i64 %result.sroa.43.0215.lcssa
  br label %while.cond.i

while.cond.i:                                     ; preds = %while.cond.i, %ifcont.i47
  %newCap.0.i = phi i64 [ %spec.store.select.i, %ifcont.i47 ], [ %multmp.i, %while.cond.i ]
  %ulttmp.i = icmp ult i64 %newCap.0.i, %addtmp.i46
  %multmp.i = shl i64 %newCap.0.i, 1
  br i1 %ulttmp.i, label %while.cond.i, label %while.end.i

while.end.i:                                      ; preds = %while.cond.i
  br i1 %netmp.not.i66, label %ifcont18.i, label %then8.i

then8.i:                                          ; preds = %while.end.i
  %addtmp.i.i49 = add i64 %newCap.0.i, 15
  %udivtmp30.i.i = and i64 %addtmp.i.i49, -16
  %8 = load ptr, ptr %2, align 8
  %eqtmp.i.i50 = icmp eq ptr %8, null
  br i1 %eqtmp.i.i50, label %then.i.i53, label %sc.rhs.i.i51

sc.rhs.i.i51:                                     ; preds = %then8.i
  %9 = load i64, ptr %4, align 8
  %addtmp1.i.i = add i64 %9, %udivtmp30.i.i
  %10 = load i64, ptr %5, align 8
  %ugttmp.i.i = icmp ugt i64 %addtmp1.i.i, %10
  br i1 %ugttmp.i.i, label %then.i.i53, label %"A.Arena.alloc(A.Arena*,UInt64).exit.i"

then.i.i53:                                       ; preds = %sc.rhs.i.i51, %then8.i
  %addtmp3.i.i54 = add i64 %udivtmp30.i.i, 16
  %spec.select.i.i = tail call i64 @llvm.umax.i64(i64 %addtmp3.i.i54, i64 65536)
  %11 = tail call ptr @malloc(i64 %spec.select.i.i)
  %eqtmp10.i.i = icmp eq ptr %11, null
  br i1 %eqtmp10.i.i, label %common.ret, label %ifcont13.i.i

ifcont13.i.i:                                     ; preds = %then.i.i53
  %ptrtoint.i.i = ptrtoint ptr %8 to i64
  store i64 %ptrtoint.i.i, ptr %11, align 8
  store ptr %11, ptr %2, align 8
  store i64 %spec.select.i.i, ptr %5, align 8
  br label %"A.Arena.alloc(A.Arena*,UInt64).exit.i"

"A.Arena.alloc(A.Arena*,UInt64).exit.i":          ; preds = %ifcont13.i.i, %sc.rhs.i.i51
  %addtmp21.pre-phi.i.i = phi i64 [ %addtmp3.i.i54, %ifcont13.i.i ], [ %addtmp1.i.i, %sc.rhs.i.i51 ]
  %12 = phi i64 [ 16, %ifcont13.i.i ], [ %9, %sc.rhs.i.i51 ]
  %13 = phi ptr [ %11, %ifcont13.i.i ], [ %8, %sc.rhs.i.i51 ]
  %ptrtoint18.i.i = ptrtoint ptr %13 to i64
  %addtmp19.i.i = add i64 %12, %ptrtoint18.i.i
  %inttoptr.i.i = inttoptr i64 %addtmp19.i.i to ptr
  store i64 %addtmp21.pre-phi.i.i, ptr %4, align 8
  tail call void @llvm.memset.p0.i64(ptr align 1 %inttoptr.i.i, i8 0, i64 %udivtmp30.i.i, i1 false)
  %netmp10.not.i = icmp eq i64 %addtmp19.i.i, 0
  br i1 %netmp10.not.i, label %common.ret, label %sc.rhs.i

sc.rhs.i:                                         ; preds = %"A.Arena.alloc(A.Arena*,UInt64).exit.i"
  %netmp11.not.i = icmp eq ptr %result.sroa.0.0213.lcssa, null
  br i1 %netmp11.not.i, label %ifcont23.i, label %then13.i

then13.i:                                         ; preds = %sc.rhs.i
  %addtmp15.i = add i64 %result.sroa.22.0214.lcssa, 1
  tail call void @llvm.memcpy.p0.p0.i64(ptr nonnull align 1 %inttoptr.i.i, ptr nonnull align 1 %result.sroa.0.0213.lcssa, i64 %addtmp15.i, i1 false)
  br label %ifcont23.i

ifcont18.i:                                       ; preds = %while.end.i
  %14 = tail call ptr @realloc(ptr %result.sroa.0.0213.lcssa, i64 %newCap.0.i)
  %eqtmp20.i = icmp eq ptr %14, null
  br i1 %eqtmp20.i, label %then21, label %ifcont23.i

ifcont23.i:                                       ; preds = %ifcont18.i, %then13.i, %sc.rhs.i
  %p.041.i = phi ptr [ %14, %ifcont18.i ], [ %inttoptr.i.i, %then13.i ], [ %inttoptr.i.i, %sc.rhs.i ]
  %index.ptr.i52 = getelementptr i8, ptr %p.041.i, i64 %result.sroa.22.0214.lcssa
  store i8 0, ptr %index.ptr.i52, align 1
  br label %while.end

else:                                             ; preds = %ifcont, %ifcont16
  %15 = phi ptr [ %31, %ifcont16 ], [ %6, %ifcont ]
  %result.sroa.0.0213295 = phi ptr [ %result.sroa.0.5, %ifcont16 ], [ null, %ifcont ]
  %result.sroa.22.0214294 = phi i64 [ %addtmp.i.i35, %ifcont16 ], [ 0, %ifcont ]
  %result.sroa.43.0215293 = phi i64 [ %result.sroa.43.5, %ifcont16 ], [ 0, %ifcont ]
  %cur.0216292 = phi ptr [ %ref.index, %ifcont16 ], [ %spec.select.i, %ifcont ]
  %ptrtoint = ptrtoint ptr %15 to i64
  %ptrtoint9 = ptrtoint ptr %cur.0216292 to i64
  %subtmp = sub i64 %ptrtoint, %ptrtoint9
  %addtmp.i = add i64 %subtmp, %result.sroa.22.0214294
  %addtmp.i55 = add i64 %addtmp.i, 1
  %uletmp.not.i56 = icmp ugt i64 %addtmp.i55, %result.sroa.43.0215293
  br i1 %uletmp.not.i56, label %ifcont.i58, label %then12

ifcont.i58:                                       ; preds = %else
  %eqtmp.i59 = icmp eq i64 %result.sroa.43.0215293, 0
  %spec.store.select.i60 = select i1 %eqtmp.i59, i64 16, i64 %result.sroa.43.0215293
  br label %while.cond.i61

while.cond.i61:                                   ; preds = %while.cond.i61, %ifcont.i58
  %newCap.0.i62 = phi i64 [ %spec.store.select.i60, %ifcont.i58 ], [ %multmp.i64, %while.cond.i61 ]
  %ulttmp.i63 = icmp ult i64 %newCap.0.i62, %addtmp.i55
  %multmp.i64 = shl i64 %newCap.0.i62, 1
  br i1 %ulttmp.i63, label %while.cond.i61, label %while.end.i65

while.end.i65:                                    ; preds = %while.cond.i61
  br i1 %netmp.not.i66, label %ifcont18.i93, label %then8.i67

then8.i67:                                        ; preds = %while.end.i65
  %addtmp.i.i68 = add i64 %newCap.0.i62, 15
  %udivtmp30.i.i69 = and i64 %addtmp.i.i68, -16
  %16 = load ptr, ptr %2, align 8
  %eqtmp.i.i70 = icmp eq ptr %16, null
  br i1 %eqtmp.i.i70, label %then.i.i87, label %sc.rhs.i.i71

sc.rhs.i.i71:                                     ; preds = %then8.i67
  %17 = load i64, ptr %4, align 8
  %addtmp1.i.i72 = add i64 %17, %udivtmp30.i.i69
  %18 = load i64, ptr %5, align 8
  %ugttmp.i.i73 = icmp ugt i64 %addtmp1.i.i72, %18
  br i1 %ugttmp.i.i73, label %then.i.i87, label %"A.Arena.alloc(A.Arena*,UInt64).exit.i74"

then.i.i87:                                       ; preds = %sc.rhs.i.i71, %then8.i67
  %addtmp3.i.i88 = add i64 %udivtmp30.i.i69, 16
  %spec.select.i.i89 = tail call i64 @llvm.umax.i64(i64 %addtmp3.i.i88, i64 65536)
  %19 = tail call ptr @malloc(i64 %spec.select.i.i89)
  %eqtmp10.i.i90 = icmp eq ptr %19, null
  br i1 %eqtmp10.i.i90, label %common.ret, label %ifcont13.i.i91

ifcont13.i.i91:                                   ; preds = %then.i.i87
  %ptrtoint.i.i92 = ptrtoint ptr %16 to i64
  store i64 %ptrtoint.i.i92, ptr %19, align 8
  store ptr %19, ptr %2, align 8
  store i64 %spec.select.i.i89, ptr %5, align 8
  br label %"A.Arena.alloc(A.Arena*,UInt64).exit.i74"

"A.Arena.alloc(A.Arena*,UInt64).exit.i74":        ; preds = %ifcont13.i.i91, %sc.rhs.i.i71
  %addtmp21.pre-phi.i.i75 = phi i64 [ %addtmp3.i.i88, %ifcont13.i.i91 ], [ %addtmp1.i.i72, %sc.rhs.i.i71 ]
  %20 = phi i64 [ 16, %ifcont13.i.i91 ], [ %17, %sc.rhs.i.i71 ]
  %21 = phi ptr [ %19, %ifcont13.i.i91 ], [ %16, %sc.rhs.i.i71 ]
  %ptrtoint18.i.i76 = ptrtoint ptr %21 to i64
  %addtmp19.i.i77 = add i64 %20, %ptrtoint18.i.i76
  %inttoptr.i.i78 = inttoptr i64 %addtmp19.i.i77 to ptr
  store i64 %addtmp21.pre-phi.i.i75, ptr %4, align 8
  tail call void @llvm.memset.p0.i64(ptr align 1 %inttoptr.i.i78, i8 0, i64 %udivtmp30.i.i69, i1 false)
  %netmp10.not.i79 = icmp eq i64 %addtmp19.i.i77, 0
  br i1 %netmp10.not.i79, label %common.ret, label %sc.rhs.i80

sc.rhs.i80:                                       ; preds = %"A.Arena.alloc(A.Arena*,UInt64).exit.i74"
  %netmp11.not.i81 = icmp eq ptr %result.sroa.0.0213295, null
  br i1 %netmp11.not.i81, label %ifcont23.i84, label %then13.i82

then13.i82:                                       ; preds = %sc.rhs.i80
  %addtmp15.i83 = add i64 %result.sroa.22.0214294, 1
  tail call void @llvm.memcpy.p0.p0.i64(ptr nonnull align 1 %inttoptr.i.i78, ptr nonnull align 1 %result.sroa.0.0213295, i64 %addtmp15.i83, i1 false)
  br label %ifcont23.i84

ifcont18.i93:                                     ; preds = %while.end.i65
  %22 = tail call ptr @realloc(ptr %result.sroa.0.0213295, i64 %newCap.0.i62)
  %eqtmp20.i94 = icmp eq ptr %22, null
  br i1 %eqtmp20.i94, label %then21, label %ifcont23.i84

ifcont23.i84:                                     ; preds = %ifcont18.i93, %then13.i82, %sc.rhs.i80
  %p.041.i85 = phi ptr [ %22, %ifcont18.i93 ], [ %inttoptr.i.i78, %then13.i82 ], [ %inttoptr.i.i78, %sc.rhs.i80 ]
  %index.ptr.i86 = getelementptr i8, ptr %p.041.i85, i64 %result.sroa.22.0214294
  store i8 0, ptr %index.ptr.i86, align 1
  br label %then12

then12:                                           ; preds = %else, %ifcont23.i84
  %result.sroa.0.4 = phi ptr [ %result.sroa.0.0213295, %else ], [ %p.041.i85, %ifcont23.i84 ]
  %result.sroa.43.4 = phi i64 [ %result.sroa.43.0215293, %else ], [ %newCap.0.i62, %ifcont23.i84 ]
  %ref.index.i = getelementptr i8, ptr %result.sroa.0.4, i64 %result.sroa.22.0214294
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i, ptr nonnull readonly align 1 %cur.0216292, i64 %subtmp, i1 false)
  %index.ptr.i = getelementptr i8, ptr %result.sroa.0.4, i64 %addtmp.i
  store i8 0, ptr %index.ptr.i, align 1
  %23 = tail call i64 @strlen(ptr noundef nonnull readonly dereferenceable(1) %with)
  %addtmp.i.i35 = add i64 %23, %addtmp.i
  %addtmp.i96 = add i64 %addtmp.i.i35, 1
  %uletmp.not.i97 = icmp ugt i64 %addtmp.i96, %result.sroa.43.4
  br i1 %uletmp.not.i97, label %ifcont.i99, label %ifcont16

ifcont.i99:                                       ; preds = %then12
  %eqtmp.i100 = icmp eq i64 %result.sroa.43.4, 0
  %spec.store.select.i101 = select i1 %eqtmp.i100, i64 16, i64 %result.sroa.43.4
  br label %while.cond.i102

while.cond.i102:                                  ; preds = %while.cond.i102, %ifcont.i99
  %newCap.0.i103 = phi i64 [ %spec.store.select.i101, %ifcont.i99 ], [ %multmp.i105, %while.cond.i102 ]
  %ulttmp.i104 = icmp ult i64 %newCap.0.i103, %addtmp.i96
  %multmp.i105 = shl i64 %newCap.0.i103, 1
  br i1 %ulttmp.i104, label %while.cond.i102, label %while.end.i106

while.end.i106:                                   ; preds = %while.cond.i102
  br i1 %netmp.not.i66, label %ifcont18.i134, label %then8.i108

then8.i108:                                       ; preds = %while.end.i106
  %addtmp.i.i109 = add i64 %newCap.0.i103, 15
  %udivtmp30.i.i110 = and i64 %addtmp.i.i109, -16
  %24 = load ptr, ptr %2, align 8
  %eqtmp.i.i111 = icmp eq ptr %24, null
  br i1 %eqtmp.i.i111, label %then.i.i128, label %sc.rhs.i.i112

sc.rhs.i.i112:                                    ; preds = %then8.i108
  %25 = load i64, ptr %4, align 8
  %addtmp1.i.i113 = add i64 %25, %udivtmp30.i.i110
  %26 = load i64, ptr %5, align 8
  %ugttmp.i.i114 = icmp ugt i64 %addtmp1.i.i113, %26
  br i1 %ugttmp.i.i114, label %then.i.i128, label %"A.Arena.alloc(A.Arena*,UInt64).exit.i115"

then.i.i128:                                      ; preds = %sc.rhs.i.i112, %then8.i108
  %addtmp3.i.i129 = add i64 %udivtmp30.i.i110, 16
  %spec.select.i.i130 = tail call i64 @llvm.umax.i64(i64 %addtmp3.i.i129, i64 65536)
  %27 = tail call ptr @malloc(i64 %spec.select.i.i130)
  %eqtmp10.i.i131 = icmp eq ptr %27, null
  br i1 %eqtmp10.i.i131, label %common.ret, label %ifcont13.i.i132

ifcont13.i.i132:                                  ; preds = %then.i.i128
  %ptrtoint.i.i133 = ptrtoint ptr %24 to i64
  store i64 %ptrtoint.i.i133, ptr %27, align 8
  store ptr %27, ptr %2, align 8
  store i64 %spec.select.i.i130, ptr %5, align 8
  br label %"A.Arena.alloc(A.Arena*,UInt64).exit.i115"

"A.Arena.alloc(A.Arena*,UInt64).exit.i115":       ; preds = %ifcont13.i.i132, %sc.rhs.i.i112
  %addtmp21.pre-phi.i.i116 = phi i64 [ %addtmp3.i.i129, %ifcont13.i.i132 ], [ %addtmp1.i.i113, %sc.rhs.i.i112 ]
  %28 = phi i64 [ 16, %ifcont13.i.i132 ], [ %25, %sc.rhs.i.i112 ]
  %29 = phi ptr [ %27, %ifcont13.i.i132 ], [ %24, %sc.rhs.i.i112 ]
  %ptrtoint18.i.i117 = ptrtoint ptr %29 to i64
  %addtmp19.i.i118 = add i64 %28, %ptrtoint18.i.i117
  %inttoptr.i.i119 = inttoptr i64 %addtmp19.i.i118 to ptr
  store i64 %addtmp21.pre-phi.i.i116, ptr %4, align 8
  tail call void @llvm.memset.p0.i64(ptr align 1 %inttoptr.i.i119, i8 0, i64 %udivtmp30.i.i110, i1 false)
  %netmp10.not.i120 = icmp eq i64 %addtmp19.i.i118, 0
  br i1 %netmp10.not.i120, label %common.ret, label %then13.i123

then13.i123:                                      ; preds = %"A.Arena.alloc(A.Arena*,UInt64).exit.i115"
  tail call void @llvm.memcpy.p0.p0.i64(ptr nonnull align 1 %inttoptr.i.i119, ptr nonnull align 1 %result.sroa.0.4, i64 %addtmp.i55, i1 false)
  br label %ifcont23.i125

ifcont18.i134:                                    ; preds = %while.end.i106
  %30 = tail call ptr @realloc(ptr nonnull %result.sroa.0.4, i64 %newCap.0.i103)
  %eqtmp20.i135 = icmp eq ptr %30, null
  br i1 %eqtmp20.i135, label %then21, label %ifcont23.i125

ifcont23.i125:                                    ; preds = %ifcont18.i134, %then13.i123
  %p.041.i126 = phi ptr [ %30, %ifcont18.i134 ], [ %inttoptr.i.i119, %then13.i123 ]
  %index.ptr.i127 = getelementptr i8, ptr %p.041.i126, i64 %addtmp.i
  store i8 0, ptr %index.ptr.i127, align 1
  br label %ifcont16

ifcont16:                                         ; preds = %then12, %ifcont23.i125
  %result.sroa.0.5 = phi ptr [ %result.sroa.0.4, %then12 ], [ %p.041.i126, %ifcont23.i125 ]
  %result.sroa.43.5 = phi i64 [ %result.sroa.43.4, %then12 ], [ %newCap.0.i103, %ifcont23.i125 ]
  %ref.index.i.i37 = getelementptr i8, ptr %result.sroa.0.5, i64 %addtmp.i
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i37, ptr nonnull readonly align 1 %with, i64 %23, i1 false)
  %index.ptr.i.i39 = getelementptr i8, ptr %result.sroa.0.5, i64 %addtmp.i.i35
  store i8 0, ptr %index.ptr.i.i39, align 1
  %ref.index = getelementptr i8, ptr %15, i64 %0
  %31 = tail call ptr @strstr(ptr noundef nonnull dereferenceable(1) %ref.index, ptr noundef nonnull dereferenceable(1) %find)
  %eqtmp2.not = icmp eq ptr %31, null
  br i1 %eqtmp2.not, label %then4, label %else

while.end:                                        ; preds = %then4, %ifcont23.i
  %result.sroa.0.3 = phi ptr [ %result.sroa.0.0213.lcssa, %then4 ], [ %p.041.i, %ifcont23.i ]
  %result.sroa.43.3 = phi i64 [ %result.sroa.43.0215.lcssa, %then4 ], [ %newCap.0.i, %ifcont23.i ]
  %ref.index.i.i = getelementptr i8, ptr %result.sroa.0.3, i64 %result.sroa.22.0214.lcssa
  tail call void @llvm.memcpy.p0.p0.i64(ptr align 1 %ref.index.i.i, ptr nonnull readonly align 1 %cur.0216.lcssa, i64 %7, i1 false)
  %index.ptr.i.i = getelementptr i8, ptr %result.sroa.0.3, i64 %addtmp.i.i
  store i8 0, ptr %index.ptr.i.i, align 1
  %32 = load ptr, ptr %1, align 8
  %eqtmp23 = icmp eq ptr %32, null
  br i1 %eqtmp23, label %sc.rhs25, label %ifcont31

then21:                                           ; preds = %ifcont18.i93, %ifcont18.i134, %ifcont18.i
  %result.sroa.0.2237261 = phi ptr [ %result.sroa.0.0213.lcssa, %ifcont18.i ], [ %result.sroa.0.0213295, %ifcont18.i93 ], [ %result.sroa.0.4, %ifcont18.i134 ]
  %netmp.not.i.i = icmp eq ptr %result.sroa.0.2237261, null
  br i1 %netmp.not.i.i, label %common.ret, label %then.i.i

then.i.i:                                         ; preds = %then21
  tail call void @free(ptr nonnull %result.sroa.0.2237261)
  br label %common.ret

sc.rhs25:                                         ; preds = %while.end
  %33 = load ptr, ptr %this, align 8
  %netmp.not = icmp eq ptr %33, null
  br i1 %netmp.not, label %ifcont31, label %then30

then30:                                           ; preds = %sc.rhs25
  tail call void @free(ptr nonnull %33)
  br label %ifcont31

ifcont31:                                         ; preds = %while.end, %then30, %sc.rhs25
  store ptr %result.sroa.0.3, ptr %this, align 8
  %34 = getelementptr inbounds nuw i8, ptr %this, i64 8
  store i64 %addtmp.i.i, ptr %34, align 8
  %35 = getelementptr inbounds nuw i8, ptr %this, i64 16
  store i64 %result.sroa.43.3, ptr %35, align 8
  br label %common.ret
}

define void @"check(Char*,Int64,Int64)"(ptr %name, i64 %got, i64 %want) local_unnamed_addr {
entry:
  %eqtmp = icmp eq i64 %got, %want
  %0 = icmp eq ptr %name, null
  %interp.idx = load i32, ptr @__interp_idx, align 4
  %1 = add i32 %interp.idx, 1
  store i32 %1, ptr @__interp_idx, align 4
  %interp.slot = shl i32 %interp.idx, 9
  %2 = and i32 %interp.slot, 3584
  %3 = zext nneg i32 %2 to i64
  %interp.buf = getelementptr i8, ptr @__interp_buf, i64 %3
  br i1 %eqtmp, label %then, label %else

then:                                             ; preds = %entry
  %4 = select i1 %0, ptr @.interp.null.20, ptr %name
  %interp.len = tail call i32 (ptr, i64, ptr, ...) @os_snprintf(ptr %interp.buf, i64 512, ptr nonnull @.interp.fmt.19, ptr nonnull %4)
  br label %ifcont

else:                                             ; preds = %entry
  %5 = select i1 %0, ptr @.interp.null.20, ptr %name
  %interp.len7 = tail call i32 (ptr, i64, ptr, ...) @os_snprintf(ptr %interp.buf, i64 512, ptr nonnull @.interp.fmt.21, ptr nonnull %5, i64 %got, i64 %want)
  br label %ifcont

ifcont:                                           ; preds = %else, %then
  %6 = tail call ptr @__acrt_iob_func(i32 1)
  %7 = tail call i32 @fputs(ptr readonly %interp.buf, ptr %6)
  %8 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i10 = tail call i32 @fputc(i32 10, ptr %8)
  ret void
}

declare i32 @os_snprintf(ptr, i64, ptr, ...) local_unnamed_addr

define noundef i32 @main() local_unnamed_addr {
entry:
  %0 = tail call i32 @_setmode(i32 0, i32 32768)
  %1 = tail call i32 @_setmode(i32 1, i32 32768)
  %2 = tail call i32 @_setmode(i32 2, i32 32768)
  store i1 true, ptr @GC, align 1
  %interp.idx.i = load i32, ptr @__interp_idx, align 4
  %3 = add i32 %interp.idx.i, 1
  store i32 %3, ptr @__interp_idx, align 4
  %interp.slot.i = shl i32 %interp.idx.i, 9
  %4 = and i32 %interp.slot.i, 3584
  %5 = zext nneg i32 %4 to i64
  %interp.buf.i = getelementptr i8, ptr @__interp_buf, i64 %5
  %interp.len.i = tail call i32 (ptr, i64, ptr, ...) @os_snprintf(ptr %interp.buf.i, i64 512, ptr nonnull @.interp.fmt, i64 260)
  %6 = tail call ptr @__acrt_iob_func(i32 1)
  %7 = tail call i32 @fputs(ptr readonly %interp.buf.i, ptr %6)
  %8 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i.i = tail call i32 @fputc(i32 10, ptr %8)
  %GC.val.b = load i1, ptr @GC, align 1
  %9 = select i1 %GC.val.b, i64 260, i64 0
  %interp.idx = load i32, ptr @__interp_idx, align 4
  %10 = add i32 %interp.idx, 1
  store i32 %10, ptr @__interp_idx, align 4
  %interp.slot = shl i32 %interp.idx, 9
  %11 = and i32 %interp.slot, 3584
  %12 = zext nneg i32 %11 to i64
  %interp.buf = getelementptr i8, ptr @__interp_buf, i64 %12
  %interp.len = tail call i32 (ptr, i64, ptr, ...) @os_snprintf(ptr %interp.buf, i64 512, ptr nonnull @.interp.fmt.22, i64 %9)
  %13 = tail call ptr @__acrt_iob_func(i32 1)
  %14 = tail call i32 @fputs(ptr readonly %interp.buf, ptr %13)
  %15 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i = tail call i32 @fputc(i32 10, ptr %15)
  ret i32 0
}

declare i32 @_setmode(i32, i32) local_unnamed_addr

define noundef i32 @main.23() local_unnamed_addr {
entry:
  %0 = tail call i32 @_setmode(i32 0, i32 32768)
  %1 = tail call i32 @_setmode(i32 1, i32 32768)
  %2 = tail call i32 @_setmode(i32 2, i32 32768)
  store i1 true, ptr @GC, align 1
  %interp.idx.i = load i32, ptr @__interp_idx, align 4
  %3 = add i32 %interp.idx.i, 1
  store i32 %3, ptr @__interp_idx, align 4
  %interp.slot.i = shl i32 %interp.idx.i, 9
  %4 = and i32 %interp.slot.i, 3584
  %5 = zext nneg i32 %4 to i64
  %interp.buf.i = getelementptr i8, ptr @__interp_buf, i64 %5
  %interp.len.i = tail call i32 (ptr, i64, ptr, ...) @os_snprintf(ptr %interp.buf.i, i64 512, ptr nonnull @.interp.fmt, i64 260)
  %6 = tail call ptr @__acrt_iob_func(i32 1)
  %7 = tail call i32 @fputs(ptr readonly %interp.buf.i, ptr %6)
  %8 = tail call ptr @__acrt_iob_func(i32 1)
  %fputc.i.i = tail call i32 @fputc(i32 10, ptr %8)
  ret i32 0
}

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: write)
declare void @llvm.memset.p0.i64(ptr writeonly captures(none), i8, i64, i1 immarg) #20

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.memcpy.p0.p0.i64(ptr noalias writeonly captures(none), ptr noalias readonly captures(none), i64, i1 immarg) #21

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.memmove.p0.p0.i64(ptr writeonly captures(none), ptr readonly captures(none), i64, i1 immarg) #21

; Function Attrs: nofree nounwind
declare noundef i64 @fwrite(ptr noundef readonly captures(none), i64 noundef, i64 noundef, ptr noundef captures(none)) local_unnamed_addr #5

; Function Attrs: nofree nounwind
declare noundef i32 @fputc(i32 noundef, ptr noundef captures(none)) local_unnamed_addr #5

; Function Attrs: nocallback nocreateundeforpoison nofree nosync nounwind speculatable willreturn memory(none)
declare i64 @llvm.umax.i64(i64, i64) #22

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.start.p0(ptr captures(none)) #21

; Function Attrs: nocallback nofree nosync nounwind willreturn memory(argmem: readwrite)
declare void @llvm.lifetime.end.p0(ptr captures(none)) #21

attributes #0 = { mustprogress nofree nounwind willreturn allockind("alloc,uninitialized") allocsize(0) memory(inaccessiblemem: readwrite, errnomem: write) "alloc-family"="malloc" }
attributes #1 = { mustprogress nounwind willreturn allockind("free") memory(argmem: readwrite, inaccessiblemem: readwrite) "alloc-family"="malloc" }
attributes #2 = { mustprogress nounwind willreturn allockind("realloc") allocsize(1) memory(argmem: readwrite, inaccessiblemem: readwrite, errnomem: write) "alloc-family"="malloc" }
attributes #3 = { mustprogress nocallback nofree nosync nounwind willreturn memory(argmem: read) }
attributes #4 = { mustprogress nocallback nofree nounwind willreturn }
attributes #5 = { nofree nounwind }
attributes #6 = { mustprogress nofree norecurse nosync nounwind willreturn memory(none) }
attributes #7 = { mustprogress nofree norecurse nosync nounwind willreturn memory(write, argmem: none, inaccessiblemem: none, target_mem: none) }
attributes #8 = { mustprogress nofree norecurse nosync nounwind willreturn memory(read, argmem: none, inaccessiblemem: none, target_mem: none) }
attributes #9 = { mustprogress nofree nounwind willreturn memory(write, argmem: readwrite, inaccessiblemem: readwrite, target_mem: none) }
attributes #10 = { mustprogress nofree norecurse nosync nounwind willreturn memory(argmem: write) }
attributes #11 = { nounwind memory(readwrite, target_mem: none) "os.copyctor" }
attributes #12 = { mustprogress nounwind willreturn memory(readwrite, target_mem: none) }
attributes #13 = { nounwind memory(readwrite, target_mem: none) }
attributes #14 = { mustprogress nofree norecurse nosync nounwind willreturn memory(write, argmem: readwrite, inaccessiblemem: none, target_mem: none) }
attributes #15 = { mustprogress nofree norecurse nosync nounwind willreturn memory(argmem: read) }
attributes #16 = { mustprogress nofree norecurse nosync nounwind willreturn memory(read, inaccessiblemem: none, target_mem: none) }
attributes #17 = { nounwind }
attributes #18 = { mustprogress nofree norecurse nounwind willreturn }
attributes #19 = { nofree norecurse nosync nounwind memory(readwrite, inaccessiblemem: none, target_mem: none) }
attributes #20 = { nocallback nofree nosync nounwind willreturn memory(argmem: write) }
attributes #21 = { nocallback nofree nosync nounwind willreturn memory(argmem: readwrite) }
attributes #22 = { nocallback nocreateundeforpoison nofree nosync nounwind speculatable willreturn memory(none) }

!llvm.module.flags = !{!0, !1, !2, !3}

!0 = !{i32 2, !"source.file", !".\\docs\\examples\\probes\\round3\\t13_global_init_order.os"}
!1 = !{i32 2, !"language.standard", !"latest"}
!2 = !{i32 2, !"compile.mode", !"aot"}
!3 = !{i32 2, !"safety.level", i32 0}
!4 = distinct !{null}
