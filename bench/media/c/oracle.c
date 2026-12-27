// bench/media/c/oracle.c -- the C boundary of the mobile media oracle (design Sections 7.4 and 9.1).
//
// bench/media/oracle_core.aln decides everything: parsing, limits, outcome classification, warning tags, digests,
// the zlib facts, the libwebp track and the printed records. Four sequences stay here because each one needs a C
// compiler. libpng and libjpeg-turbo report fatal errors by longjmp, so one live C frame has to own each decode from
// setjmp to destroy; Wuffs ships as a single C file; and the VP8L header probe reads libwebp's internal structs.
// When a sequence reaches a decision it calls the Alien plan for that decision, and never while a longjmp could cross
// an Alien frame: the plans run between library calls, and the warning classifier runs inside a callback that only
// ever returns normally.
//
// Results come back in flat blocks whose offsets the assertions below pin, together with every field of the public
// zlib and libwebp structs that oracle_core.aln touches through typed FFI. A library upgrade that moves a field
// therefore fails this build instead of quietly reading the wrong bytes. Diagnostics are copied raw and truncated to
// the field width; the Alien side makes them printable.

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
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#ifndef MEDIA_FAULT_BUILD
#include <jpeglib.h>
#endif
#include <webp/decode.h>
#include <zlib.h>

#include "alloc_hooks.h"
#include "src/dec/vp8i_dec.h"
#include "src/dec/vp8li_dec.h"

#define KEPT_WARNINGS 16

// One track's raw result. Fields a given library doesn't produce stay zero, and pal_max and pal_n start at -1
// because that's what a track which never expanded a palette reports.
typedef struct {
  unsigned char *raster;
  int64_t raster_len, decoded, over_limit, row_mismatch, cap_signal, terminal_oom, state_failed;
  int64_t w, h, channels, bit_depth, pal_max, pal_n;
  int64_t warnings, user_limit, chunk_cap, other, kept, first_warn;
  char error[96];
  char kept_text[KEPT_WARNINGS][48];
} OracleResult;

typedef struct {
  int64_t present, header_ok, oom, groups, transforms, cache, maxlen;
} Vp8lProbe;

_Static_assert(sizeof(OracleResult) == 1024, "result block size");
_Static_assert(offsetof(OracleResult, raster) == 0 && offsetof(OracleResult, raster_len) == 8, "raster offsets");
_Static_assert(offsetof(OracleResult, decoded) == 16 && offsetof(OracleResult, over_limit) == 24, "outcome offsets");
_Static_assert(offsetof(OracleResult, row_mismatch) == 32 && offsetof(OracleResult, cap_signal) == 40, "flag offsets");
_Static_assert(offsetof(OracleResult, terminal_oom) == 48 && offsetof(OracleResult, state_failed) == 56, "failure offsets");
_Static_assert(offsetof(OracleResult, w) == 64 && offsetof(OracleResult, h) == 72, "geometry offsets");
_Static_assert(offsetof(OracleResult, channels) == 80 && offsetof(OracleResult, bit_depth) == 88, "layout offsets");
_Static_assert(offsetof(OracleResult, pal_max) == 96 && offsetof(OracleResult, pal_n) == 104, "palette offsets");
_Static_assert(offsetof(OracleResult, warnings) == 112 && offsetof(OracleResult, user_limit) == 120, "warning offsets");
_Static_assert(offsetof(OracleResult, chunk_cap) == 128 && offsetof(OracleResult, other) == 136, "warning tag offsets");
_Static_assert(offsetof(OracleResult, kept) == 144 && offsetof(OracleResult, first_warn) == 152, "warning count offsets");
_Static_assert(offsetof(OracleResult, error) == 160 && offsetof(OracleResult, kept_text) == 256, "text offsets");
_Static_assert(sizeof(((OracleResult *)0)->error) == 96, "error text width");
_Static_assert(sizeof(((OracleResult *)0)->kept_text[0]) == 48, "kept warning row stride");
_Static_assert(sizeof(((OracleResult *)0)->kept_text) == 16 * 48, "kept warning block");
_Static_assert(sizeof(Vp8lProbe) == 56 && offsetof(Vp8lProbe, present) == 0, "probe presence");
_Static_assert(offsetof(Vp8lProbe, header_ok) == 8 && offsetof(Vp8lProbe, oom) == 16, "probe outcome offsets");
_Static_assert(offsetof(Vp8lProbe, groups) == 24 && offsetof(Vp8lProbe, transforms) == 32, "probe group offsets");
_Static_assert(offsetof(Vp8lProbe, cache) == 40 && offsetof(Vp8lProbe, maxlen) == 48, "probe label offsets");

