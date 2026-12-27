// bench/media/c/media_arms.c -- what the pinned libpng, libwebp and libjpeg-turbo arms (bench/media/media_arms.aln)
// still need a C compiler for (design Section 9).
//
// media_arms.aln parses the arguments, reads every file, checks the limits that fall outside the timer, builds all
// of the fixtures, evaluates the JPEG encodes, and reports the samples. This file keeps three things:
//
// - The timed decode and encode loops, together with the codec sequences they time. Each media_time_* function runs
//   the arm's untimed warm-up, writes its optional output, allocates the samples, and only then times the
//   repetitions, in exactly the order the C program did, because moving the output write or the samples allocation
//   across that boundary would change the allocator state the repetitions start from. The decoder limits below
//   fall inside the timer, so they stay here too.
// - libpng's setjmp sequences that the timed loops do not already cover: the explicit fixture writer and the flat
//   image, which is written row by row so its raster never exists in this process.
// - The static inline functions and macros that are not symbols Alien can call, libjpeg-turbo's SIMD probes, and
//   printf's exact fixed-point rounding for the JPEG evaluation.
//
// Decodes apply Alien's effective limits before any allocation sized by the image: PNG 16384 x 16384, 268,435,456
// pixels, 1 GiB (libpng from IHDR and tRNS after png_read_info, with the predicted row size asserted after
// png_read_update_info); VP8L 16384 x 16384, 8,388,608 pixels, 32 MiB, 64 MiB of input (from WebPGetFeatures).
// Every allocation goes through bench/media/c/alloc_hooks.c (libpng callbacks, the patched libwebp, the harness), and
// every timed decode must classify as an acceptance under its precedence; anything else aborts the run. Failures
// end the process here with the messages the C program had, so a library refusal never reads as out of memory.
// A libpng write warning is the exception: it travels back as a value, because the fixture must not be written.
// golden_abi.aln and golden_build.aln check the offsets, constants and prototypes media_arms.aln uses against these
// headers at build time.

#define _POSIX_C_SOURCE 200809L
#include <png.h>
#include <setjmp.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <jpeglib.h>
#include <jerror.h>
#include <webp/decode.h>
#include <webp/encode.h>

#include "alloc_hooks.h"

#define MAX_DIM 16384u
#define MAX_PIXELS 268435456ull
#define MAX_BYTES 1073741824ull
#define WEBP_MAX_PIXELS 8388608ull
#define WEBP_MAX_BYTES 33554432ull
#define WEBP_MAX_INPUT 67108864ull

static uint64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static void die(const char *m) {
  fprintf(stderr, "media_arms: %s\n", m);
  exit(2);
}

static void *xmalloc(size_t n) {
  void *p = malloc(n ? n : 1);
  if (!p) die("out of memory");
  return p;
}

static void write_file(const char *p, const void *b, size_t n) {
  FILE *f = fopen(p, "wb");
  if (!f || fwrite(b, 1, n, f) != n || fclose(f)) die(p);
}

static char meta[64] = "-";  // WxHxCHANNELSxDEPTH of the last decode, for the parity check

// ------------------------------------------------------------------------------------------------ libpng
typedef struct {
  const unsigned char *d;
  size_t n, pos;
} MemR;

typedef struct {
  unsigned char *d;
  size_t n, cap;
} MemW;

static unsigned long png_warnings;
static char png_write_warning[256];

// Records libpng's first write warning instead of printing it and carrying on, which is what the C program did. A
// warning can mean libpng quietly dropped something, so a fixture that drew one must not be written at all. The
// sequence finishes first, so cleanup stays simple, and the caller then refuses its output.
static void on_write_warning(png_structp p, png_const_charp m) {
  (void)p;
  if (!png_write_warning[0]) {
    strncpy(png_write_warning, m, sizeof png_write_warning - 1);
    png_write_warning[sizeof png_write_warning - 1] = 0;
  }
}

static png_voidp rec_malloc(png_structp p, png_alloc_size_t n) {
  (void)p;
  return media_rec_malloc(n);
}

static void rec_free(png_structp p, png_voidp q) {
  (void)p;
  free(q);
}

static void on_warning(png_structp p, png_const_charp m) {
  (void)p;
  (void)m;
  png_warnings++;
}

static void on_error(png_structp p, png_const_charp m) {
  (void)m;
  png_longjmp(p, 1);
}

