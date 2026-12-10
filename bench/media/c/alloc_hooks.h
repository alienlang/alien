// bench/media/c/alloc_hooks.h -- shared allocation signals and outcome precedence of the C arms (design Section 9.1).
#ifndef MEDIA_ALLOC_HOOKS_H
#define MEDIA_ALLOC_HOOKS_H

// libpng settings shared by every libpng arm (timed, parity, and oracle): at most 64 cached ancillary chunks of at most
// 8 MiB each, so the metadata one libpng decode retains is at most 512 MiB (the sanitized bound of run.aln's
// san-bound-mib); and the 64 MiB input envelope every oracle input must fit.
#define MEDIA_PNG_CHUNK_MAX (8u << 20)
#define MEDIA_PNG_CHUNK_CACHE 64
#define MEDIA_INPUT_MAX (64ul << 20)

#include <stddef.h>
#include <stdint.h>

// Outcomes in the classification precedence of Section 9.1.
enum { MEDIA_REJECT = 0, MEDIA_ACCEPT = 1, MEDIA_LIMIT = 2, MEDIA_SCAP = 4, MEDIA_HARNESS = -1 };
enum { MEDIA_HOOK_MALLOC = 1, MEDIA_HOOK_CALLOC = 2 };  // the recording hooks (WebPSafeMalloc and WebPSafeCalloc route here)

extern unsigned long media_null_returns;
extern unsigned long media_cap_refusals;
extern uint64_t media_last_refused;
#ifdef MEDIA_FAULT_BUILD
extern uint64_t media_largest_request;
extern long media_fail_countdown;
extern int media_fail_kind, media_fail_hit;
#endif

void *media_rec_malloc(size_t n);
void *media_rec_calloc(size_t nmemb, size_t size);
void media_cap_refusal(uint64_t nmemb, uint64_t size);
void media_signals_reset(void);

// The one outcome classifier of every C arm, oracle track, and fault test:
//   1. any recorded allocator NULL -> MEDIA_HARNESS, whatever the decoder reports;
//   2. a successful decode -> MEDIA_ACCEPT;
//   3. a limit rejection (the preflight, or libpng's user-limit warning followed by its fatal IHDR error) -> MEDIA_LIMIT;
//   4. a positive cap signal (the libwebp refusal hook, or the harness's own Wuffs work-buffer check) -> MEDIA_SCAP;
//   5. a terminal out-of-memory status or fatal message with neither signal -> MEDIA_HARNESS;
//   6. anything else -> MEDIA_REJECT. Warnings never decide an outcome.
int media_outcome(int decoded, int limit_rejection, int terminal_oom, unsigned long nulls, unsigned long caps);
const char *media_outcome_name(int o);

#endif
