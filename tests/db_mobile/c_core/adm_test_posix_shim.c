/* What the Alien suites of tests/db_mobile/ cannot reach from Alien: a variadic call, errno, two macros and static storage. */
#if !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif
#include "adm_core.h"
#include <errno.h>
#include <fcntl.h>
#include <stdlib.h>
#if defined(__linux__)
#include <sys/sysmacros.h>
#endif

/* On arm64 Apple hosts a variadic argument goes to the stack, so mode must pass through a prototype. */
int adm_t_openat(int dfd, const char *nm, int flags, uint32_t mode) { return openat(dfd, nm, flags, (mode_t)mode); }
int *adm_t_errno(void) { return &errno; }
/* major() and minor() are not constant expressions, so adm_abi.aln cannot pin the bits of a Linux dev_t. */
void adm_t_dev_split(uint64_t dev, uint64_t *out2) {
#if defined(__linux__)
    out2[0] = major((dev_t)dev); out2[1] = minor((dev_t)dev);
#else
    (void)dev; (void)out2;
#endif
}
/* The process-wide words of the suites; adm_test_ffi.aln lists their owners. */
int64_t *adm_t_words(void) { static int64_t words[8]; return words; }

#ifdef ADM_FUZZ_LIBFUZZER
/* c_hostile_fuzz_suite.aln built with --lib. It returns nonzero for a failed oracle, a trap and a failed library start. */
extern int32_t adm_fuzz_one_input(const uint8_t *data, size_t size);
int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    if (adm_fuzz_one_input(data, size) != 0) abort();
    return 0;
}
#endif