static void mem_read(png_structp png, png_bytep out, png_size_t len) {
  MemR *m = png_get_io_ptr(png);
  if (len > m->n - m->pos) png_error(png, "unexpected end of data");
  memcpy(out, m->d + m->pos, len);
  m->pos += len;
}

static void mem_write(png_structp png, png_bytep in, png_size_t len) {
  MemW *m = png_get_io_ptr(png);
  if (len > m->cap - m->n) {
    size_t cap = (m->n + len) * 2;
    unsigned char *d = realloc(m->d, cap);
    if (!d) png_error(png, "out of memory");
    m->d = d, m->cap = cap;
  }
  memcpy(m->d + m->n, in, len);
  m->n += len;
}

static void mem_flush(png_structp png) { (void)png; }

// Output bytes per row after the arm's transforms, predicted from IHDR and tRNS; 0 when over the limits.
static size_t predict_rowbytes(png_structp png, png_infop info, png_uint_32 *w, png_uint_32 *h) {
  int ct = png_get_color_type(png, info), bd = png_get_bit_depth(png, info);
  int trns = png_get_valid(png, info, PNG_INFO_tRNS) != 0;
  *w = png_get_image_width(png, info);
  *h = png_get_image_height(png, info);
  int ch = ct == PNG_COLOR_TYPE_GRAY ? 1 : ct == PNG_COLOR_TYPE_GRAY_ALPHA ? 2 : ct == PNG_COLOR_TYPE_RGB ? 3
           : ct == PNG_COLOR_TYPE_RGBA ? 4 : 3;
  if (trns && (ct == PNG_COLOR_TYPE_GRAY || ct == PNG_COLOR_TYPE_RGB || ct == PNG_COLOR_TYPE_PALETTE)) ch++;
  uint64_t bytes_per_sample = bd == 16 ? 2 : 1;
  uint64_t rb = (uint64_t)*w * (uint64_t)ch * bytes_per_sample;
  if (*w == 0 || *h == 0 || *w > MAX_DIM || *h > MAX_DIM) return 0;
  if ((uint64_t)*w * *h > MAX_PIXELS || rb * *h > MAX_BYTES) return 0;
  return (size_t)rb;
}

// Decodes into Alien's layout: palette to RGB(A), gray below 8 bits scaled to 8 bits, tRNS to alpha, 16-bit kept
// big-endian. Returns the raster (caller frees) or NULL with *why set.
static unsigned char *png_dec(const unsigned char *d, size_t n, size_t *outlen, const char **why) {
  png_structp png = png_create_read_struct_2(PNG_LIBPNG_VER_STRING, NULL, on_error, on_warning, NULL, rec_malloc,
                                             rec_free);
  if (!png) {
    *why = "png_create_read_struct_2 failed";
    return NULL;
  }
  png_infop info = png_create_info_struct(png);
  unsigned char *volatile pix = NULL;
  png_bytep *volatile rows = NULL;
  if (!info || setjmp(png_jmpbuf(png))) {
    png_destroy_read_struct(&png, info ? &info : NULL, NULL);
    free(pix);
    free(rows);
    *why = "libpng error";
    return NULL;
  }
  MemR m = {d, n, 0};
  png_set_read_fn(png, &m, mem_read);
  png_set_user_limits(png, MAX_DIM, MAX_DIM);
  png_set_chunk_malloc_max(png, MEDIA_PNG_CHUNK_MAX);
  png_set_chunk_cache_max(png, MEDIA_PNG_CHUNK_CACHE);
  png_read_info(png, info);
  png_uint_32 w, h;
  size_t rb = predict_rowbytes(png, info, &w, &h);
  if (!rb) {
    png_destroy_read_struct(&png, &info, NULL);
    *why = "over the raster limits";
    return NULL;
  }
  int ct = png_get_color_type(png, info), bd = png_get_bit_depth(png, info);
  if (ct == PNG_COLOR_TYPE_PALETTE) png_set_palette_to_rgb(png);
  if (ct == PNG_COLOR_TYPE_GRAY && bd < 8) png_set_expand_gray_1_2_4_to_8(png);
  if (png_get_valid(png, info, PNG_INFO_tRNS)) png_set_tRNS_to_alpha(png);
  (void)png_set_interlace_handling(png);
  png_read_update_info(png, info);
  if (png_get_rowbytes(png, info) != rb) png_error(png, "row size differs from the preflight prediction");
  pix = rec_malloc(png, rb * h);
  rows = rec_malloc(png, sizeof(png_bytep) * h);
  if (!pix || !rows) png_error(png, "harness allocation failed");
  for (png_uint_32 y = 0; y < h; y++) rows[y] = pix + (size_t)y * rb;
  png_read_image(png, rows);
  png_read_end(png, NULL);
  snprintf(meta, sizeof meta, "%ux%ux%dx%d", (unsigned)w, (unsigned)h, png_get_channels(png, info), png_get_bit_depth(png, info));
  png_destroy_read_struct(&png, &info, NULL);
  free(rows);
  *outlen = rb * h;
  return pix;
}

