// bench/media/c/alloc_hooks.h -- shared allocation signals of the C arms (design Section 9.1).
#ifndef MEDIA_ALLOC_HOOKS_H
#define MEDIA_ALLOC_HOOKS_H

// libpng settings shared by every libpng arm (timed, parity, and oracle): at most 64 cached ancillary chunks of at most
// 8 MiB each, so the metadata one libpng decode retains is at most 512 MiB (the sanitized bound of run.aln's
// san-bound-mib).
#define MEDIA_PNG_CHUNK_MAX (8u << 20)
#define MEDIA_PNG_CHUNK_CACHE 64

#include <stddef.h>
#include <stdint.h>

enum { MEDIA_HOOK_MALLOC = 1, MEDIA_HOOK_CALLOC = 2 };  // the recording hooks (WebPSafeMalloc and WebPSafeCalloc route here)

extern unsigned long media_null_returns;
extern unsigned long media_cap_refusals;
extern uint64_t media_last_refused;

void *media_rec_malloc(size_t n);
void *media_rec_calloc(size_t nmemb, size_t size);
void media_cap_refusal(uint64_t nmemb, uint64_t size);
void media_signals_reset(void);

// The counts as the Alien classifier reads them. Typed FFI names functions, not globals, and the outcome precedence
// itself lives in bench/media/oracle_core.aln.
int64_t media_null_count(void);
int64_t media_cap_count(void);

#ifdef MEDIA_FAULT_BUILD
// Fault injection for bench/media/fault_tests.aln: count down hooked allocations of one kind (0 for either) and fail
// the one that reaches zero, then report which hook failed and how large the requests got.
void media_fail_arm(int64_t countdown, int64_t kind);
void media_fail_disarm(void);
int64_t media_fail_left(void);
int64_t media_fail_hit_kind(void);
uint64_t media_last_refused_bytes(void);
uint64_t media_largest_bytes(void);
void media_largest_reset(void);
#endif

#endif
