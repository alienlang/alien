// bench/media/c/oracle.c -- differential oracle arms of the mobile media oracle job (design Sections 7.4 and 9.1).
//
// Usage: oracle png <list-file>          per PNG path: libpng tracks, Wuffs, and zlib stream facts
//        oracle webp <list-file>         per WebP path: libwebp, plus the chunk-truncated variant
//        oracle vp8l-inspect <list-file> per VP8L path: libwebp's own header decode (transform bitset, cache size,
//                                        longest Huffman code, Huffman group count)
// Prints one line per input of space-separated key=value fields (values never contain spaces). PNG fields:
//   api, strict, pal_raw, end_info   libpng outcomes (acc, rej, lim, scap, harness) of four tracks: the timed
//                                    expand-to-Alien-layout configuration with no info object to png_read_end (api),
//                                    the same with PNG_CRC_ERROR_QUIT for every chunk (strict), palette indices left
//                                    unexpanded (pal_raw, with pal_max and pal_n), and png_read_end given the info
//                                    object (end_info)
//   api_sha, api_masked_sha          SHA-256 of the api raster, and of the api raster of the tRNS-masked variant
//   wuffs, wuffs_layout, wuffs_sha   Wuffs outcome; scored layouts decode to Alien's layout, others to RGBA8
//   z_expected, z_out, z_end, z_tail, z_err_after   zlib facts of the concatenated IDAT data
//   warn_n, warn_user, warn_cap, warn_other, warn_kept, warn_omitted, api_error   bounded, tagged api diagnostics
// WebP fields: webp, sha, meta (the decoded buffer's geometry), status, vp8l_cs and vp8l_rest (the VP8L chunk, found by
// walking the declared RIFF extent, and the bytes after its header inside that extent), webp_trunc (the file cut at the
// padded VP8L chunk end), webp_trunc_nopad (an odd chunk cut before its pad byte: does the bitstream need the pad?), and
// vp8l_groups (libwebp's own count of Huffman groups, -1 when its header decode fails).
// Effective limits match Alien's decoders: PNG 16384 x 16384, 268,435,456 pixels, 1 GiB; VP8L 16384 x 16384,
// 8,388,608 pixels, 32 MiB of RGBA, 64 MiB of input. Every outcome comes from media_outcome (alloc_hooks.h); a
// harness outcome on any track prints its line and exits with status 3, so the job fails. Build it once plainly and
// once with AddressSanitizer and UndefinedBehaviorSanitizer together with sanitized libraries.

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

#include <png.h>
#include <setjmp.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifndef MEDIA_FAULT_BUILD
#include <jpeglib.h>
#endif
#include <webp/decode.h>
#include <zlib.h>

#include "alloc_hooks.h"
#include "sha256.h"
#include "src/dec/vp8i_dec.h"
#include "src/dec/vp8li_dec.h"

#define PNG_MAX_DIM 16384u
#define PNG_MAX_PIXELS 268435456ull
#define PNG_MAX_BYTES 1073741824ull
#define WEBP_MAX_DIM 16384u
#define WEBP_MAX_PIXELS 8388608ull
#define WEBP_MAX_BYTES 33554432ull
#define WEBP_MAX_INPUT 67108864ull
#define WUFFS_MAX_WORKBUF (PNG_MAX_BYTES + PNG_MAX_DIM)  // the largest in-limit work buffer: max-bytes + max-height
#define KEPT_WARNINGS 16

static png_alloc_size_t oracle_chunk_max = MEDIA_PNG_CHUNK_MAX;  // libpng chunk cap; the fault tests lower it
static uint64_t oracle_png_max_bytes = PNG_MAX_BYTES;  // the fault tests lower it for the tRNS boundary test

// ------------------------------------------------------------------------------------------------ helpers
// Reads a whole input after checking its size against the 64 MiB input envelope the oracle's memory bound assumes; a
// missing, unreadable, or larger input is a harness failure (never a codec outcome).
static unsigned char *read_all(const char *p, size_t *n) {
  FILE *f = fopen(p, "rb");
  if (!f) return NULL;
  long sz = (fseek(f, 0, SEEK_END) == 0) ? ftell(f) : -1;
  if (sz < 0 || (unsigned long)sz > MEDIA_INPUT_MAX || fseek(f, 0, SEEK_SET) != 0) {
    fclose(f);
    return NULL;
  }
  unsigned char *b = malloc(sz ? (size_t)sz : 1);
  if (!b || fread(b, 1, (size_t)sz, f) != (size_t)sz) {
    free(b);
    fclose(f);
    return NULL;
  }
  fclose(f);
  *n = (size_t)sz;
  return b;
}

// Copies a diagnostic into out with spaces, separators, and control bytes replaced, so fields stay space-separated.
static void field_text(const char *m, char *out, size_t cap) {
  size_t i = 0;
  for (; m[i] && i + 1 < cap; i++) out[i] = (m[i] <= ' ' || m[i] == '=' || m[i] == '|') ? '_' : m[i];
  out[i] = 0;
  if (!i && cap > 1) out[0] = '-', out[1] = 0;
}

static uint32_t be32(const unsigned char *p) { return (uint32_t)p[0] << 24 | (uint32_t)p[1] << 16 | (uint32_t)p[2] << 8 | p[3]; }

static void put_be32(unsigned char *p, uint32_t v) {
  p[0] = (unsigned char)(v >> 24), p[1] = (unsigned char)(v >> 16), p[2] = (unsigned char)(v >> 8), p[3] = (unsigned char)v;
}

// Offset of the first well-framed chunk of type t at or after pos (or 0).
static size_t find_chunk(const unsigned char *d, size_t n, size_t pos, const char *t) {
  while (pos + 12 <= n) {
    uint32_t len = be32(d + pos);
    if (len > n - pos - 12) return 0;
    if (!memcmp(d + pos + 4, t, 4)) return pos;
    pos += 12 + (size_t)len;
  }
  return 0;
}