// The public layouts oracle_core.aln addresses directly, plus the constants it hard-codes.
_Static_assert(sizeof(z_stream) == 112 && offsetof(z_stream, next_in) == 0, "z_stream input");
_Static_assert(offsetof(z_stream, avail_in) == 8 && offsetof(z_stream, next_out) == 24, "z_stream window");
_Static_assert(offsetof(z_stream, avail_out) == 32, "z_stream output");
_Static_assert(sizeof(((z_stream *)0)->avail_in) == 4 && sizeof(((z_stream *)0)->avail_out) == 4, "z_stream counts");
_Static_assert(Z_OK == 0 && Z_STREAM_END == 1 && Z_NEED_DICT == 2 && Z_NO_FLUSH == 0, "zlib statuses");
_Static_assert(Z_DATA_ERROR == -3 && Z_MEM_ERROR == -4 && Z_BUF_ERROR == -5, "zlib errors");
_Static_assert(sizeof(WebPDecoderConfig) == 240 && offsetof(WebPDecoderConfig, input) == 0, "WebP config");
_Static_assert(offsetof(WebPDecoderConfig, output) == 40, "WebP output");
_Static_assert(sizeof(WebPBitstreamFeatures) == 40 && sizeof(WebPDecBuffer) == 120, "WebP feature and buffer sizes");
_Static_assert(sizeof(WebPRGBABuffer) == 24, "WebP RGBA buffer size");
_Static_assert(offsetof(WebPBitstreamFeatures, width) == 0 && offsetof(WebPBitstreamFeatures, height) == 4, "WebP features");
_Static_assert(offsetof(WebPDecBuffer, colorspace) == 0 && offsetof(WebPDecBuffer, width) == 4, "WebP buffer");
_Static_assert(offsetof(WebPDecBuffer, height) == 8 && offsetof(WebPDecBuffer, u) == 16, "WebP raster");
_Static_assert(offsetof(WebPRGBABuffer, rgba) == 0 && MODE_RGBA == 1, "WebP RGBA");
_Static_assert(VP8_STATUS_OK == 0 && VP8_STATUS_OUT_OF_MEMORY == 1, "WebP statuses");
_Static_assert(WEBP_DECODER_ABI_VERSION == 528, "WebP decoder ABI version");
_Static_assert(PNG_COLOR_TYPE_GRAY == 0 && PNG_COLOR_TYPE_RGB == 2 && PNG_COLOR_TYPE_PALETTE == 3, "PNG color types");
_Static_assert(PNG_COLOR_TYPE_GRAY_ALPHA == 4 && PNG_COLOR_TYPE_RGBA == 6, "PNG alpha color types");

// The decisions, which live in oracle_core.aln.
int64_t media_oracle_warn_tag(const char *m, int64_t nulls);
int64_t media_oracle_png_plan(int64_t w, int64_t h, int64_t ct, int64_t bd, int64_t trns, int64_t flags,
                              int64_t max_bytes, int64_t *out);
int64_t media_oracle_wuffs_plan(int64_t w, int64_t h, int64_t bpp, int64_t alien_bytes, int64_t max_bytes, int64_t *out);
int64_t media_oracle_workbuf_over(uint64_t n);
int64_t media_oracle_jpeg_colorspace(int64_t cs);
int64_t media_oracle_jpeg_limit(int64_t w, int64_t h, int64_t ch);

static void result_init(OracleResult *r) {
  memset(r, 0, sizeof *r);
  r->pal_max = -1;
  r->pal_n = -1;
}

// Copies a diagnostic raw, truncated so the field the Alien side prints holds exactly what it held before.
static void copy_text(const char *m, char *out, size_t cap) {
  size_t i = 0;
  for (; m[i] && i + 1 < cap; i++) out[i] = m[i];
  out[i] = 0;
}

// ------------------------------------------------------------------------------------------------ libpng
typedef struct {
  const unsigned char *d;
  size_t n, pos;
  OracleResult *r;
} PngIo;

enum { TRACK_STRICT = 1, TRACK_PAL_RAW = 2, TRACK_END_INFO = 4 };

static png_voidp rec_malloc(png_structp p, png_alloc_size_t n) {
  (void)p;
  return media_rec_malloc(n);
}

static void rec_free(png_structp p, png_voidp q) {
  (void)p;
  free(q);
}

