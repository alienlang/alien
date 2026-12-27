/* tests/multi_target/android/lib_header_check.c -- compile-only C99 user of the generated and_lib.h.
 * lib_host.aln reaches the library through assembly probes, so it wouldn't notice a declaration that the header
 * stopped emitting or changed the type of. Assigning each prototype the old C host used, plus the error and version
 * entry points, to a function pointer of the expected type makes a plain C compiler check the whole surface. */
#include "and_lib.h"

struct and_lib_api {
  uint32_t (*abi_version)(void);
  int32_t (*life[3])(void);
  const char *(*last_error)(void);
  int64_t (*n[4])(int64_t);
  int64_t (*bridge)(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                    int64_t);
  int64_t (*sum16)(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
                   int64_t, int64_t, int64_t, int64_t, int64_t);
  int64_t (*stat_ok)(const char *);
};

const struct and_lib_api and_lib_header_api = {alien_abi_version,
                                               {alien_lib_init, alien_lib_thread_detach, alien_lib_shutdown},
                                               alien_last_error,
                                               {alien_android_compute, and_par, and_fold, and_fut},
                                               alien_android_bridge,
                                               alien_android_sum16,
                                               alien_android_stat_ok};