// ------------------------------------------------------------------------------------------------ libpng tracks
typedef struct {
  const unsigned char *d;
  size_t n, pos;
  unsigned long warnings, user_limit, chunk_cap, other;
  int kept;
  char kept_text[KEPT_WARNINGS][48];
  char error[96];
  char meta[48];  // WxHxCHANNELSxDEPTH of an accepted decode, else "-"
} PngIo;

enum { TRACK_STRICT = 1, TRACK_PAL_RAW = 2, TRACK_END_INFO = 4 };

// Set by any harness failure (a missing input, an allocator NULL, a failed diagnostic allocation); the run then exits
// nonzero, so no diagnostic is silently dropped.
static int harness_seen;

static png_voidp rec_malloc(png_structp p, png_alloc_size_t n) {
  (void)p;
  return media_rec_malloc(n);
}

static void rec_free(png_structp p, png_voidp q) {
  (void)p;
  free(q);
}

// A chunk-cap warning: a length or cache limit, or a memory warning with no recorded allocator NULL (with one, the
// warning reports an allocator failure, which the outcome already classifies as a harness failure).
static int is_chunk_cap(const char *m) {
  if (strstr(m, "length exceeds libpng limit") || strstr(m, "no space in chunk cache")) return 1;
  return !media_null_returns && (strstr(m, "out of memory") || strstr(m, "insufficient memory") ||
                                 strstr(m, "Insufficient memory"));
}

// Tags and keeps at most KEPT_WARNINGS warnings; the counts are exact (Section 9.1 bounded diagnostics).
static void on_warning(png_structp p, png_const_charp m) {
  PngIo *io = png_get_error_ptr(p);
  io->warnings++;
  if (strstr(m, "exceeds user limit")) io->user_limit++;
  else if (is_chunk_cap(m)) io->chunk_cap++;
  else io->other++;
  if (io->kept < KEPT_WARNINGS) field_text(m, io->kept_text[io->kept++], sizeof io->kept_text[0]);
}

static void on_error(png_structp p, png_const_charp m) {
  PngIo *io = png_get_error_ptr(p);
  field_text(m, io->error, sizeof io->error);
  png_longjmp(p, 1);
}

static int oom_message(const char *m) {
  return strstr(m, "out_of_memory") || strstr(m, "Out_of_memory") || strstr(m, "insufficient_memory") ||
         strstr(m, "Insufficient_memory");
}

static void mem_read(png_structp png, png_bytep out, png_size_t len) {
  PngIo *m = png_get_io_ptr(png);
  if (len > m->n - m->pos) png_error(png, "unexpected end of data");
  memcpy(out, m->d + m->pos, len);
  m->pos += len;
}

// Decodes one libpng track. Returns the media outcome; on acceptance *out holds the raster (caller frees). For
// TRACK_PAL_RAW, *pal_max and *pal_n report the largest palette index and the PLTE entry count.
static int png_track(const unsigned char *d, size_t n, int flags, PngIo *io, unsigned char **out, size_t *outlen,
                     int *pal_max, int *pal_n) {
  memset(io, 0, sizeof *io);
  io->d = d, io->n = n;
  strcpy(io->error, "-");
  strcpy(io->meta, "-");
  *out = NULL;
  media_signals_reset();
  volatile int over_limit = 0, row_mismatch = 0;
  png_structp png = png_create_read_struct_2(PNG_LIBPNG_VER_STRING, io, on_error, on_warning, NULL, rec_malloc, rec_free);
  if (!png) return media_outcome(0, 0, 1, media_null_returns, 0);
  png_infop info = png_create_info_struct(png);
  unsigned char *volatile pix = NULL;
  png_bytep *volatile rows = NULL;
  if (!info || setjmp(png_jmpbuf(png))) {
    png_destroy_read_struct(&png, info ? &info : NULL, NULL);
    free(pix);
    free(rows);
    if (row_mismatch) {  // the harness's own layout prediction failed: never a codec outcome
      harness_seen = 1;
      return MEDIA_HARNESS;
    }
    int limit = over_limit || (io->user_limit && strstr(io->error, "IHDR"));
    return media_outcome(0, limit, oom_message(io->error), media_null_returns, 0);
  }
  png_set_read_fn(png, io, mem_read);
  png_set_user_limits(png, PNG_MAX_DIM, PNG_MAX_DIM);
  png_set_chunk_malloc_max(png, oracle_chunk_max);
  png_set_chunk_cache_max(png, MEDIA_PNG_CHUNK_CACHE);
  if (flags & TRACK_STRICT) png_set_crc_action(png, PNG_CRC_ERROR_QUIT, PNG_CRC_ERROR_QUIT);
  png_read_info(png, info);
  int ct = png_get_color_type(png, info), bd = png_get_bit_depth(png, info);
  int trns = png_get_valid(png, info, PNG_INFO_tRNS) != 0, raw_pal = (flags & TRACK_PAL_RAW) && ct == PNG_COLOR_TYPE_PALETTE;
  png_uint_32 w = png_get_image_width(png, info), h = png_get_image_height(png, info);
  int ch = ct == PNG_COLOR_TYPE_GRAY ? 1 : ct == PNG_COLOR_TYPE_GRAY_ALPHA ? 2 : ct == PNG_COLOR_TYPE_RGBA ? 4 : 3;
  if (raw_pal) ch = 1;
  else if (trns && (ct == PNG_COLOR_TYPE_GRAY || ct == PNG_COLOR_TYPE_RGB || ct == PNG_COLOR_TYPE_PALETTE)) ch++;
  uint64_t rb = (uint64_t)w * (uint64_t)ch * (bd == 16 ? 2u : 1u);
  if (!w || !h || w > PNG_MAX_DIM || h > PNG_MAX_DIM || (uint64_t)w * h > PNG_MAX_PIXELS || rb * h > oracle_png_max_bytes) {
    over_limit = 1;
    png_error(png, "over the effective raster limits");
  }
  if (raw_pal) {
    if (bd < 8) png_set_packing(png);
  } else {
    if (ct == PNG_COLOR_TYPE_PALETTE) png_set_palette_to_rgb(png);
    if (ct == PNG_COLOR_TYPE_GRAY && bd < 8) png_set_expand_gray_1_2_4_to_8(png);
    if (trns) png_set_tRNS_to_alpha(png);
  }
  (void)png_set_interlace_handling(png);
  png_read_update_info(png, info);
  if (png_get_rowbytes(png, info) != rb) {
    row_mismatch = 1;
    png_error(png, "row size differs from the preflight prediction");
  }
  pix = media_rec_malloc((size_t)(rb * h));
  rows = media_rec_malloc(sizeof(png_bytep) * h);
  if (!pix || !rows) png_error(png, "harness allocation failed");
  for (png_uint_32 y = 0; y < h; y++) rows[y] = pix + (size_t)y * rb;
  png_read_image(png, rows);
  png_read_end(png, (flags & TRACK_END_INFO) ? info : NULL);
  if (raw_pal && pal_max && pal_n) {
    png_colorp plte;
    int np = 0;
    png_get_PLTE(png, info, &plte, &np);
    int mx = 0;
    for (uint64_t i = 0; i < rb * h; i++) mx = pix[i] > mx ? pix[i] : mx;
    *pal_max = mx, *pal_n = np;
  }
  png_destroy_read_struct(&png, &info, NULL);
  free(rows);
  snprintf(io->meta, sizeof io->meta, "%ux%ux%dx%d", (unsigned)w, (unsigned)h, ch, bd == 16 ? 16 : 8);
  *out = pix;
  *outlen = (size_t)(rb * h);
  return media_outcome(1, 0, 0, media_null_returns, 0);
}