// Tags and keeps at most KEPT_WARNINGS warnings; the counts stay exact because the classifier sees every one.
static void on_warning(png_structp p, png_const_charp m) {
  OracleResult *r = ((PngIo *)png_get_error_ptr(p))->r;
  int64_t tag = media_oracle_warn_tag(m, (int64_t)media_null_returns);
  r->warnings++;
  if (tag == 1) r->user_limit++;
  else if (tag == 2) r->chunk_cap++;
  else r->other++;
  if (r->kept < KEPT_WARNINGS) copy_text(m, r->kept_text[r->kept++], sizeof r->kept_text[0]);
}

static void on_error(png_structp p, png_const_charp m) {
  copy_text(m, ((PngIo *)png_get_error_ptr(p))->r->error, sizeof ((PngIo *)0)->r->error);
  png_longjmp(p, 1);
}

static void mem_read(png_structp png, png_bytep out, png_size_t len) {
  PngIo *m = png_get_io_ptr(png);
  if (len > m->n - m->pos) png_error(png, "unexpected end of data");
  memcpy(out, m->d + m->pos, len);
  m->pos += len;
}

// Decodes one libpng track under the setjmp frame its fatal errors need. The plan decides the expansion, the row
// size and the limit; when libpng's own row size differs from that prediction the harness is wrong, not the file.
void media_oracle_png(const unsigned char *d, uint64_t n, int64_t flags, uint64_t chunk_max, int64_t max_bytes, int64_t max_dim,
                      OracleResult *r) {
  result_init(r);
  PngIo *io = malloc(sizeof *io);  // heap, not automatic: callbacks change it after setjmp
  if (!io) {
    r->terminal_oom = 1;
    return;
  }
  *io = (PngIo){d, (size_t)n, 0, r};
  media_signals_reset();
  volatile int over_limit = 0, row_mismatch = 0;
  png_structp png = png_create_read_struct_2(PNG_LIBPNG_VER_STRING, io, on_error, on_warning, NULL, rec_malloc, rec_free);
  if (!png) {
    free(io);
    r->terminal_oom = 1;
    return;
  }
  png_infop info = png_create_info_struct(png);
  unsigned char *volatile pix = NULL;
  png_bytep *volatile rows = NULL;
  if (!info || setjmp(png_jmpbuf(png))) {
    png_destroy_read_struct(&png, info ? &info : NULL, NULL);
    free(pix);
    free(rows);
    r->over_limit = over_limit;
    r->row_mismatch = row_mismatch;
    free(io);
    return;
  }
  png_set_read_fn(png, io, mem_read);
  png_set_user_limits(png, (png_uint_32)max_dim, (png_uint_32)max_dim);
  png_set_chunk_malloc_max(png, (png_alloc_size_t)chunk_max);
  png_set_chunk_cache_max(png, MEDIA_PNG_CHUNK_CACHE);
  if (flags & TRACK_STRICT) png_set_crc_action(png, PNG_CRC_ERROR_QUIT, PNG_CRC_ERROR_QUIT);
  png_read_info(png, info);
  int ct = png_get_color_type(png, info), bd = png_get_bit_depth(png, info);
  int trns = png_get_valid(png, info, PNG_INFO_tRNS) != 0;
  png_uint_32 w = png_get_image_width(png, info), h = png_get_image_height(png, info);
  int64_t plan[4] = {0};
  media_oracle_png_plan(w, h, ct, bd, trns, flags, max_bytes, plan);
  int64_t ch = plan[0];
  uint64_t rb = (uint64_t)plan[1];
  if (plan[2]) {
    over_limit = 1;
    png_error(png, "over the effective raster limits");
  }
  if (plan[3] & 1) png_set_packing(png);
  if (plan[3] & 2) png_set_palette_to_rgb(png);
  if (plan[3] & 4) png_set_expand_gray_1_2_4_to_8(png);
  if (plan[3] & 8) png_set_tRNS_to_alpha(png);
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
  if ((flags & TRACK_PAL_RAW) && ct == PNG_COLOR_TYPE_PALETTE) {
    png_colorp plte;
    int np = 0, mx = 0;
    png_get_PLTE(png, info, &plte, &np);
    for (uint64_t i = 0; i < rb * h; i++) mx = pix[i] > mx ? pix[i] : mx;
    r->pal_max = mx;
    r->pal_n = np;
  }
  png_destroy_read_struct(&png, &info, NULL);
  free(rows);
  r->raster = pix;
  r->raster_len = (int64_t)(rb * h);
  r->decoded = 1;
  r->w = w, r->h = h, r->channels = ch, r->bit_depth = bd;
  free(io);
}

