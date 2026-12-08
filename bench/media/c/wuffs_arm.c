// bench/media/c/wuffs_arm.c -- pinned Wuffs PNG decode arm of the mobile media benchmark (design Section 9).
//
// Usage: wuffs_arm <file.png> <reps> [out]
// Prints "ns=<sample,...> bytes=<decoded bytes> meta=WxHxCHANNELSx8" after one untimed warm-up (which also writes [out]).
// Build with -DWUFFS_SOURCE='"<path>/wuffs-v0.4.c"' (the pinned release/c file).
//
// The decode boundary of Section 9.3 is timed: decoder allocation, the configuration decode, the limit checks,
// the work and pixel buffer allocations, the frame decode, and the decoder and work buffer release. Wuffs itself
// allocates nothing; every allocation here is the harness's own and is checked. The output layout matches the
// scored fixtures (8-bit RGB, RGBA, or gray); other layouts are not scored for this arm.

#define _POSIX_C_SOURCE 200809L
#define WUFFS_IMPLEMENTATION
#define WUFFS_CONFIG__MODULES
#define WUFFS_CONFIG__MODULE__ADLER32
#define WUFFS_CONFIG__MODULE__BASE
#define WUFFS_CONFIG__MODULE__CRC32
#define WUFFS_CONFIG__MODULE__DEFLATE
#define WUFFS_CONFIG__MODULE__PNG
#define WUFFS_CONFIG__MODULE__ZLIB
#include WUFFS_SOURCE

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define MAX_DIM 16384u
#define MAX_PIXELS 268435456ull
#define MAX_BYTES 1073741824ull
// The Wuffs work-buffer cap, identical to the oracle arm: the largest in-limit work buffer, max-bytes + max-height.
#define MAX_WORKBUF (MAX_BYTES + MAX_DIM)

static uint64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static void die(const char *m) {
  fprintf(stderr, "wuffs_arm: %s\n", m);
  exit(2);
}

static char meta[64] = "-";  // WxHxCHANNELSxDEPTH of the last decode, for the parity check

// Decodes to 8-bit RGB, RGBA (straight alpha), or gray; returns the raster (caller frees) or NULL with *why set.
static uint8_t *decode(const uint8_t *d, size_t n, size_t *outlen, const char **why) {
  wuffs_png__decoder *dec = malloc(sizeof__wuffs_png__decoder());
  if (!dec) {
    *why = "harness allocation failed";
    return NULL;
  }
  uint8_t *work = NULL, *pix = NULL;
  wuffs_base__status st = wuffs_png__decoder__initialize(dec, sizeof__wuffs_png__decoder(), WUFFS_VERSION,
                                                         WUFFS_INITIALIZE__LEAVE_INTERNAL_BUFFERS_UNINITIALIZED);
  wuffs_base__image_config ic;
  wuffs_base__io_buffer src = wuffs_base__ptr_u8__reader((uint8_t *)d, n, true);
  if (wuffs_base__status__is_ok(&st)) st = wuffs_png__decoder__decode_image_config(dec, &ic, &src);
  if (!wuffs_base__status__is_ok(&st)) {
    *why = st.repr;
    free(dec);
    return NULL;
  }
  uint32_t w = wuffs_base__pixel_config__width(&ic.pixcfg), h = wuffs_base__pixel_config__height(&ic.pixcfg);
  uint32_t srcfmt = wuffs_base__pixel_config__pixel_format(&ic.pixcfg).repr, fmt, bpp;
  if (srcfmt == WUFFS_BASE__PIXEL_FORMAT__Y) fmt = WUFFS_BASE__PIXEL_FORMAT__Y, bpp = 1;
  else if (srcfmt == WUFFS_BASE__PIXEL_FORMAT__RGB || srcfmt == WUFFS_BASE__PIXEL_FORMAT__BGR ||
           srcfmt == WUFFS_BASE__PIXEL_FORMAT__INDEXED__BGRA_BINARY)
    fmt = WUFFS_BASE__PIXEL_FORMAT__RGB, bpp = 3;
  else fmt = WUFFS_BASE__PIXEL_FORMAT__RGBA_NONPREMUL, bpp = 4;
  uint64_t bytes = (uint64_t)w * h * bpp;
  if (!w || !h || w > MAX_DIM || h > MAX_DIM || (uint64_t)w * h > MAX_PIXELS || bytes > MAX_BYTES) {
    *why = "over the raster limits";
    free(dec);
    return NULL;
  }
  wuffs_base__pixel_config__set(&ic.pixcfg, fmt, WUFFS_BASE__PIXEL_SUBSAMPLING__NONE, w, h);
  uint64_t wl = wuffs_png__decoder__workbuf_len(dec).max_incl;
  if (wl > MAX_WORKBUF) {
    *why = "work buffer over the scratch cap";
    free(dec);
    return NULL;
  }
  work = malloc(wl ? wl : 1);
  pix = malloc(bytes);
  if (!work || !pix) {
    *why = "harness allocation failed";
    free(work), free(pix), free(dec);
    return NULL;
  }
  wuffs_base__pixel_buffer pb;
  st = wuffs_base__pixel_buffer__set_from_slice(&pb, &ic.pixcfg, wuffs_base__make_slice_u8(pix, bytes));
  if (wuffs_base__status__is_ok(&st))
    st = wuffs_png__decoder__decode_frame(dec, &pb, &src, WUFFS_BASE__PIXEL_BLEND__SRC,
                                          wuffs_base__make_slice_u8(work, wl), NULL);
  free(work);
  free(dec);
  if (!wuffs_base__status__is_ok(&st)) {
    *why = st.repr;
    free(pix);
    return NULL;
  }
  *outlen = bytes;
  snprintf(meta, sizeof meta, "%ux%ux%ux8", w, h, bpp);
  return pix;
}

int main(int argc, char **argv) {
  if (argc != 3 && argc != 4) die("usage: wuffs_arm <file.png> <reps> [out]");
  FILE *f = fopen(argv[1], "rb");
  if (!f || fseek(f, 0, SEEK_END)) die("cannot open input");
  long sz = ftell(f);
  if (sz < 0 || fseek(f, 0, SEEK_SET)) die("cannot size input");
  uint8_t *d = malloc((size_t)sz ? (size_t)sz : 1);
  if (!d || fread(d, 1, (size_t)sz, f) != (size_t)sz) die("cannot read input");
  fclose(f);
  int reps = atoi(argv[2]);
  size_t ol = 0;
  const char *why = "";
  uint8_t *px = decode(d, (size_t)sz, &ol, &why);
  if (!px) die(why);
  if (argc == 4) {
    FILE *o = fopen(argv[3], "wb");
    if (!o || fwrite(px, 1, ol, o) != ol || fclose(o)) die("cannot write output");
  }
  free(px);
  uint64_t *t = malloc(sizeof(uint64_t) * (size_t)(reps > 0 ? reps : 1));
  if (!t) die("harness allocation failed");
  for (int r = 0; r < reps; r++) {
    uint64_t a = now_ns();
    px = decode(d, (size_t)sz, &ol, &why);
    t[r] = now_ns() - a;
    if (!px) die(why);
    free(px);
  }
  printf("ns=");
  for (int i = 0; i < reps; i++) printf(i ? ",%llu" : "%llu", (unsigned long long)t[i]);
  printf(" bytes=%zu meta=%s\n", ol, meta);
  return 0;
}