// The PNG specification's expected scanline bytes (filter bytes included) from raw IHDR fields: -1 unless the fields
// are valid (1 <= w, h <= 2^31 - 1, an allowed color type and bit depth pair, interlace 0 or 1); saturates at
// 2^59 (far beyond any stream the oracle inflates, and still a fixnum for the classifier). Every product is checked, so
// no input overflows.
#define EXPECTED_CAP (1ull << 59)
static int64_t expected_bytes(uint32_t w, uint32_t h, int ct, int bd, int il) {
  int ok_bd = ct == 0 ? (bd == 1 || bd == 2 || bd == 4 || bd == 8 || bd == 16)
              : ct == 3 ? (bd == 1 || bd == 2 || bd == 4 || bd == 8)
              : (ct == 2 || ct == 4 || ct == 6) ? (bd == 8 || bd == 16) : 0;
  if (!ok_bd || !w || !h || w > 0x7fffffffu || h > 0x7fffffffu || (il != 0 && il != 1)) return -1;
  uint64_t chs = ct == 0 || ct == 3 ? 1 : ct == 2 ? 3 : ct == 4 ? 2 : 4;
  static const uint32_t x0[7] = {0, 4, 0, 2, 0, 1, 0}, y0[7] = {0, 0, 4, 0, 2, 0, 1}, dx[7] = {8, 8, 4, 4, 2, 2, 1},
                        dy[7] = {8, 8, 8, 4, 4, 2, 2};
  uint64_t tot = 0;
  for (int p = 0; p < (il ? 7 : 1); p++) {
    uint64_t pw = il ? (w > x0[p] ? (w - x0[p] + dx[p] - 1) / dx[p] : 0) : w;
    uint64_t ph = il ? (h > y0[p] ? (h - y0[p] + dy[p] - 1) / dy[p] : 0) : h;
    if (!pw || !ph) continue;
    uint64_t rowb = 1 + (pw * chs * (uint64_t)bd + 7) / 8, term;  // pw * 64 < 2^38: no overflow
    if (__builtin_mul_overflow(ph, rowb, &term) || __builtin_add_overflow(tot, term, &tot) || tot > EXPECTED_CAP)
      return (int64_t)EXPECTED_CAP;
  }
  return (int64_t)tot;
}

// zlib facts of the concatenated IDAT data: output bytes, stream end, input left after the end, and an inflate error
// after the expected scanline bytes were produced.
static void zlib_facts(const unsigned char *d, size_t n, int64_t expected, long long *zout, int *zend, long long *ztail,
                       int *zerr_after) {
  *zout = 0, *zend = 0, *ztail = 0, *zerr_after = 0;
  size_t cap = 0, len = 0;
  for (size_t p = find_chunk(d, n, 8, "IDAT"); p; p = find_chunk(d, n, p + 12 + be32(d + p), "IDAT")) cap += be32(d + p);
  unsigned char *z = malloc(cap ? cap : 1), buf[65536];
  if (!z) {
    harness_seen = 1;
    return;
  }
  for (size_t p = find_chunk(d, n, 8, "IDAT"); p; p = find_chunk(d, n, p + 12 + be32(d + p), "IDAT")) {
    memcpy(z + len, d + p + 8, be32(d + p));
    len += be32(d + p);
  }
  z_stream s;
  memset(&s, 0, sizeof s);
  if (inflateInit(&s) != Z_OK) {
    harness_seen = 1;
    free(z);
    return;
  }
  s.next_in = z, s.avail_in = (uInt)len;
  int r = Z_OK;
  long long total = 0;
  while (r == Z_OK && total < (long long)PNG_MAX_BYTES + 65536) {
    s.next_out = buf, s.avail_out = sizeof buf;
    r = inflate(&s, Z_NO_FLUSH);
    total += (long long)(sizeof buf - s.avail_out);
    if (r == Z_BUF_ERROR && s.avail_in == 0) break;
  }
  *zout = total;
  *zend = r == Z_STREAM_END;
  *ztail = r == Z_STREAM_END ? (long long)s.avail_in : 0;
  if (r == Z_MEM_ERROR) harness_seen = 1;  // an allocation failure, never a data fact
  *zerr_after = (r == Z_DATA_ERROR || r == Z_NEED_DICT) && expected >= 0 && total >= expected;
  inflateEnd(&s);
  free(z);
}