// Encodes 8-bit gray, gray-alpha, RGB, or RGBA (ch 1..4) or 8-bit palette (ch -1) at zlib level 6.
static size_t png_enc(const unsigned char *px, int w, int h, int ch, int interlace, const png_color *pal, int npal,
                      unsigned char **out) {
  png_structp png = png_create_write_struct(PNG_LIBPNG_VER_STRING, NULL, NULL, on_write_warning);
  if (!png) die("libpng write error");
  png_infop info = png_create_info_struct(png);
  MemW *m = calloc(1, sizeof *m);  // heap, not automatic: callbacks change it after setjmp, cleanup reads it after longjmp
  if (!m) die("out of memory");
  png_bytep *volatile rows = NULL;
  if (!info || setjmp(png_jmpbuf(png))) {
    png_destroy_write_struct(&png, info ? &info : NULL);
    free(rows);
    free(m->d);
    free(m);
    die("libpng write error");
  }
  png_set_write_fn(png, m, mem_write, mem_flush);
  int ct = ch == 1 ? PNG_COLOR_TYPE_GRAY : ch == 2 ? PNG_COLOR_TYPE_GRAY_ALPHA : ch == 3 ? PNG_COLOR_TYPE_RGB
           : ch == 4 ? PNG_COLOR_TYPE_RGBA : PNG_COLOR_TYPE_PALETTE;
  png_set_IHDR(png, info, (png_uint_32)w, (png_uint_32)h, 8, ct, interlace ? PNG_INTERLACE_ADAM7 : PNG_INTERLACE_NONE,
               PNG_COMPRESSION_TYPE_DEFAULT, PNG_FILTER_TYPE_DEFAULT);
  if (ct == PNG_COLOR_TYPE_PALETTE) png_set_PLTE(png, info, pal, npal);
  png_set_compression_level(png, 6);
  png_write_info(png, info);
  int bpp = ch < 0 ? 1 : ch;
  rows = xmalloc(sizeof(png_bytep) * (size_t)h);
  for (int y = 0; y < h; y++) rows[y] = (png_bytep)(px + (size_t)y * (size_t)w * (size_t)bpp);
  png_write_image(png, rows);
  png_write_end(png, NULL);
  png_destroy_write_struct(&png, &info);
  free(rows);
  *out = m->d;
  size_t n = m->n;
  free(m);
  return n;
}

// ------------------------------------------------------------------------------------------------ libwebp
// Decodes to straight RGBA8 through WebPGetFeatures, the raster limits, and the allocating WebPDecode, keeping
// the VP8StatusCode. Returns the decoder-owned buffer in *cfg (release with WebPFreeDecBuffer) or nonzero status.
static int webp_dec(const unsigned char *d, size_t n, WebPDecoderConfig *cfg, const char **why) {
  if (!WebPInitDecoderConfig(cfg)) {
    *why = "WebPInitDecoderConfig failed";
    return -1;
  }
  VP8StatusCode st = WebPGetFeatures(d, n, &cfg->input);
  if (st != VP8_STATUS_OK) {
    *why = "WebPGetFeatures rejected the header";
    return (int)st;
  }
  uint64_t w = (uint64_t)cfg->input.width, h = (uint64_t)cfg->input.height;
  if (n > WEBP_MAX_INPUT || !w || !h || w > MAX_DIM || h > MAX_DIM || w * h > WEBP_MAX_PIXELS || 4 * w * h > WEBP_MAX_BYTES) {
    *why = "over the raster limits";
    return -2;
  }
  cfg->output.colorspace = MODE_RGBA;
  st = WebPDecode(d, n, cfg);
  if (st != VP8_STATUS_OK) {
    *why = st == VP8_STATUS_OUT_OF_MEMORY ? "out of memory" : "WebPDecode rejected the stream";
    return (int)st;
  }
  return 0;
}

