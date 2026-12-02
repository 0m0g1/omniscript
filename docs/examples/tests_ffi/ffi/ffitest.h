/* ffitest.h - exercises the extern header importer (CHeaderParser / ClangHeaderParser + OsEmitter).
 * Companion: ffitest.c (the DLL), ffitest.os (runtime test), run.ps1 (does everything). */
#ifndef FFITEST_H
#define FFITEST_H

#include <stdint.h>
#include <stddef.h>

#ifdef _WIN32
#  ifdef FT_BUILD
#    define FT_API __declspec(dllexport)
#  else
#    define FT_API __declspec(dllimport)
#  endif
#else
#  define FT_API
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* ---- macro constants ----------------------------------------------------------- */
#define FT_VERSION  3
#define FT_NAME     "ffitest"
#define FT_PI       3.14159
#define FT_MASK     (1 << 4)
#define FT_BOTH     (FT_VERSION | FT_MASK)      /* refers to earlier macros: must be inlined        */
#define FT_CAST     ((unsigned)0x80)            /* known gap: cast expressions are dropped          */
#define FT_CHAR     'x'                         /* known gap: char literals are dropped             */

/* ---- enums ---------------------------------------------------------------------- */
typedef enum FtMode { FT_MODE_A = 0, FT_MODE_B, FT_MODE_C = 10, FT_MODE_D } FtMode;
typedef enum { FT_ANON_NEG = -1, FT_ANON_BIG = 0x7fffffff } FtAnon;

/* ---- structs that must come out as real, field-accessible structs --------------- */
typedef struct FtVec2   { float x, y; } FtVec2;
typedef struct FtMixed  { char a; int b; short c; double d; } FtMixed;           /* padding            */
typedef struct FtNested { FtVec2 pos; FtMixed m; uint8_t tag[3]; } FtNested;     /* nested + array     */
typedef struct FtPtrs   { const char* name; void* user; int* values[4]; } FtPtrs; /* array of pointers  */
typedef struct FtPrivate { int _reserved; int visible; } FtPrivate;               /* '_' field is kept  */

/* ---- structs the layout check must turn into byte blobs ------------------------- */
typedef union  FtValue  { int32_t i; float f; double d; } FtValue;                /* union              */
typedef struct FtFlags  { unsigned a : 3; unsigned b : 5; int c; } FtFlags;        /* bitfields          */
typedef struct FtEvent  { int type; union { int i; float f; }; } FtEvent;          /* anonymous member   */
#pragma pack(push, 1)
typedef struct FtPacked { char a; int b; } FtPacked;                               /* packed             */
#pragma pack(pop)

/* ---- handles and callbacks ------------------------------------------------------ */
typedef struct FtOpaque FtOpaque;
typedef void (*FtCallback)(int value, void* user);
typedef struct FtHooks { FtCallback on_event; void* user; } FtHooks;

/* ---- functions ------------------------------------------------------------------ */
FT_API int         ft_add(int a, int b);                       /* also bumps ft_counter */
FT_API double      ft_scale(double v, float k);
FT_API FtVec2      ft_vec2_add(FtVec2 a, FtVec2 b);            /* structs by value      */
FT_API int         ft_mixed_sum(const FtMixed* m);
FT_API float       ft_vec2_sum(FtVec2 v);                      /* 8-byte struct in, scalar out  */
FT_API FtVec2      ft_vec2_make(float x, float y);             /* scalars in, 8-byte struct out */
FT_API int         ft_mixed_by_value(FtMixed m);               /* 24-byte struct in             */
FT_API const char* ft_greet(const char* who);
FT_API int         ft_sum_ints(int n, ...);                    /* variadic              */
FT_API FtOpaque*   ft_open(void);
FT_API void        ft_close(FtOpaque* h);
FT_API int         ft_opaque_value(const FtOpaque* h);
FT_API FtMode      ft_next_mode(FtMode m);
FT_API int         ft_streq(const char* a, const char* b);   /* 1 if equal            */
FT_API int         ft_keywords(int from, int type, int new);   /* OmniScript keywords as parameter names */
FT_API void        ft_apply(int* arr, int n, FtCallback cb, void* user);
FT_API void        ft_fill_event(FtEvent* e);
FT_API int         ft_event_sum(const FtEvent* e);
FT_API int         ft_packed_sum(const FtPacked* p);
FT_API int         ft_flags_c(const FtFlags* f);
FT_API extern int  ft_counter;                                 /* exported variable     */

FT_API int ft_sizeof_vec2(void);    FT_API int ft_sizeof_mixed(void);   FT_API int ft_sizeof_nested(void);
FT_API int ft_sizeof_ptrs(void);    FT_API int ft_sizeof_value(void);   FT_API int ft_sizeof_flags(void);
FT_API int ft_sizeof_event(void);   FT_API int ft_sizeof_packed(void);  FT_API int ft_sizeof_private(void);

static inline int ft_inline_helper(int x) { return x + 1; }    /* must be skipped        */

#ifdef __cplusplus
}
#endif
#endif /* FFITEST_H */