// A copy of a gray (ct 0) or truecolor (ct 2) PNG whose tRNS key samples are masked to the bit depth, with the chunk
// CRC fixed, or NULL when no key sample exceeds 2^bd - 1.
static unsigned char *masked_variant(const unsigned char *d, size_t n) {
  if (n < 29) return NULL;
  int bd = d[24], ct = d[25];
  size_t t = find_chunk(d, n, 8, "tRNS");
  uint32_t len = t ? be32(d + t) : 0;
  if (!t || !((ct == 0 && len == 2) || (ct == 2 && len == 6)) || bd >= 16) return NULL;
  unsigned mask = (1u << bd) - 1u;
  int exceeds = 0;
  for (uint32_t i = 0; i < len; i += 2) exceeds |= ((unsigned)d[t + 8 + i] << 8 | d[t + 9 + i]) > mask;
  if (!exceeds) return NULL;
  unsigned char *m = malloc(n);
  if (!m) {
    harness_seen = 1;
    return NULL;
  }
  memcpy(m, d, n);
  for (uint32_t i = 0; i < len; i += 2) {
    unsigned v = ((unsigned)m[t + 8 + i] << 8 | m[t + 9 + i]) & mask;
    m[t + 8 + i] = (unsigned char)(v >> 8), m[t + 9 + i] = (unsigned char)v;
  }
  put_be32(m + t + 8 + len, (uint32_t)crc32(0, m + t + 4, 4 + len));
  return m;
}

// ------------------------------------------------------------------------------------------------ Wuffs
// The bytes of Alien's raster for a PNG, from its IHDR and whether a tRNS chunk precedes the first IDAT (the same
// layout rule as the libpng tracks' preflight: one more channel for a gray, truecolor, or palette tRNS, two bytes per
// sample at bit depth 16); 0 when the file has no complete IHDR.
static uint64_t alien_png_bytes(const unsigned char *d, size_t n) {
  if (n < 29 || memcmp(d + 12, "IHDR", 4)) return 0;
  uint64_t w = (uint64_t)d[16] << 24 | (uint64_t)d[17] << 16 | (uint64_t)d[18] << 8 | d[19];
  uint64_t h = (uint64_t)d[20] << 24 | (uint64_t)d[21] << 16 | (uint64_t)d[22] << 8 | d[23];
  int bd = d[24], ct = d[25];
  size_t t = find_chunk(d, n, 8, "tRNS"), i = find_chunk(d, n, 8, "IDAT");
  uint64_t ch = ct == 0 ? 1 : ct == 4 ? 2 : ct == 6 ? 4 : 3;
  if (t && (!i || t < i) && (ct == 0 || ct == 2 || ct == 3)) ch++;
  return w * h * ch * (bd == 16 ? 2u : 1u);
}

// Decodes with Wuffs: scored layouts (8-bit gray, RGB, RGBA, palette without tRNS) to Alien's layout, every other
// layout to RGBA8. The effective limits apply to Alien's raster (alien_png_bytes), never only to this diagnostic
// layout, so an over-limit raster is a limit rejection before any destination or work-buffer check. Returns the media
// outcome; *scored says which layout was used.
static int wuffs_track(const unsigned char *d, size_t n, unsigned char **out, size_t *outlen, int *scored, char meta[48]) {
  *out = NULL;
  strcpy(meta, "-");
  media_signals_reset();
  int bd = n > 24 ? d[24] : 0, ct = n > 25 ? d[25] : 0;
  size_t t = find_chunk(d, n, 8, "tRNS"), i = find_chunk(d, n, 8, "IDAT");
  *scored = bd == 8 && ct != 4 && !(t && (!i || t < i));
  wuffs_png__decoder *dec = media_rec_malloc(sizeof__wuffs_png__decoder());
  if (!dec) return media_outcome(0, 0, 1, media_null_returns, 0);
  wuffs_base__status st = wuffs_png__decoder__initialize(dec, sizeof__wuffs_png__decoder(), WUFFS_VERSION,
                                                         WUFFS_INITIALIZE__LEAVE_INTERNAL_BUFFERS_UNINITIALIZED);
  wuffs_base__image_config ic;
  wuffs_base__io_buffer src = wuffs_base__ptr_u8__reader((uint8_t *)d, n, true);
  if (wuffs_base__status__is_ok(&st)) st = wuffs_png__decoder__decode_image_config(dec, &ic, &src);
  if (!wuffs_base__status__is_ok(&st)) {
    free(dec);
    return media_outcome(0, 0, 0, media_null_returns, 0);
  }
  uint32_t w = wuffs_base__pixel_config__width(&ic.pixcfg), h = wuffs_base__pixel_config__height(&ic.pixcfg);
  uint32_t fmt = WUFFS_BASE__PIXEL_FORMAT__RGBA_NONPREMUL, bpp = 4;
  if (*scored && ct == 0) fmt = WUFFS_BASE__PIXEL_FORMAT__Y, bpp = 1;
  else if (*scored && ct != 6) fmt = WUFFS_BASE__PIXEL_FORMAT__RGB, bpp = 3;
  uint64_t bytes = (uint64_t)w * h * bpp;
  if (!w || !h || w > PNG_MAX_DIM || h > PNG_MAX_DIM || (uint64_t)w * h > PNG_MAX_PIXELS || bytes > PNG_MAX_BYTES ||
      alien_png_bytes(d, n) > oracle_png_max_bytes) {
    free(dec);
    return media_outcome(0, 1, 0, media_null_returns, 0);
  }
  wuffs_base__pixel_config__set(&ic.pixcfg, fmt, WUFFS_BASE__PIXEL_SUBSAMPLING__NONE, w, h);
  uint64_t wl = wuffs_png__decoder__workbuf_len(dec).max_incl;
  if (wl > WUFFS_MAX_WORKBUF) {  // the harness's own cap check: a positive cap signal
    free(dec);
    return media_outcome(0, 0, 0, media_null_returns, 1);
  }
  uint8_t *work = media_rec_malloc(wl ? wl : 1), *pix = media_rec_malloc((size_t)bytes);
  if (!work || !pix) {
    free(work), free(pix), free(dec);
    return media_outcome(0, 0, 1, media_null_returns, 0);
  }
  wuffs_base__pixel_buffer pb;
  st = wuffs_base__pixel_buffer__set_from_slice(&pb, &ic.pixcfg, wuffs_base__make_slice_u8(pix, (size_t)bytes));
  if (wuffs_base__status__is_ok(&st))
    st = wuffs_png__decoder__decode_frame(dec, &pb, &src, WUFFS_BASE__PIXEL_BLEND__SRC,
                                          wuffs_base__make_slice_u8(work, wl), NULL);
  free(work);
  free(dec);
  if (!wuffs_base__status__is_ok(&st)) {
    free(pix);
    return media_outcome(0, 0, 0, media_null_returns, 0);
  }
  *out = pix;
  *outlen = (size_t)bytes;
  snprintf(meta, 48, "%ux%ux%ux8", (unsigned)w, (unsigned)h, (unsigned)bpp);
  return media_outcome(1, 0, 0, media_null_returns, 0);
}