// ------------------------------------------------------------------------------------------------ Wuffs
// Decodes in the layout the Alien side chose (0 RGBA8, 1 gray, 2 RGB). Its plan applies the effective limits once
// Wuffs has read the header, and a work buffer past the harness cap comes back as a positive cap signal.
void media_oracle_wuffs(const unsigned char *d, uint64_t n, int64_t fmt_code, int64_t bpp, int64_t alien_bytes,
                        int64_t max_bytes, OracleResult *r) {
  result_init(r);
  media_signals_reset();
  uint32_t fmt = fmt_code == 1 ? WUFFS_BASE__PIXEL_FORMAT__Y
                 : fmt_code == 2 ? WUFFS_BASE__PIXEL_FORMAT__RGB : WUFFS_BASE__PIXEL_FORMAT__RGBA_NONPREMUL;
  wuffs_png__decoder *dec = media_rec_malloc(sizeof__wuffs_png__decoder());
  if (!dec) {
    r->terminal_oom = 1;
    return;
  }
  wuffs_base__status st = wuffs_png__decoder__initialize(dec, sizeof__wuffs_png__decoder(), WUFFS_VERSION,
                                                         WUFFS_INITIALIZE__LEAVE_INTERNAL_BUFFERS_UNINITIALIZED);
  wuffs_base__image_config ic;
  wuffs_base__io_buffer src = wuffs_base__ptr_u8__reader((uint8_t *)d, (size_t)n, true);
  if (wuffs_base__status__is_ok(&st)) st = wuffs_png__decoder__decode_image_config(dec, &ic, &src);
  if (!wuffs_base__status__is_ok(&st)) {
    free(dec);
    return;
  }
  uint32_t w = wuffs_base__pixel_config__width(&ic.pixcfg), h = wuffs_base__pixel_config__height(&ic.pixcfg);
  int64_t plan[2] = {0};
  media_oracle_wuffs_plan(w, h, bpp, alien_bytes, max_bytes, plan);
  uint64_t bytes = (uint64_t)plan[0];
  if (plan[1]) {
    free(dec);
    r->over_limit = 1;
    return;
  }
  wuffs_base__pixel_config__set(&ic.pixcfg, fmt, WUFFS_BASE__PIXEL_SUBSAMPLING__NONE, w, h);
  uint64_t wl = wuffs_png__decoder__workbuf_len(dec).max_incl;
  if (media_oracle_workbuf_over(wl)) {
    free(dec);
    r->cap_signal = 1;
    return;
  }
  uint8_t *work = media_rec_malloc(wl ? wl : 1), *pix = media_rec_malloc((size_t)bytes);
  if (!work || !pix) {
    free(work), free(pix), free(dec);
    r->terminal_oom = 1;
    return;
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
    return;
  }
  r->raster = pix;
  r->raster_len = (int64_t)bytes;
  r->decoded = 1;
  r->w = w, r->h = h;
}

// ------------------------------------------------------------------------------------------------ libwebp internals
// libwebp's own VP8L header decode. Detail also reads the labels: the transform bitset, the main color-cache size
// and the longest code, where a root entry that points at a second-level table carries the longest code below it.
// The Alien side only calls this on a payload libwebp already decoded under the same limits.
void media_oracle_vp8l_probe(const unsigned char *data, uint64_t size, int64_t detail, Vp8lProbe *r) {
  memset(r, 0, sizeof *r);
  VP8Io io;
  VP8InitIo(&io);
  io.data = data;
  io.data_size = (size_t)size;
  media_signals_reset();
  VP8LDecoder *dec = VP8LNew();
  r->present = dec != NULL;
  if (dec && VP8LDecodeHeader(dec, &io)) {
    r->header_ok = 1;
    r->groups = dec->hdr.num_htree_groups;
    if (detail) {
      int maxlen = 0;
      for (int g = 0; g < dec->hdr.num_htree_groups; g++)
        for (int t = 0; t < HUFFMAN_CODES_PER_META_CODE; t++)
          for (int i = 0; i < (1 << HUFFMAN_TABLE_BITS); i++)
            if (dec->hdr.htree_groups[g].htrees[t][i].bits > maxlen) maxlen = dec->hdr.htree_groups[g].htrees[t][i].bits;
      r->transforms = dec->transforms_seen;
      r->cache = dec->hdr.color_cache_size;
      r->maxlen = maxlen;
    }
  }
  r->oom = dec && dec->status == VP8_STATUS_OUT_OF_MEMORY;
  VP8LDelete(dec);
}

