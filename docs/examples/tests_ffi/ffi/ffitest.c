/* ffitest.c - implementation behind ffitest.h. Build with build.ps1 (or: clang -shared -DFT_BUILD ffitest.c -o ffitest.dll). */
#include "ffitest.h"
#include "ffitest_umbrella.h"
#include <string.h>
#include <stdarg.h>
#include <stdlib.h>
#include <stdio.h>

int ft_counter = 0;

struct FtOpaque { int value; };

int         ft_add(int a, int b)            { ft_counter++; return a + b; }
double      ft_scale(double v, float k)     { return v * (double)k; }
FtVec2      ft_vec2_add(FtVec2 a, FtVec2 b) { FtVec2 r = { a.x + b.x, a.y + b.y }; return r; }
int         ft_mixed_sum(const FtMixed* m)  { return m->a + m->b + m->c + (int)m->d; }
float       ft_vec2_sum(FtVec2 v)           { return v.x + v.y; }
FtVec2      ft_vec2_make(float x, float y)  { FtVec2 r = { x, y }; return r; }
int         ft_mixed_by_value(FtMixed m)    { return m.a + m.b + m.c + (int)m.d; }
const char* ft_greet(const char* who)       { static char buf[64]; snprintf(buf, sizeof buf, "hello, %s", who); return buf; }
int         ft_sum_ints(int n, ...)         { va_list ap; int s = 0; va_start(ap, n); while (n-- > 0) s += va_arg(ap, int); va_end(ap); return s; }
FtOpaque*   ft_open(void)                   { FtOpaque* h = malloc(sizeof *h); h->value = 42; return h; }
void        ft_close(FtOpaque* h)           { free(h); }
int         ft_opaque_value(const FtOpaque* h) { return h->value; }
FtMode      ft_next_mode(FtMode m)          { return m == FT_MODE_A ? FT_MODE_B : FT_MODE_D; }
int         ft_keywords(int from, int type, int new_) { return from + type + new_; }
void        ft_apply(int* arr, int n, FtCallback cb, void* user) { for (int i = 0; i < n; i++) cb(arr[i], user); }
void        ft_fill_event(FtEvent* e)       { e->type = 5; e->i = 9; }
int         ft_event_sum(const FtEvent* e)  { return e->type + e->i; }
int         ft_packed_sum(const FtPacked* p){ return p->a + p->b; }
int         ft_flags_c(const FtFlags* f)    { return f->c; }

int ft_sizeof_vec2(void)    { return (int)sizeof(FtVec2); }
int ft_sizeof_mixed(void)   { return (int)sizeof(FtMixed); }
int ft_sizeof_nested(void)  { return (int)sizeof(FtNested); }
int ft_sizeof_ptrs(void)    { return (int)sizeof(FtPtrs); }
int ft_sizeof_value(void)   { return (int)sizeof(FtValue); }
int ft_sizeof_flags(void)   { return (int)sizeof(FtFlags); }
int ft_sizeof_event(void)   { return (int)sizeof(FtEvent); }
int ft_sizeof_packed(void)  { return (int)sizeof(FtPacked); }
int ft_sizeof_private(void) { return (int)sizeof(FtPrivate); }

/* symbols the generation probes (gen_cpp.os / gen_umbrella.os) bind, so linking succeeds */
int ft_streq(const char* a, const char* b) { return strcmp(a, b) == 0; }
FT_API int ft_c_in_cpp(int a)               { return a; }   /* declared only in the .hpp: needs FT_API to be exported */
int ft_sub_id(FtSub s)                     { return s.id; }
int ft_umbrella_marker(void)               { return 1; }