// ------------------------------------------------------------------------------------------------ libwebp
static int webp_last_w, webp_last_h;  // geometry of the last accepted decode's buffer

// Decodes to RGBA8 under the effective VP8L limits; returns the media outcome (raster sha in h when accepted).
static int webp_track(const unsigned char *d, size_t n, char h[65], int *status) {
  WebPDecoderConfig cfg;
  strcpy(h, "-");
  *status = -1;
  media_signals_reset();
  if (n > WEBP_MAX_INPUT) return media_outcome(0, 1, 0, media_null_returns, 0);
  if (!WebPInitDecoderConfig(&cfg)) return media_outcome(0, 0, 1, media_null_returns, 0);
  *status = (int)WebPGetFeatures(d, n, &cfg.input);
  if (*status != VP8_STATUS_OK)
    return media_outcome(0, 0, *status == VP8_STATUS_OUT_OF_MEMORY, media_null_returns, media_cap_refusals);
  uint64_t w = (uint64_t)cfg.input.width, hh = (uint64_t)cfg.input.height;
  if (!w || !hh || w > WEBP_MAX_DIM || hh > WEBP_MAX_DIM || w * hh > WEBP_MAX_PIXELS || 4 * w * hh > WEBP_MAX_BYTES)
    return media_outcome(0, 1, 0, media_null_returns, 0);
  cfg.output.colorspace = MODE_RGBA;
  *status = (int)WebPDecode(d, n, &cfg);
  int ok = *status == VP8_STATUS_OK;
  if (ok) {
    sha256_hex(cfg.output.u.RGBA.rgba, (size_t)(4 * w * hh), h);
    webp_last_w = cfg.output.width, webp_last_h = cfg.output.height;  // the decoded buffer's geometry
    WebPFreeDecBuffer(&cfg.output);
  }
  return media_outcome(ok, 0, *status == VP8_STATUS_OUT_OF_MEMORY, media_null_returns, media_cap_refusals);
}

// ------------------------------------------------------------------------------------------------ drivers

static const char *note(int o) {
  if (o == MEDIA_HARNESS) harness_seen = 1;
  return media_outcome_name(o);
}

// Hashes a track's raster into hex (or leaves "-") and frees it at once, so at most one diagnostic raster is live.
static void hash_free(unsigned char *p, size_t n, char hex[65]) {
  if (p) sha256_hex(p, n, hex);
  free(p);
}

static void png_one(const char *path) {
  size_t n = 0, la = 0, ls = 0, lp = 0, le = 0, lw = 0, lm = 0;
  unsigned char *d = read_all(path, &n), *pa = NULL, *ps = NULL, *pp = NULL, *pe = NULL, *pw = NULL, *pm = NULL;
  if (!d) {
    printf("path=%s api=missing\n", path);
    harness_seen = 1;
    return;
  }
  PngIo api, scratch;
  int pal_max = -1, pal_n = -1, scored = 0;
  char ha[65] = "-", hx[65] = "-", hw[65] = "-", hm[65] = "-", wmeta[48] = "-";
  int ra = png_track(d, n, 0, &api, &pa, &la, NULL, NULL);
  hash_free(pa, la, ha);
  int rs = png_track(d, n, TRACK_STRICT, &scratch, &ps, &ls, NULL, NULL);
  hash_free(ps, ls, hx);
  int rp = png_track(d, n, TRACK_PAL_RAW, &scratch, &pp, &lp, &pal_max, &pal_n);
  hash_free(pp, lp, hx);
  int re = png_track(d, n, TRACK_END_INFO, &scratch, &pe, &le, NULL, NULL);
  hash_free(pe, le, hx);
  int rw = wuffs_track(d, n, &pw, &lw, &scored, wmeta);
  hash_free(pw, lw, hw);
  unsigned char *mv = masked_variant(d, n);
  int rm = mv ? png_track(mv, n, 0, &scratch, &pm, &lm, NULL, NULL) : MEDIA_REJECT;
  hash_free(pm, lm, hm);
  long long zout, ztail;
  int zend, zerr;
  int64_t exp = n >= 29 ? expected_bytes(be32(d + 16), be32(d + 20), d[25], d[24], d[28]) : -1;
  zlib_facts(d, n, exp, &zout, &zend, &ztail, &zerr);
  char kept[KEPT_WARNINGS * 49 + 2] = "";
  for (int k = 0; k < api.kept; k++) {
    if (k) strcat(kept, "|");
    strcat(kept, api.kept_text[k]);
  }
  if (!api.kept) strcpy(kept, "-");
  printf("path=%s api=%s api_sha=%s api_meta=%s strict=%s pal_raw=%s pal_max=%d pal_n=%d end_info=%s wuffs=%s "
         "wuffs_layout=%s wuffs_sha=%s wuffs_meta=%s api_masked=%s api_masked_sha=%s z_expected=%lld z_out=%lld z_end=%d "
         "z_tail=%lld z_err_after=%d warn_n=%lu warn_user=%lu warn_cap=%lu warn_other=%lu warn_kept=%s warn_omitted=%lu "
         "api_error=%s\n",
         path, note(ra), ha, api.meta, note(rs), note(rp), pal_max, pal_n, note(re), note(rw), scored ? "scored" : "rgba8", hw,
         wmeta, mv ? note(rm) : "-", hm, (long long)exp, zout, zend, ztail, zerr, api.warnings, api.user_limit,
         api.chunk_cap, api.other, kept, api.warnings > (unsigned long)api.kept ? api.warnings - api.kept : 0, api.error);
  free(mv), free(d);
}