// Lossless encode with WebPConfigLosslessPreset(preset) and exact = 1 (the preset alone leaves exact at 0, which
// would zero the RGB of fully transparent pixels). Returns the encoded size; *out receives WebPMemoryWrite data.
static size_t webp_enc(const unsigned char *rgba, int w, int h, int preset, unsigned char **out) {
  WebPConfig cfg;
  WebPPicture pic;
  WebPMemoryWriter wr;
  if (!WebPConfigInit(&cfg) || !WebPConfigLosslessPreset(&cfg, preset) || !WebPPictureInit(&pic))
    die("libwebp init failed");
  cfg.exact = 1;
  pic.use_argb = 1;
  pic.width = w;
  pic.height = h;
  if (!WebPPictureImportRGBA(&pic, rgba, w * 4)) die("WebPPictureImportRGBA failed");
  WebPMemoryWriterInit(&wr);
  pic.writer = WebPMemoryWrite;
  pic.custom_ptr = &wr;
  if (!WebPEncode(&cfg, &pic)) die("WebPEncode failed");
  WebPPictureFree(&pic);
  if (media_null_returns) die("an allocator returned NULL during WebPEncode (a harness failure)");
  *out = wr.mem;
  return wr.size;
}

// ------------------------------------------------------------------------------------------------ libjpeg-turbo
typedef struct {
  struct jpeg_error_mgr pub;
  jmp_buf jb;
  unsigned long warnings;
  char err[JMSG_LENGTH_MAX];
} JpegErr;

typedef struct {
  struct jpeg_decompress_struct cinfo;
  JpegErr je;
  unsigned char *pix;
} JpegDecState;

typedef struct {
  struct jpeg_destination_mgr pub;
  unsigned char *buf;
  size_t cap;
  size_t len;
} JpegGrowDest;

typedef struct {
  struct jpeg_compress_struct cinfo;
  JpegErr je;
  JpegGrowDest dest;
} JpegEncState;

static void jpeg_on_error(j_common_ptr cinfo) {
  JpegErr *je = (JpegErr *)cinfo->err;
  (*cinfo->err->format_message)(cinfo, je->err);
  longjmp(je->jb, 1);
}

static void jpeg_on_emit(j_common_ptr cinfo, int msg_level) {
  if (msg_level < 0) {
    JpegErr *je = (JpegErr *)cinfo->err;
    je->warnings++;
  }
}

static void grow_init_dest(j_compress_ptr cinfo) {
  JpegGrowDest *d = (JpegGrowDest *)cinfo->dest;
  size_t init_cap = 65536;
  unsigned char *p = (unsigned char *)malloc(init_cap);
  if (!p) ERREXIT(cinfo, JERR_OUT_OF_MEMORY);
  d->buf = p;
  d->cap = init_cap;
  d->len = 0;
  d->pub.next_output_byte = d->buf;
  d->pub.free_in_buffer = d->cap;
}

static boolean grow_empty_buf(j_compress_ptr cinfo) {
  JpegGrowDest *d = (JpegGrowDest *)cinfo->dest;
  if (d->cap > SIZE_MAX / 2) ERREXIT(cinfo, JERR_OUT_OF_MEMORY);
  size_t ncap = d->cap * 2;
  unsigned char *np = (unsigned char *)realloc(d->buf, ncap);
  if (!np) ERREXIT(cinfo, JERR_OUT_OF_MEMORY);
  d->buf = np;
  d->pub.next_output_byte = d->buf + d->cap;
  d->pub.free_in_buffer = ncap - d->cap;
  d->cap = ncap;
  return TRUE;
}

static void grow_term_dest(j_compress_ptr cinfo) {
  JpegGrowDest *d = (JpegGrowDest *)cinfo->dest;
  d->len = d->cap - d->pub.free_in_buffer;
}

