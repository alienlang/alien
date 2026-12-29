// bench/media/c/alloc_hooks.h -- the allocation signals of bench/media/native/alloc_hooks.als, as the C arms use them.
#ifndef MEDIA_ALLOC_HOOKS_H
#define MEDIA_ALLOC_HOOKS_H

// libpng settings shared by every libpng arm (timed, parity, and oracle): at most 64 cached ancillary chunks of at most
// 8 MiB each, so the metadata one libpng decode retains is at most 512 MiB (the sanitized bound of run.aln's
// san-bound-mib).
#define MEDIA_PNG_CHUNK_MAX (8u << 20)
#define MEDIA_PNG_CHUNK_CACHE 64

#include <stddef.h>

extern unsigned long media_null_returns;

void *media_rec_malloc(size_t n);

#endif