// The VP8L chunk of a WebP file, found by walking the RIFF chunks inside the declared RIFF extent (a VP8X or other
// chunk may precede it): its declared size cs, the offset of its data, and the bytes from there to the end of the
// declared extent (cut to the file). All -1 when there is no VP8L chunk, or when the first image chunk is a lossy VP8
// chunk or an animation frame (so the chunk found is always the one libwebp decodes).
static void vp8l_find(const unsigned char *d, size_t n, long long *cs, long long *rest, long long *off) {
  *cs = -1, *rest = -1, *off = -1;
  if (n < 12 || memcmp(d, "RIFF", 4) || memcmp(d + 8, "WEBP", 4)) return;
  uint64_t riff = (uint64_t)d[4] | (uint64_t)d[5] << 8 | (uint64_t)d[6] << 16 | (uint64_t)d[7] << 24;
  uint64_t end = 8 + riff < n ? 8 + riff : n;
  for (uint64_t p = 12; p + 8 <= end;) {
    uint64_t sz = (uint64_t)d[p + 4] | (uint64_t)d[p + 5] << 8 | (uint64_t)d[p + 6] << 16 | (uint64_t)d[p + 7] << 24;
    if (!memcmp(d + p, "VP8L", 4)) {
      *cs = (long long)sz, *off = (long long)(p + 8), *rest = (long long)(end - (p + 8));
      return;
    }
    if (!memcmp(d + p, "VP8 ", 4) || !memcmp(d + p, "ANMF", 4)) return;  // the decoded image is not a VP8L chunk
    p += 8 + sz + (sz & 1);
  }
}

// The width and height a VP8L payload's header declares (signature 0x2f, then 14-bit width - 1 and height - 1), read
// without allocating; 0 when the span is too short or the signature is wrong.
static int vp8l_header_dims(const unsigned char *p, long long cs, uint64_t *w, uint64_t *h) {
  if (cs < 5 || p[0] != 0x2f) return 0;
  uint32_t b = (uint32_t)p[1] | (uint32_t)p[2] << 8 | (uint32_t)p[3] << 16 | (uint32_t)p[4] << 24;
  *w = 1 + (b & 0x3fff), *h = 1 + ((b >> 14) & 0x3fff);
  return 1;
}

// True when the VP8L payload at p is the one libwebp just decoded under the effective limits: its header declares
// in-limit dimensions equal to the accepted decode's geometry. Only then may a diagnostic header decode run on it.
static int vp8l_probe_ok(const unsigned char *p, long long cs) {
  uint64_t w, h;
  return vp8l_header_dims(p, cs, &w, &h) && w <= WEBP_MAX_DIM && h <= WEBP_MAX_DIM && w * h <= WEBP_MAX_PIXELS &&
         4 * w * h <= WEBP_MAX_BYTES && w == (uint64_t)webp_last_w && h == (uint64_t)webp_last_h;
}

// The file cut to its first `keep` bytes with the RIFF size rewritten to match, decoded by libwebp; returns the
// outcome name.
static const char *cut_probe(const unsigned char *d, size_t keep) {
  char ht[65];
  int stt;
  unsigned char *t = calloc(keep, 1);
  if (!t) {
    harness_seen = 1;  // a failed probe allocation is a harness failure, never a missing fact
    return "harness";
  }
  memcpy(t, d, keep);
  uint32_t riff = (uint32_t)(keep - 8);
  t[4] = (unsigned char)riff, t[5] = (unsigned char)(riff >> 8), t[6] = (unsigned char)(riff >> 16), t[7] = (unsigned char)(riff >> 24);
  const char *o = note(webp_track(t, keep, ht, &stt));
  free(t);
  return o;
}

// True when a diagnostic header decode met an allocation problem: an allocator NULL, a cap refusal (the input was
// already decoded under the same cap, so none is expected), or an out-of-memory status. Each is a harness failure.
static int probe_failed(const VP8LDecoder *dec) {
  return !dec || media_null_returns || media_cap_refusals || dec->status == VP8_STATUS_OUT_OF_MEMORY;
}