// Every caller passes warns and err_buf, so neither is tested here: the tests would only reappear inside the timer.
static unsigned char *jpeg_dec(const unsigned char *d, size_t n, size_t *outlen, unsigned long *warns,
                               char *err_buf, size_t err_cap) {
  JpegDecState *st = (JpegDecState *)calloc(1, sizeof *st);
  if (!st) die("out of memory");
  st->cinfo.err = jpeg_std_error(&st->je.pub);
  st->je.pub.error_exit = jpeg_on_error;
  st->je.pub.emit_message = jpeg_on_emit;
  if (setjmp(st->je.jb)) {
    jpeg_destroy_decompress(&st->cinfo);
    free(st->pix);
    *warns = st->je.warnings;
    snprintf(err_buf, err_cap, "%s", st->je.err[0] ? st->je.err : "libjpeg-turbo decode error");
    free(st);
    return NULL;
  }
  jpeg_create_decompress(&st->cinfo);
  jpeg_mem_src(&st->cinfo, d, (unsigned long)n);
  if (jpeg_read_header(&st->cinfo, TRUE) != JPEG_HEADER_OK) {
    jpeg_destroy_decompress(&st->cinfo);
    snprintf(err_buf, err_cap, "jpeg_read_header failed");
    free(st);
    return NULL;
  }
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
  if (!w || !h || w > MAX_DIM || h > MAX_DIM || w * h > MAX_PIXELS || w * h * ch > MAX_BYTES) {
    jpeg_destroy_decompress(&st->cinfo);
    snprintf(err_buf, err_cap, "over the raster limits");
    free(st);
    return NULL;
  }
  jpeg_start_decompress(&st->cinfo);
  size_t rb = (size_t)(w * ch);
  size_t tot = rb * (size_t)h;
  st->pix = xmalloc(tot);
  while (st->cinfo.output_scanline < st->cinfo.output_height) {
    JSAMPROW row = st->pix + (size_t)st->cinfo.output_scanline * rb;
    jpeg_read_scanlines(&st->cinfo, &row, 1);
  }
  if (st->cinfo.out_color_space == JCS_CMYK && st->cinfo.saw_Adobe_marker) {
    for (size_t i = 0; i < tot; i++) st->pix[i] = (unsigned char)(255 - st->pix[i]);
  }
  jpeg_finish_decompress(&st->cinfo);
  snprintf(meta, sizeof meta, "%ux%ux%dx8", (unsigned)w, (unsigned)h, (int)ch);
  jpeg_destroy_decompress(&st->cinfo);
  unsigned char *res = st->pix;
  *warns = st->je.warnings;
  *outlen = tot;
  free(st);
  return res;
}

static size_t jpeg_enc(const unsigned char *px, int w, int h, int ch, int quality, int prog, int opt,
                       unsigned char **out) {
  JpegEncState *st = (JpegEncState *)calloc(1, sizeof *st);
  if (!st) die("out of memory");
  st->cinfo.err = jpeg_std_error(&st->je.pub);
  st->je.pub.error_exit = jpeg_on_error;
  st->je.pub.emit_message = jpeg_on_emit;
  if (setjmp(st->je.jb)) {
    char msg[JMSG_LENGTH_MAX];
    snprintf(msg, sizeof msg, "%s", st->je.err[0] ? st->je.err : "libjpeg-turbo encode error");
    jpeg_destroy_compress(&st->cinfo);
    free(st->dest.buf);
    free(st);
    die(msg);
  }
  jpeg_create_compress(&st->cinfo);
  st->dest.pub.init_destination = grow_init_dest;
  st->dest.pub.empty_output_buffer = grow_empty_buf;
  st->dest.pub.term_destination = grow_term_dest;
  st->cinfo.dest = &st->dest.pub;
  st->cinfo.image_width = (JDIMENSION)w;
  st->cinfo.image_height = (JDIMENSION)h;
  st->cinfo.input_components = ch;
  st->cinfo.in_color_space = (ch == 1) ? JCS_GRAYSCALE : JCS_RGB;
  jpeg_set_defaults(&st->cinfo);
  st->cinfo.dct_method = JDCT_ISLOW;
  st->cinfo.optimize_coding = opt ? TRUE : FALSE;
  st->cinfo.restart_interval = 0;
  jpeg_set_quality(&st->cinfo, quality, TRUE);
  if (prog) jpeg_simple_progression(&st->cinfo);
  jpeg_start_compress(&st->cinfo, TRUE);
  size_t rb = (size_t)w * (size_t)ch;
  while (st->cinfo.next_scanline < st->cinfo.image_height) {
    JSAMPROW row = (JSAMPROW)(px + (size_t)st->cinfo.next_scanline * rb);
    jpeg_write_scanlines(&st->cinfo, &row, 1);
  }
  jpeg_finish_compress(&st->cinfo);
  jpeg_destroy_compress(&st->cinfo);
  *out = st->dest.buf;
  size_t sz = st->dest.len;
  free(st);
  return sz;
}

