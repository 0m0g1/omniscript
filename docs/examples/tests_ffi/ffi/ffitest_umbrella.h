/* ffitest_umbrella.h - declares almost nothing itself; everything else comes from included project headers. */
#ifndef FFITEST_UMBRELLA_H
#define FFITEST_UMBRELLA_H
#include "ffitest.h"
#include "ffitest_sub.h"
#ifdef __cplusplus
extern "C" {
#endif
FT_API int ft_umbrella_marker(void);
#ifdef __cplusplus
}
#endif
#endif