// libwebp's own count of the Huffman groups a VP8L payload uses (its header decode), or -1 when that decode fails.
// It runs only on an input libwebp already decoded under the effective limits, so its allocations are bounded by that
// decode's; an allocation problem during it is a harness failure.
static int vp8l_groups(const unsigned char *data, size_t size) {
  VP8Io io;
  VP8InitIo(&io);
  io.data = data;
  io.data_size = size;
  media_signals_reset();
  VP8LDecoder *dec = VP8LNew();
  int g = (dec && VP8LDecodeHeader(dec, &io)) ? dec->hdr.num_htree_groups : -1;
  if (probe_failed(dec)) harness_seen = 1;
  VP8LDelete(dec);
  return g;
}

static void webp_one(const char *path) {
  size_t n = 0;
  unsigned char *d = read_all(path, &n);
  if (!d) {
    printf("path=%s webp=missing\n", path);
    harness_seen = 1;
    return;
  }
  char h[65];
  int st;
  int r = webp_track(d, n, h, &st);
  char meta[48] = "-";
  if (r == MEDIA_ACCEPT) snprintf(meta, sizeof meta, "%dx%dx4x8", webp_last_w, webp_last_h);
  long long cs, rest, off;
  vp8l_find(d, n, &cs, &rest, &off);
  long long padded = cs + (cs & 1);  // the chunk with its required RIFF pad byte
  // the file ending exactly at the padded chunk end, and an odd chunk cut before its pad byte
  const char *trunc = cs >= 0 && padded < rest ? cut_probe(d, (size_t)(off + padded)) : "-";
  const char *nopad = cs >= 0 && (cs & 1) && cs < rest ? cut_probe(d, (size_t)(off + cs)) : "-";
  int groups = r == MEDIA_ACCEPT && cs >= 0 && cs <= rest && vp8l_probe_ok(d + off, cs) ? vp8l_groups(d + off, (size_t)cs) : -1;
  printf("path=%s webp=%s sha=%s meta=%s status=%d vp8l_cs=%lld vp8l_rest=%lld webp_trunc=%s webp_trunc_nopad=%s vp8l_groups=%d\n", path,
         note(r), h, meta, st, cs, rest, trunc, nopad, groups);
  free(d);
}

enum { INSPECT_OK = 0, INSPECT_SKIPPED = 1, INSPECT_HARNESS = 2 };
static FILE *inspect_out;  // where inspect_one prints its record (stdout unless a fault test redirects it)

// libwebp's own header decode of a VP8L file: the transform bitset and the main color-cache size. It runs only on a
// file libwebp decodes under the effective limits, and only on the VP8L payload that decode used; returns INSPECT_OK,
// INSPECT_SKIPPED (no such payload), or INSPECT_HARNESS.
static int inspect_one(const char *path) {
  size_t n = 0;
  unsigned char *d = read_all(path, &n);
  long long cs, rest;
  if (!d) {
    fprintf(inspect_out ? inspect_out : stdout, "path=%s inspect=missing\n", path);
    harness_seen = 1;
    return INSPECT_HARNESS;
  }
  long long off;
  vp8l_find(d, n, &cs, &rest, &off);
  if (cs < 0 || cs > rest) {
    fprintf(inspect_out ? inspect_out : stdout, "path=%s inspect=not-vp8l\n", path);
    free(d);
    return INSPECT_SKIPPED;
  }
  // Inspect only a file libwebp decodes under the effective limits, so the header decode below allocates no more
  // than that decode did.
  char h[65];
  int status, r = webp_track(d, n, h, &status);
  if (r != MEDIA_ACCEPT || !vp8l_probe_ok(d + off, cs)) {
    fprintf(inspect_out ? inspect_out : stdout, "path=%s inspect=not-decoded\n", path);
    free(d);
    if (r == MEDIA_HARNESS) harness_seen = 1;
    return r == MEDIA_HARNESS ? INSPECT_HARNESS : INSPECT_SKIPPED;
  }
  VP8Io io;
  VP8InitIo(&io);
  io.data = d + off;
  io.data_size = (size_t)cs;
  media_signals_reset();
  VP8LDecoder *dec = VP8LNew();
  if (!dec || !VP8LDecodeHeader(dec, &io)) fprintf(inspect_out ? inspect_out : stdout, "path=%s inspect=header-rejected\n", path);
  else {
    // The longest main-image code: a root entry that points to a second-level table carries the root bits plus that
    // table's bits, which is the longest code below it.
    int maxlen = 0;
    for (int g = 0; g < dec->hdr.num_htree_groups; g++)
      for (int t = 0; t < HUFFMAN_CODES_PER_META_CODE; t++)
        for (int i = 0; i < (1 << HUFFMAN_TABLE_BITS); i++)
          if (dec->hdr.htree_groups[g].htrees[t][i].bits > maxlen) maxlen = dec->hdr.htree_groups[g].htrees[t][i].bits;
    fprintf(inspect_out ? inspect_out : stdout, "path=%s inspect=ok transforms=%u cache=%d maxlen=%d groups=%d\n", path, dec->transforms_seen,
           dec->hdr.color_cache_size, maxlen, dec->hdr.num_htree_groups);
  }
  int failed = probe_failed(dec);
  if (failed) harness_seen = 1;
  VP8LDelete(dec);
  free(d);
  return failed ? INSPECT_HARNESS : INSPECT_OK;
}

#ifndef MEDIA_FAULT_BUILD
// ------------------------------------------------------------------------------------------------ libjpeg-turbo
typedef struct {
  struct jpeg_error_mgr pub;
  jmp_buf jb;
  unsigned long warnings;
  int first_warn;
  char error[96];
} JpegOracleErr;

typedef struct {
  struct jpeg_decompress_struct cinfo;
  JpegOracleErr je;
  unsigned char *pix;
  int over_limit;
} JpegOracleState;

static void jora_error(j_common_ptr cinfo) {
  JpegOracleErr *je = (JpegOracleErr *)cinfo->err;
  char buf[JMSG_LENGTH_MAX];
  (*cinfo->err->format_message)(cinfo, buf);
  field_text(buf, je->error, sizeof je->error);
  longjmp(je->jb, 1);
}