// Encodes packed rows as a PNG with explicit bit depth, color type, interlace, filter (-1 adaptive), zlib output
// buffer (0 default; small values split IDAT), and an optional tRNS key (gray or RGB, sample values). The row size
// is libpng's own, read back after png_write_info, so the caller never has to predict it.
int64_t media_png_write_ex(const unsigned char *rows, int w, int h, int bd, int ct, int il, int filter, int idat_buf,
                           const png_color *pal, int npal, const png_color_16 *key, unsigned char **out) {
  png_write_warning[0] = 0;
  png_structp png = png_create_write_struct(PNG_LIBPNG_VER_STRING, NULL, NULL, on_write_warning);
  if (!png) die("libpng write error");
  png_infop info = png_create_info_struct(png);
  MemW *m = calloc(1, sizeof *m);  // heap, for the same setjmp reason as png_enc
  if (!m) die("out of memory");
  png_bytep *volatile rp = NULL;
  if (!info || setjmp(png_jmpbuf(png))) {
    png_destroy_write_struct(&png, info ? &info : NULL);
    free(rp);
    free(m->d);
    free(m);
    die("libpng write error");
  }
  png_set_write_fn(png, m, mem_write, mem_flush);
  png_set_IHDR(png, info, (png_uint_32)w, (png_uint_32)h, bd, ct, il ? PNG_INTERLACE_ADAM7 : PNG_INTERLACE_NONE,
               PNG_COMPRESSION_TYPE_DEFAULT, PNG_FILTER_TYPE_DEFAULT);
  if (pal) png_set_PLTE(png, info, pal, npal);
  if (key) png_set_tRNS(png, info, NULL, 0, key);
  static const int fm[5] = {PNG_FILTER_NONE, PNG_FILTER_SUB, PNG_FILTER_UP, PNG_FILTER_AVG, PNG_FILTER_PAETH};
  if (filter >= 0) png_set_filter(png, PNG_FILTER_TYPE_BASE, fm[filter]);
  if (idat_buf) png_set_compression_buffer_size(png, (size_t)idat_buf);
  png_set_compression_level(png, 6);
  png_write_info(png, info);
  size_t rb = png_get_rowbytes(png, info);
  rp = xmalloc(sizeof(png_bytep) * (size_t)h);
  for (int y = 0; y < h; y++) rp[y] = (png_bytep)(rows + (size_t)y * rb);
  png_write_image(png, rp);
  png_write_end(png, NULL);
  png_destroy_write_struct(&png, &info);
  free(rp);
  if (png_write_warning[0]) {
    free(m->d);
    free(m);
    return -1;
  }
  *out = m->d;
  int64_t n = (int64_t)m->n;
  free(m);
  return n;
}

// A flat RGBA8 image written row by row from the one row the caller made (the raster never exists in this process).
int media_arms_mkflat(const char *out, const unsigned char *row, int w, int h) {
  png_write_warning[0] = 0;
  png_structp png = png_create_write_struct(PNG_LIBPNG_VER_STRING, NULL, NULL, on_write_warning);
  png_infop info = png ? png_create_info_struct(png) : NULL;
  FILE *f = fopen(out, "wb");
  if (!f || !png || !info || setjmp(png_jmpbuf(png))) {
    if (png) png_destroy_write_struct(&png, info ? &info : NULL);
    if (f) fclose(f);  // never unlink a destination: the path may be the caller's symlink
    die("cannot write the flat image");
  }
  png_init_io(png, f);
  png_set_IHDR(png, info, (png_uint_32)w, (png_uint_32)h, 8, PNG_COLOR_TYPE_RGBA, PNG_INTERLACE_NONE, PNG_COMPRESSION_TYPE_DEFAULT,
               PNG_FILTER_TYPE_DEFAULT);
  png_set_compression_level(png, 9);
  png_write_info(png, info);
  for (int y = 0; y < h; y++) png_write_row(png, (png_bytep)row);
  png_write_end(png, NULL);
  png_destroy_write_struct(&png, &info);
  if (fclose(f)) die("cannot close the flat image");
  if (png_write_warning[0]) return -1;
  return 0;
}

