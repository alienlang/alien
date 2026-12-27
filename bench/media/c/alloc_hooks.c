// bench/media/c/alloc_hooks.c -- allocation-failure and cap-refusal signals of the C arms
// (design Section 9.1).
//
// The harness build of libwebp patches src/utils/utils.c (bench/media/run.aln applies the patch and records its
// digest) so WebPSafeMalloc and WebPSafeCalloc call media_rec_malloc and media_rec_calloc, and its
// WEBP_MAX_ALLOCABLE_MEMORY check calls media_cap_refusal with the refused request before returning NULL. libpng's
// allocator callbacks and the harness's own allocations use the same functions. Every C arm links this file.
// Only a NULL return from a nonzero-size request counts as an allocator failure; malloc(0) and calloc(0, n) may
// legally return NULL. Fault injection and request-size telemetry exist only in fault-test builds
// (-DMEDIA_FAULT_BUILD), never in scored or oracle builds.

#include <stdint.h>
#include <stdlib.h>

#include "alloc_hooks.h"

unsigned long media_null_returns;  // allocator NULL returns for nonzero requests: always a harness failure
unsigned long media_cap_refusals;  // requests a build-time cap refused before they reached the allocator
uint64_t media_last_refused;       // bytes of the last refused request (saturated at UINT64_MAX)

#ifdef MEDIA_FAULT_BUILD
uint64_t media_largest_request;  // largest request that reached the allocator
long media_fail_countdown;       // when it reaches 0 after counting down, one request returns NULL
int media_fail_kind;             // which hook the countdown counts: 0 either, MEDIA_HOOK_MALLOC, or MEDIA_HOOK_CALLOC
int media_fail_hit;              // the hook that returned the injected NULL (0 when none did)

static void *fault_filter(void *p, uint64_t n, int kind) {
  if (n > media_largest_request) media_largest_request = n;
  if (media_fail_countdown > 0 && (media_fail_kind == 0 || media_fail_kind == kind) && --media_fail_countdown == 0) {
    free(p);
    media_fail_hit = kind;
    return NULL;
  }
  return p;
}
#else
static void *fault_filter(void *p, uint64_t n, int kind) {
  (void)n, (void)kind;
  return p;
}
#endif

void *media_rec_malloc(size_t n) {
  void *p = fault_filter(malloc(n), (uint64_t)n, MEDIA_HOOK_MALLOC);
  if (!p && n) media_null_returns++;
  return p;
}

void *media_rec_calloc(size_t nmemb, size_t size) {
  uint64_t total = size && (uint64_t)nmemb > UINT64_MAX / size ? UINT64_MAX : (uint64_t)nmemb * size;
  void *p = fault_filter(calloc(nmemb, size), total, MEDIA_HOOK_CALLOC);
  if (!p && nmemb && size) media_null_returns++;
  return p;
}

void media_cap_refusal(uint64_t nmemb, uint64_t size) {
  media_cap_refusals++;
  media_last_refused = size && nmemb > UINT64_MAX / size ? UINT64_MAX : nmemb * size;
}

void media_signals_reset(void) {
  media_null_returns = 0;
  media_cap_refusals = 0;
  media_last_refused = 0;
}

int64_t media_null_count(void) { return (int64_t)media_null_returns; }

int64_t media_cap_count(void) { return (int64_t)media_cap_refusals; }

#ifdef MEDIA_FAULT_BUILD
void media_fail_arm(int64_t countdown, int64_t kind) {
  media_fail_countdown = (long)countdown;
  media_fail_kind = (int)kind;
  media_fail_hit = 0;
}

void media_fail_disarm(void) {
  media_fail_countdown = 0;
  media_fail_kind = 0;
}

int64_t media_fail_left(void) { return media_fail_countdown; }

int64_t media_fail_hit_kind(void) { return media_fail_hit; }

uint64_t media_last_refused_bytes(void) { return media_last_refused; }

uint64_t media_largest_bytes(void) { return media_largest_request; }

void media_largest_reset(void) { media_largest_request = 0; }
#endif