static void jora_emit(j_common_ptr cinfo, int msg_level) {
  if (msg_level < 0) {
    JpegOracleErr *je = (JpegOracleErr *)cinfo->err;
    if (!je->warnings) je->first_warn = cinfo->err->msg_code;
    je->warnings++;
  }
}

static void jpeg_one(const char *path) {
  size_t n = 0;
  unsigned char *d = read_all(path, &n);
  if (!d) {
    printf("path=%s jpeg=missing\n", path);
    harness_seen = 1;
    return;
  }
  JpegOracleState *st = (JpegOracleState *)calloc(1, sizeof *st);
  if (!st) {
    free(d);
    printf("path=%s jpeg=harness\n", path);
    harness_seen = 1;
    return;
  }
  strcpy(st->je.error, "-");
  st->cinfo.err = jpeg_std_error(&st->je.pub);
  st->je.pub.error_exit = jora_error;
  st->je.pub.emit_message = jora_emit;
  media_signals_reset();
  char sha[65] = "-", meta[48] = "-";
  int outcome = MEDIA_REJECT;
  if (setjmp(st->je.jb)) {
    jpeg_destroy_decompress(&st->cinfo);
    free(st->pix);
    st->pix = NULL;
    outcome = media_outcome(0, st->over_limit, oom_message(st->je.error), media_null_returns, 0);
  } else {
    jpeg_create_decompress(&st->cinfo);
    jpeg_mem_src(&st->cinfo, d, (unsigned long)n);
    if (jpeg_read_header(&st->cinfo, TRUE) != JPEG_HEADER_OK) {
      jpeg_destroy_decompress(&st->cinfo);
      outcome = media_outcome(0, 0, 0, media_null_returns, 0);
    } else {
      st->cinfo.dct_method = JDCT_ISLOW;
      st->cinfo.do_fancy_upsampling = TRUE;
      st->cinfo.do_block_smoothing = FALSE;
      st->cinfo.scale_num = 1;
      st->cinfo.scale_denom = 1;
      if (st->cinfo.jpeg_color_space == JCS_GRAYSCALE) st->cinfo.out_color_space = JCS_GRAYSCALE;
      else if (st->cinfo.jpeg_color_space == JCS_CMYK || st->cinfo.jpeg_color_space == JCS_YCCK)
        st->cinfo.out_color_space = JCS_CMYK;
      else st->cinfo.out_color_space = JCS_RGB;
      jpeg_calc_output_dimensions(&st->cinfo);
      uint64_t w = st->cinfo.output_width, h = st->cinfo.output_height, ch = (uint64_t)st->cinfo.output_components;
      if (!w || !h || w > PNG_MAX_DIM || h > PNG_MAX_DIM || w * h > PNG_MAX_PIXELS || w * h * ch > PNG_MAX_BYTES) {
        st->over_limit = 1;
        jpeg_destroy_decompress(&st->cinfo);
        outcome = media_outcome(0, 1, 0, media_null_returns, 0);
      } else {
        jpeg_start_decompress(&st->cinfo);
        size_t rb = (size_t)(w * ch);
        size_t tot = rb * (size_t)h;
        st->pix = media_rec_malloc(tot ? tot : 1);
        if (!st->pix) {
          jpeg_destroy_decompress(&st->cinfo);
          outcome = media_outcome(0, 0, 1, media_null_returns, 0);
        } else {
          while (st->cinfo.output_scanline < st->cinfo.output_height) {
            JSAMPROW row = st->pix + (size_t)st->cinfo.output_scanline * rb;
            jpeg_read_scanlines(&st->cinfo, &row, 1);
          }
          if (st->cinfo.out_color_space == JCS_CMYK && st->cinfo.saw_Adobe_marker) {
            for (size_t i = 0; i < tot; i++) st->pix[i] = (unsigned char)(255 - st->pix[i]);
          }
          jpeg_finish_decompress(&st->cinfo);
          sha256_hex(st->pix, tot, sha);
          snprintf(meta, sizeof meta, "%ux%ux%dx8", (unsigned)w, (unsigned)h, (int)ch);
          jpeg_destroy_decompress(&st->cinfo);
          free(st->pix);
          st->pix = NULL;
          outcome = media_outcome(1, 0, 0, media_null_returns, 0);
        }
      }
    }
  }
  printf("path=%s jpeg=%s sha=%s meta=%s warn_n=%lu warn_code=%d error=%s\n", path, note(outcome), sha, meta,
         st->je.warnings, st->je.first_warn, st->je.error);
  free(st);
  free(d);
}
#endif

#ifndef ORACLE_NO_MAIN
int main(int argc, char **argv) {
  if (argc != 3 ||
      (strcmp(argv[1], "png") && strcmp(argv[1], "webp") && strcmp(argv[1], "vp8l-inspect") && strcmp(argv[1], "jpeg"))) {
    fprintf(stderr, "usage: oracle png|webp|vp8l-inspect|jpeg <list-file>\n");
    return 2;
  }
  FILE *l = fopen(argv[2], "r");
  if (!l) return 2;
  char line[4096];
  while (fgets(line, sizeof line, l)) {
    size_t k = strlen(line);
    while (k && (line[k - 1] == '\n' || line[k - 1] == '\r')) line[--k] = 0;
    if (!k) continue;
    if (!strcmp(argv[1], "png")) png_one(line);
    else if (!strcmp(argv[1], "webp")) webp_one(line);
    else if (!strcmp(argv[1], "jpeg")) jpeg_one(line);
    else inspect_one(line);
  }
  fclose(l);
  if (harness_seen) {
    fprintf(stderr, "oracle: a harness failure (allocator NULL, unexplained out-of-memory, or missing input) was recorded\n");
    return 3;
  }
  return 0;
}
#endif