// ------------------------------------------------------------------------------------------------ fixture and evaluation calls
// The timed encoders, called once for a fixture. The caller owns the buffer that comes back.
int64_t media_png_encode(const unsigned char *px, int w, int h, int ch, int interlace, const png_color *pal, int npal,
                         unsigned char **out) {
  png_write_warning[0] = 0;
  int64_t n = (int64_t)png_enc(px, w, h, ch, interlace, pal, npal, out);
  if (png_write_warning[0]) {
    free(*out);
    *out = NULL;
    return -1;
  }
  return n;
}

// libpng's first write warning since the last fixture or timed encode began, or "".
const char *media_arms_png_write_warning(void) { return png_write_warning; }

int64_t media_jpeg_encode(const unsigned char *px, int w, int h, int ch, int quality, int prog, int opt,
                          unsigned char **out) {
  return (int64_t)jpeg_enc(px, w, h, ch, quality, prog, opt, out);
}

// The timed JPEG decoder, called once for the encode evaluation. A refusal returns NULL and leaves libjpeg-turbo's
// own message for media_arms_jpeg_error; the geometry lands in meta, as it does for every decode.
static char jpeg_error[JMSG_LENGTH_MAX] = "";

unsigned char *media_jpeg_decode(const unsigned char *d, int64_t n, int64_t *outlen, int64_t *warns) {
  size_t ol = 0;
  unsigned long wa = 0;
  jpeg_error[0] = '\0';
  unsigned char *px = jpeg_dec(d, (size_t)n, &ol, &wa, jpeg_error, sizeof jpeg_error);
  *outlen = (int64_t)ol, *warns = (int64_t)wa;
  return px;
}

const char *media_arms_jpeg_error(void) { return jpeg_error; }

// WxHxCHANNELSxDEPTH of the last decode, and how many warnings libpng gave on the way.
const char *media_arms_meta(void) { return meta; }

int64_t media_arms_png_warnings(void) { return (int64_t)png_warnings; }

// printf's fixed-point rounding, which rounds an exact tie to even. The buffer holds at least 64 bytes.
void media_arms_fmt_fixed(char *buf, double x, int places) { snprintf(buf, 64, "%.*f", places, x); }

// The macros and static inlines of webp/encode.h: the preset initializer (which passes the encoder ABI version), the
// picture initializer, and the address of WebPMemoryWrite.
int media_arms_webp_config_preset(WebPConfig *cfg, int preset, float quality) {
  return WebPConfigPreset(cfg, (WebPPreset)preset, quality);
}

int media_arms_webp_picture_init(WebPPicture *pic) { return WebPPictureInit(pic); }

WebPWriterFunction media_arms_webp_memory_write(void) { return WebPMemoryWrite; }

// ------------------------------------------------------------------------------------------------ timed loops
// One arm invocation each: the untimed warm-up (which also writes the optional output), the samples allocation, and
// the timed repetitions. The samples come back to the caller, and the output size of the last repetition stays in
// timed_bytes, so the driver allocates no result record before the first clock call.
static int64_t timed_bytes;

int64_t media_arms_timed_bytes(void) { return timed_bytes; }
uint64_t *media_time_dec_png(const unsigned char *d, int64_t n, int reps, const char *out) {
  size_t ol = 0;
  const char *why = "";
  unsigned char *px = png_dec(d, (size_t)n, &ol, &why);
  if (!px) die(why);
  if (out) write_file(out, px, ol);
  free(px);
  uint64_t *t = xmalloc(sizeof(uint64_t) * (size_t)reps);
  for (int r = 0; r < reps; r++) {
    uint64_t a = now_ns();
    px = png_dec(d, (size_t)n, &ol, &why);
    t[r] = now_ns() - a;
    if (!px) die(why);
    free(px);
  }
  if (media_null_returns) die("an allocator returned NULL (a harness failure)");
  timed_bytes = (int64_t)ol;
  return t;
}

uint64_t *media_time_enc_png(const unsigned char *px, int w, int h, int ch, int reps, const char *out) {
  png_write_warning[0] = 0;
  unsigned char *o;
  size_t sz = png_enc(px, w, h, ch, 0, NULL, 0, &o);
  if (png_write_warning[0]) {
    free(o);
    return NULL;  // before the output is opened; the caller also checks warnings from the repetitions
  }
  if (out) write_file(out, o, sz);
  free(o);
  uint64_t *t = xmalloc(sizeof(uint64_t) * (size_t)reps);
  for (int r = 0; r < reps; r++) {
    uint64_t a = now_ns();
    sz = png_enc(px, w, h, ch, 0, NULL, 0, &o);
    t[r] = now_ns() - a;
    free(o);
  }
  timed_bytes = (int64_t)sz;
  return t;
}

