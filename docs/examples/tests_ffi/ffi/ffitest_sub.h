/* ffitest_sub.h - a sibling header, only reachable through ffitest_umbrella.h. */
#ifndef FFITEST_SUB_H
#define FFITEST_SUB_H
#include "ffitest.h"
#define FT_SUB_CONST 77
typedef struct FtSub { int id; double weight; } FtSub;
FT_API int ft_sub_id(FtSub s);
#endif