#ifndef MEDIA_FAULT_BUILD
// ------------------------------------------------------------------------------------------------ libjpeg-turbo
_Static_assert(JCS_GRAYSCALE == 1 && JCS_RGB == 2 && JCS_CMYK == 4 && JCS_YCCK == 5, "JPEG color spaces");

typedef struct {
  struct jpeg_error_mgr pub;
  jmp_buf jb;
  OracleResult *r;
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
  copy_text(buf, je->r->error, sizeof je->r->error);
  longjmp(je->jb, 1);
}

static void jora_emit(j_common_ptr cinfo, int msg_level) {
  if (msg_level < 0) {
    OracleResult *r = ((JpegOracleErr *)cinfo->err)->r;
    if (!r->warnings) r->first_warn = cinfo->err->msg_code;
    r->warnings++;
  }
}

// Decodes one JPEG under the setjmp frame its fatal errors need. The raster only reaches the result when the whole
// decode finished, because a file that fails while finishing has no digest to report.
void media_oracle_jpeg(const unsigned char *d, uint64_t n, OracleResult *r) {
  result_init(r);
  JpegOracleState *st = calloc(1, sizeof *st);
  if (!st) {
    r->state_failed = 1;
    return;
  }
  st->je.r = r;
  st->cinfo.err = jpeg_std_error(&st->je.pub);
  st->je.pub.error_exit = jora_error;
  st->je.pub.emit_message = jora_emit;
  media_signals_reset();
  if (setjmp(st->je.jb)) {
    jpeg_destroy_decompress(&st->cinfo);
    free(st->pix);
    r->over_limit = st->over_limit;
    free(st);
    return;
  }
  jpeg_create_decompress(&st->cinfo);
  jpeg_mem_src(&st->cinfo, d, (unsigned long)n);
  if (jpeg_read_header(&st->cinfo, TRUE) != JPEG_HEADER_OK) {
    jpeg_destroy_decompress(&st->cinfo);
    free(st);
    return;
  }
  st->cinfo.dct_method = JDCT_ISLOW;
  st->cinfo.do_fancy_upsampling = TRUE;
  st->cinfo.do_block_smoothing = FALSE;
  st->cinfo.scale_num = 1;
  st->cinfo.scale_denom = 1;
  st->cinfo.out_color_space = (J_COLOR_SPACE)media_oracle_jpeg_colorspace(st->cinfo.jpeg_color_space);
  jpeg_calc_output_dimensions(&st->cinfo);
  uint64_t w = st->cinfo.output_width, h = st->cinfo.output_height, ch = (uint64_t)st->cinfo.output_components;
  if (media_oracle_jpeg_limit((int64_t)w, (int64_t)h, (int64_t)ch)) {
    st->over_limit = 1;
    jpeg_destroy_decompress(&st->cinfo);
    r->over_limit = 1;
    free(st);
    return;
  }
  jpeg_start_decompress(&st->cinfo);
  size_t rb = (size_t)(w * ch), tot = rb * (size_t)h;
  st->pix = media_rec_malloc(tot ? tot : 1);
  if (!st->pix) {
    jpeg_destroy_decompress(&st->cinfo);
    r->terminal_oom = 1;
    free(st);
    return;
  }
  while (st->cinfo.output_scanline < st->cinfo.output_height) {
    JSAMPROW row = st->pix + (size_t)st->cinfo.output_scanline * rb;
    jpeg_read_scanlines(&st->cinfo, &row, 1);
  }
  if (st->cinfo.out_color_space == JCS_CMYK && st->cinfo.saw_Adobe_marker)
    for (size_t i = 0; i < tot; i++) st->pix[i] = (unsigned char)(255 - st->pix[i]);
  jpeg_finish_decompress(&st->cinfo);
  jpeg_destroy_decompress(&st->cinfo);
  r->raster = st->pix;
  r->raster_len = (int64_t)tot;
  r->decoded = 1;
  r->w = (int64_t)w, r->h = (int64_t)h, r->channels = (int64_t)ch;
  free(st);
}
#else
// The fault build links no libjpeg and its driver never asks for a JPEG, but the shared Alien module still names it.
void media_oracle_jpeg(const unsigned char *d, uint64_t n, OracleResult *r) {
  (void)d, (void)n;
  result_init(r);
  r->state_failed = 1;
}
#endif