uint64_t *media_time_dec_webp(const unsigned char *d, int64_t n, int reps, const char *out) {
  const char *why = "";
  WebPDecoderConfig cfg;
  if (webp_dec(d, (size_t)n, &cfg, &why) || media_null_returns) die(media_null_returns ? "an allocator returned NULL" : why);
  size_t bytes = (size_t)cfg.output.width * cfg.output.height * 4;
  snprintf(meta, sizeof meta, "%dx%dx4x8", cfg.output.width, cfg.output.height);
  if (out) write_file(out, cfg.output.u.RGBA.rgba, bytes);
  WebPFreeDecBuffer(&cfg.output);
  uint64_t *t = xmalloc(sizeof(uint64_t) * (size_t)reps);
  for (int r = 0; r < reps; r++) {
    uint64_t a = now_ns();
    int st = webp_dec(d, (size_t)n, &cfg, &why);
    t[r] = now_ns() - a;
    if (st || media_null_returns) die(media_null_returns ? "an allocator returned NULL (a harness failure)" : why);
    WebPFreeDecBuffer(&cfg.output);
  }
  timed_bytes = (int64_t)bytes;
  return t;
}

uint64_t *media_time_enc_webp(const unsigned char *px, int w, int h, int preset, int reps, const char *out) {
  unsigned char *o;
  size_t sz = webp_enc(px, w, h, preset, &o);
  if (out) write_file(out, o, sz);
  WebPFree(o);
  uint64_t *t = xmalloc(sizeof(uint64_t) * (size_t)reps);
  for (int r = 0; r < reps; r++) {
    uint64_t a = now_ns();
    sz = webp_enc(px, w, h, preset, &o);
    t[r] = now_ns() - a;
    WebPFree(o);
  }
  timed_bytes = (int64_t)sz;
  return t;
}

uint64_t *media_time_dec_jpeg(const unsigned char *d, int64_t n, int reps, const char *out) {
  size_t ol = 0;
  unsigned long warns = 0;
  char why[JMSG_LENGTH_MAX] = "";
  unsigned char *px = jpeg_dec(d, (size_t)n, &ol, &warns, why, sizeof why);
  if (!px) die(why);
  if (warns) die("libjpeg-turbo emitted warning(s) on a scored decode");
  if (out) write_file(out, px, ol);
  free(px);
  uint64_t *t = xmalloc(sizeof(uint64_t) * (size_t)reps);
  for (int r = 0; r < reps; r++) {
    uint64_t a = now_ns();
    px = jpeg_dec(d, (size_t)n, &ol, &warns, why, sizeof why);
    t[r] = now_ns() - a;
    if (!px || warns) die(!px ? why : "libjpeg-turbo emitted warning(s) on a scored decode");
    free(px);
  }
  timed_bytes = (int64_t)ol;
  return t;
}

uint64_t *media_time_enc_jpeg(const unsigned char *px, int w, int h, int ch, int opt, int reps, const char *out) {
  unsigned char *o = NULL;
  size_t sz = jpeg_enc(px, w, h, ch, 75, 0, opt, &o);
  if (out) write_file(out, o, sz);
  free(o);
  uint64_t *t = xmalloc(sizeof(uint64_t) * (size_t)reps);
  for (int r = 0; r < reps; r++) {
    uint64_t a = now_ns();
    sz = jpeg_enc(px, w, h, ch, 75, 0, opt, &o);
    t[r] = now_ns() - a;
    free(o);
  }
  strcpy(meta, "-");
  timed_bytes = (int64_t)sz;
  return t;
}

#ifdef MEDIA_JPEG_SIMD
extern int jsimd_can_idct_islow(void);
extern int jsimd_can_ycc_rgb(void);
extern int jsimd_can_fdct_islow(void);
extern int jsimd_can_rgb_ycc(void);
#endif

// True when libjpeg-turbo's SIMD paths are all usable in this build.
int media_arms_jpeg_simd(void) {
#ifdef MEDIA_JPEG_SIMD
  return jsimd_can_idct_islow() && jsimd_can_ycc_rgb() && jsimd_can_fdct_islow() && jsimd_can_rgb_ycc();
#else
  return 0;
#endif
}
