// bench/media/c/media_arms.c -- pinned libpng and libwebp arms of the mobile media benchmark (design Section 9).
//
// Modes (every timed mode runs one untimed warm-up, which also writes [out], then prints one line
// "ns=<sample,...> bytes=<output bytes>" with the raw per-repetition samples):
//   prep <corpus-dir>                          build the scored fixtures from the tiles written by gen_fixtures.aln
//   prep-report <corpus-dir>                   build the report-only set of Section 9.2 (after prep)
//   mkflat <out.png>                           a flat 9000x7500 RGBA8 PNG whose 270,000,000-byte raster crosses Alien's
//                                              256 MiB flat-to-strip threshold (memory telemetry, Section 7.2)
//   dec-png <file> <reps> [out]                libpng decode into Alien's layout (Section 9.3 decode boundary)
//   enc-png <raw> <w> <h> <ch> <reps> [out]    libpng encode, zlib level 6, default adaptive filters
//   dec-webp <file> <reps> [out]               WebPGetFeatures + limit checks + allocating WebPDecode (MODE_RGBA)
//   enc-webp <raw> <w> <h> <preset> <reps> [out]  lossless WebPConfigLosslessPreset(preset) with exact = 1
//
// Decodes apply Alien's effective limits before any allocation sized by the image: PNG 16384 x 16384, 268,435,456
// pixels, 1 GiB (libpng from IHDR and tRNS after png_read_info, with the predicted row size asserted after
// png_read_update_info); VP8L 16384 x 16384, 8,388,608 pixels, 32 MiB, 64 MiB of input (from WebPGetFeatures).
// Every allocation goes through bench/media/c/alloc_hooks.c (libpng callbacks, the patched libwebp, the harness), and
// every timed decode must classify as an acceptance under its precedence; anything else aborts the run.

#define _POSIX_C_SOURCE 200809L
#include <png.h>
#include <setjmp.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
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

static unsigned char *read_file(const char *p, size_t *n) {
  FILE *f = fopen(p, "rb");
  if (!f) die(p);
  if (fseek(f, 0, SEEK_END)) die("seek failed");
  long sz = ftell(f);
  if (sz < 0 || fseek(f, 0, SEEK_SET)) die("tell failed");
  unsigned char *b = xmalloc((size_t)sz);
  if (fread(b, 1, (size_t)sz, f) != (size_t)sz) die("short read");
  fclose(f);
  *n = (size_t)sz;
  return b;
}

static void write_file(const char *p, const void *b, size_t n) {
  FILE *f = fopen(p, "wb");
  if (!f || fwrite(b, 1, n, f) != n || fclose(f)) die(p);
}

static char meta[64] = "-";  // WxHxCHANNELSxDEPTH of the last decode, for the parity check

static void print_samples(const uint64_t *t, int reps, size_t bytes) {
  printf("ns=");
  for (int i = 0; i < reps; i++) printf(i ? ",%llu" : "%llu", (unsigned long long)t[i]);
  printf(" bytes=%zu meta=%s\n", bytes, meta);
}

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
  png_structp png = png_create_write_struct(PNG_LIBPNG_VER_STRING, NULL, NULL, NULL);
  png_infop info = png_create_info_struct(png);
  MemW m = {NULL, 0, 0};
  png_bytep *volatile rows = NULL;
  if (!png || !info || setjmp(png_jmpbuf(png))) die("libpng write error");
  png_set_write_fn(png, &m, mem_write, mem_flush);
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
  *out = m.d;
  return m.n;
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

// ------------------------------------------------------------------------------------------------ fixtures
#define TILE_W 640
#define TILE_H 480
#define NTILES 49

static unsigned char *load_tile(const char *dir, int i) {
  char p[1024];
  size_t n;
  snprintf(p, sizeof p, "%s/tile_%d.rgb", dir, i);
  unsigned char *b = read_file(p, &n);
  if (n != (size_t)TILE_W * TILE_H * 3) die("tile has the wrong size");
  return b;
}

// A w x h RGB mosaic of the 640x480 tiles in row-major order, cycling through the tiles from `start`.
static unsigned char *mosaic(const char *dir, int w, int h, int start) {
  unsigned char *out = xmalloc((size_t)w * h * 3);
  int cols = (w + TILE_W - 1) / TILE_W, rows = (h + TILE_H - 1) / TILE_H;
  for (int ty = 0; ty < rows; ty++)
    for (int tx = 0; tx < cols; tx++) {
      unsigned char *t = load_tile(dir, (start + ty * cols + tx) % NTILES);
      for (int y = 0; y < TILE_H && ty * TILE_H + y < h; y++) {
        int x0 = tx * TILE_W, cnt = TILE_W;
        if (x0 + cnt > w) cnt = w - x0;
        memcpy(out + ((size_t)(ty * TILE_H + y) * w + x0) * 3, t + (size_t)y * TILE_W * 3, (size_t)cnt * 3);
      }
      free(t);
    }
  return out;
}

// RGB to RGBA, optionally with a circular sticker mask whose 24-pixel edge is feathered.
static unsigned char *rgb_to_rgba(const unsigned char *rgb, int w, int h, int sticker) {
  unsigned char *o = xmalloc((size_t)w * h * 4);
  for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++) {
      size_t i = (size_t)y * w + x;
      int a = 255;
      if (sticker) {
        double dx = x - w / 2.0, dy = y - h / 2.0, r = (w < h ? w : h) / 2.0 - 4;
        double dd = r - __builtin_sqrt(dx * dx + dy * dy);
        a = dd <= 0 ? 0 : dd >= 24 ? 255 : (int)(dd * 255.0 / 24.0);
      }
      memcpy(o + i * 4, rgb + i * 3, 3);
      o[i * 4 + 3] = (unsigned char)a;
    }
  return o;
}

static unsigned char *rgb_to_gray(const unsigned char *rgb, int w, int h) {
  unsigned char *o = xmalloc((size_t)w * h);
  for (size_t i = 0; i < (size_t)w * h; i++)
    o[i] = (unsigned char)((77 * rgb[i * 3] + 150 * rgb[i * 3 + 1] + 29 * rgb[i * 3 + 2] + 128) >> 8);
  return o;
}

static void put(const char *dir, const char *name, const void *b, size_t n) {
  char p[1024];
  snprintf(p, sizeof p, "%s/%s", dir, name);
  write_file(p, b, n);
  printf("fixture %s %zu\n", name, n);
}

static void put_png(const char *dir, const char *name, const unsigned char *px, int w, int h, int ch, int il,
                    const png_color *pal, int npal) {
  unsigned char *o;
  size_t n = png_enc(px, w, h, ch, il, pal, npal, &o);
  put(dir, name, o, n);
  free(o);
}

// Lossless fixtures use WebPEncodeLosslessRGBA's settings (quality 70, method 4) plus exact = 1.
static void put_webp_ll(const char *dir, const char *name, const unsigned char *rgba, int w, int h) {
  WebPConfig cfg;
  WebPPicture pic;
  WebPMemoryWriter wr;
  if (!WebPConfigPreset(&cfg, WEBP_PRESET_DEFAULT, 70.0f) || !WebPPictureInit(&pic)) die("libwebp init failed");
  cfg.lossless = 1;
  cfg.exact = 1;
  pic.use_argb = 1;
  pic.width = w;
  pic.height = h;
  if (!WebPPictureImportRGBA(&pic, rgba, w * 4)) die("WebPPictureImportRGBA failed");
  WebPMemoryWriterInit(&wr);
  pic.writer = WebPMemoryWrite;
  pic.custom_ptr = &wr;
  if (!WebPEncode(&cfg, &pic)) die("WebPEncode failed");
  put(dir, name, wr.mem, wr.size);
  WebPMemoryWriterClear(&wr);
  WebPPictureFree(&pic);
}

// The VP8 lossy reference-row fixture (design Section 2): libwebp's default lossy settings at quality 75.
static void put_webp_lossy(const char *dir, const char *name, const unsigned char *rgba, int w, int h) {
  uint8_t *out = NULL;
  size_t n = WebPEncodeRGBA(rgba, w, h, w * 4, 75.0f, &out);
  if (!n || !out) die("WebPEncodeRGBA failed");
  put(dir, name, out, n);
  WebPFree(out);
}

static int prep(const char *dir) {
  unsigned char *p1080 = mosaic(dir, 1920, 1080, 0), *p12 = mosaic(dir, 4032, 3024, 9);
  put(dir, "photo_1920x1080.rgb", p1080, (size_t)1920 * 1080 * 3);
  put_png(dir, "photo1080_rgb8.png", p1080, 1920, 1080, 3, 0, NULL, 0);
  put_png(dir, "photo1080_rgb8_adam7.png", p1080, 1920, 1080, 3, 1, NULL, 0);
  put_png(dir, "photo12mp_rgb8.png", p12, 4032, 3024, 3, 0, NULL, 0);
  unsigned char *g1080 = rgb_to_gray(p1080, 1920, 1080);
  put(dir, "gray_1920x1080.g8", g1080, (size_t)1920 * 1080);
  put_png(dir, "gray1080_g8.png", g1080, 1920, 1080, 1, 0, NULL, 0);
  unsigned char *crop = xmalloc((size_t)1024 * 1024 * 3);
  for (int y = 0; y < 1024; y++) memcpy(crop + (size_t)y * 1024 * 3, p12 + ((size_t)(y + 500) * 4032 + 800) * 3, 1024 * 3);
  unsigned char *st = rgb_to_rgba(crop, 1024, 1024, 1);
  put(dir, "sticker_1024x1024.rgba", st, (size_t)1024 * 1024 * 4);
  put_png(dir, "sticker1024_rgba8.png", st, 1024, 1024, 4, 0, NULL, 0);
  size_t un;
  char up[1024];
  snprintf(up, sizeof up, "%s/ui_840x630.rgba", dir);
  unsigned char *ui = read_file(up, &un);
  if (un != (size_t)840 * 630 * 4) die("UI frame has the wrong size");
  put_png(dir, "ui840_rgba8.png", ui, 840, 630, 4, 0, NULL, 0);
  unsigned char *ui3 = xmalloc((size_t)840 * 630 * 3);
  for (size_t i = 0; i < (size_t)840 * 630; i++) memcpy(ui3 + i * 3, ui + i * 4, 3);
  put(dir, "ui_840x630.rgb", ui3, (size_t)840 * 630 * 3);
  put_png(dir, "ui840_rgb8.png", ui3, 840, 630, 3, 0, NULL, 0);
  png_color pal[256];
  int np = 0;
  unsigned char *idx = xmalloc((size_t)840 * 630);
  for (size_t i = 0; i < (size_t)840 * 630; i++) {
    int k = 0;
    while (k < np && !(pal[k].red == ui3[i * 3] && pal[k].green == ui3[i * 3 + 1] && pal[k].blue == ui3[i * 3 + 2])) k++;
    if (k == np) {
      if (np == 256) die("UI frame has more than 256 colors");
      pal[np].red = ui3[i * 3], pal[np].green = ui3[i * 3 + 1], pal[np].blue = ui3[i * 3 + 2];
      np++;
    }
    idx[i] = (unsigned char)k;
  }
  put_png(dir, "ui840_pal8.png", idx, 840, 630, -1, 0, pal, np);
  unsigned char *p1080a = rgb_to_rgba(p1080, 1920, 1080, 0);
  put(dir, "photo_1920x1080.rgba", p1080a, (size_t)1920 * 1080 * 4);
  put_webp_ll(dir, "photo1080_ll.webp", p1080a, 1920, 1080);
  put_webp_ll(dir, "sticker1024_ll.webp", st, 1024, 1024);
  put_webp_ll(dir, "ui840_ll.webp", ui, 840, 630);
  put_webp_lossy(dir, "photo1080_q75.webp", p1080a, 1920, 1080);
  free(p1080), free(p12), free(g1080), free(crop), free(st), free(ui), free(ui3), free(idx), free(p1080a);
  return 0;
}

// ------------------------------------------------------------------------------------------------ report-only set
// Writes a PNG from packed rows with explicit bit depth, color type, interlace, filter (-1 adaptive), zlib output
// buffer (0 default; small values split IDAT), and an optional tRNS key (gray or RGB, sample values).
static void put_png_ex(const char *dir, const char *name, const unsigned char *rows, int w, int h, int bd, int ct, int il,
                       int filter, int idat_buf, const png_color *pal, int npal, const png_color_16 *key) {
  png_structp png = png_create_write_struct(PNG_LIBPNG_VER_STRING, NULL, NULL, NULL);
  png_infop info = png_create_info_struct(png);
  MemW m = {NULL, 0, 0};
  png_bytep *volatile rp = NULL;
  if (!png || !info || setjmp(png_jmpbuf(png))) die("libpng write error");
  png_set_write_fn(png, &m, mem_write, mem_flush);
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
  put(dir, name, m.d, m.n);
  free(m.d);
}

// A w x h crop of an interleaved raster with ch channels at (x0, y0).
static unsigned char *crop(const unsigned char *src, int sw, int ch, int x0, int y0, int w, int h) {
  unsigned char *o = xmalloc((size_t)w * h * ch);
  for (int y = 0; y < h; y++) memcpy(o + (size_t)y * w * ch, src + ((size_t)(y + y0) * sw + x0) * ch, (size_t)w * ch);
  return o;
}

// Widens 8-bit samples to big-endian 16-bit (v * 257).
static unsigned char *widen16(const unsigned char *src, size_t n) {
  unsigned char *o = xmalloc(n * 2);
  for (size_t i = 0; i < n; i++) o[2 * i] = src[i], o[2 * i + 1] = src[i];
  return o;
}

// Packs 8-bit gray to bd bits per sample (MSB first), keeping the top bits of each sample.
static unsigned char *pack_gray(const unsigned char *g, int w, int h, int bd) {
  size_t rb = ((size_t)w * bd + 7) / 8;
  unsigned char *o = calloc((size_t)h, rb);
  if (!o) die("out of memory");
  for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++) {
      unsigned v = g[(size_t)y * w + x] >> (8 - bd);
      int per = 8 / bd, shift = 8 - bd * (1 + x % per);
      o[(size_t)y * rb + x / per] |= (unsigned char)(v << shift);
    }
  return o;
}

// The report-only set (Section 9.2): icons, 16-bit RGB and RGBA, gray with alpha, tRNS, 1/2/4-bit gray, palette
// Adam7, forced filter strategies, and many small IDAT chunks, from the scored rasters prep wrote.
static int prep_report(const char *dir) {
  char p[1024];
  size_t n;
  snprintf(p, sizeof p, "%s/photo_1920x1080.rgb", dir);
  unsigned char *photo = read_file(p, &n);
  snprintf(p, sizeof p, "%s/sticker_1024x1024.rgba", dir);
  unsigned char *st = read_file(p, &n);
  snprintf(p, sizeof p, "%s/gray_1920x1080.g8", dir);
  unsigned char *gray = read_file(p, &n);
  static const int icons[4] = {32, 64, 128, 256};
  for (int k = 0; k < 4; k++) {
    unsigned char *ic = crop(st, 1024, 4, 512 - icons[k] / 2, 512 - icons[k] / 2, icons[k], icons[k]);
    snprintf(p, sizeof p, "icon%d_rgba8.png", icons[k]);
    put_png_ex(dir, p, ic, icons[k], icons[k], 8, PNG_COLOR_TYPE_RGBA, 0, -1, 0, NULL, 0, NULL);
    free(ic);
  }
  unsigned char *c3 = crop(photo, 1920, 3, 700, 300, 512, 512), *c4 = crop(st, 1024, 4, 256, 256, 512, 512);
  unsigned char *w3 = widen16(c3, (size_t)512 * 512 * 3), *w4 = widen16(c4, (size_t)512 * 512 * 4);
  put_png_ex(dir, "rgb16_512.png", w3, 512, 512, 16, PNG_COLOR_TYPE_RGB, 0, -1, 0, NULL, 0, NULL);
  put_png_ex(dir, "rgba16_512.png", w4, 512, 512, 16, PNG_COLOR_TYPE_RGBA, 0, -1, 0, NULL, 0, NULL);
  unsigned char *ga = xmalloc((size_t)512 * 512 * 2), *g1 = crop(gray, 1920, 1, 700, 300, 512, 512);
  for (size_t i = 0; i < (size_t)512 * 512; i++) ga[2 * i] = g1[i], ga[2 * i + 1] = c4[4 * i + 3];
  put_png_ex(dir, "graya8_512.png", ga, 512, 512, 8, PNG_COLOR_TYPE_GRAY_ALPHA, 0, -1, 0, NULL, 0, NULL);
  png_color_16 key = {0};
  key.red = c3[0], key.green = c3[1], key.blue = c3[2];
  put_png_ex(dir, "rgb8_trns_512.png", c3, 512, 512, 8, PNG_COLOR_TYPE_RGB, 0, -1, 0, NULL, 0, &key);
  unsigned char *g768 = crop(gray, 1920, 1, 400, 100, 1024, 768);
  static const int bds[3] = {1, 2, 4};
  for (int k = 0; k < 3; k++) {
    unsigned char *pk = pack_gray(g768, 1024, 768, bds[k]);
    snprintf(p, sizeof p, "gray%d_1024.png", bds[k]);
    put_png_ex(dir, p, pk, 1024, 768, bds[k], PNG_COLOR_TYPE_GRAY, 0, -1, 0, NULL, 0, NULL);
    free(pk);
  }
  static const char *fnames[5] = {"none", "sub", "up", "avg", "paeth"};
  for (int f = 0; f < 5; f++) {
    snprintf(p, sizeof p, "photo512_filter_%s.png", fnames[f]);
    put_png_ex(dir, p, c3, 512, 512, 8, PNG_COLOR_TYPE_RGB, 0, f, 0, NULL, 0, NULL);
  }
  put_png_ex(dir, "photo1080_small_idat.png", photo, 1920, 1080, 8, PNG_COLOR_TYPE_RGB, 0, -1, 4096, NULL, 0, NULL);
  snprintf(p, sizeof p, "%s/ui_840x630.rgb", dir);
  unsigned char *ui3 = read_file(p, &n);
  png_color pal[256];
  int np = 0;
  unsigned char *idx = xmalloc((size_t)840 * 630);
  for (size_t i = 0; i < (size_t)840 * 630; i++) {
    int k = 0;
    while (k < np && !(pal[k].red == ui3[i * 3] && pal[k].green == ui3[i * 3 + 1] && pal[k].blue == ui3[i * 3 + 2])) k++;
    if (k == np) {
      if (np == 256) die("UI frame has more than 256 colors");
      pal[np].red = ui3[i * 3], pal[np].green = ui3[i * 3 + 1], pal[np].blue = ui3[i * 3 + 2];
      np++;
    }
    idx[i] = (unsigned char)k;
  }
  put_png_ex(dir, "ui840_pal8_adam7.png", idx, 840, 630, 8, PNG_COLOR_TYPE_PALETTE, 1, -1, 0, pal, np, NULL);
  free(photo), free(st), free(gray), free(c3), free(c4), free(w3), free(w4), free(ga), free(g1), free(g768), free(ui3), free(idx);
  return 0;
}

// A flat RGBA8 image written row by row (the raster never exists in this process).
static int mkflat(const char *out) {
  int w = 9000, h = 7500;
  png_structp png = png_create_write_struct(PNG_LIBPNG_VER_STRING, NULL, NULL, NULL);
  png_infop info = png_create_info_struct(png);
  FILE *f = fopen(out, "wb");
  if (!f || !png || !info || setjmp(png_jmpbuf(png))) die("cannot write the flat image");
  png_init_io(png, f);
  png_set_IHDR(png, info, (png_uint_32)w, (png_uint_32)h, 8, PNG_COLOR_TYPE_RGBA, PNG_INTERLACE_NONE, PNG_COMPRESSION_TYPE_DEFAULT,
               PNG_FILTER_TYPE_DEFAULT);
  png_set_compression_level(png, 9);
  png_write_info(png, info);
  unsigned char *row = xmalloc((size_t)w * 4);
  for (int i = 0; i < w; i++) row[4 * i] = 40, row[4 * i + 1] = 90, row[4 * i + 2] = 160, row[4 * i + 3] = 255;
  for (int y = 0; y < h; y++) png_write_row(png, row);
  png_write_end(png, NULL);
  png_destroy_write_struct(&png, &info);
  if (fclose(f)) die("cannot close the flat image");
  free(row);
  return 0;
}

// ------------------------------------------------------------------------------------------------ timed modes
static int dec_png_mode(const char *file, int reps, const char *out) {
  size_t n, ol = 0;
  const char *why = "";
  unsigned char *d = read_file(file, &n), *px = png_dec(d, n, &ol, &why);
  if (!px) die(why);
  if (out) write_file(out, px, ol);
  free(px);
  uint64_t *t = xmalloc(sizeof(uint64_t) * (size_t)reps);
  for (int r = 0; r < reps; r++) {
    uint64_t a = now_ns();
    px = png_dec(d, n, &ol, &why);
    t[r] = now_ns() - a;
    if (!px) die(why);
    free(px);
  }
  if (media_null_returns) die("an allocator returned NULL (a harness failure)");
  if (png_warnings) fprintf(stderr, "media_arms: %lu libpng warning(s) on a scored decode\n", png_warnings);
  print_samples(t, reps, ol);
  return 0;
}

static int enc_png_mode(const char *raw, int w, int h, int ch, int reps, const char *out) {
  size_t n;
  unsigned char *px = read_file(raw, &n), *o;
  if (n != (size_t)w * h * ch) die("raw input has the wrong size");
  size_t sz = png_enc(px, w, h, ch, 0, NULL, 0, &o);
  if (out) write_file(out, o, sz);
  free(o);
  uint64_t *t = xmalloc(sizeof(uint64_t) * (size_t)reps);
  for (int r = 0; r < reps; r++) {
    uint64_t a = now_ns();
    sz = png_enc(px, w, h, ch, 0, NULL, 0, &o);
    t[r] = now_ns() - a;
    free(o);
  }
  print_samples(t, reps, sz);
  return 0;
}

static int dec_webp_mode(const char *file, int reps, const char *out) {
  size_t n;
  const char *why = "";
  unsigned char *d = read_file(file, &n);
  WebPDecoderConfig cfg;
  if (webp_dec(d, n, &cfg, &why) || media_null_returns) die(media_null_returns ? "an allocator returned NULL" : why);
  size_t bytes = (size_t)cfg.output.width * cfg.output.height * 4;
  snprintf(meta, sizeof meta, "%dx%dx4x8", cfg.output.width, cfg.output.height);
  if (out) write_file(out, cfg.output.u.RGBA.rgba, bytes);
  WebPFreeDecBuffer(&cfg.output);
  uint64_t *t = xmalloc(sizeof(uint64_t) * (size_t)reps);
  for (int r = 0; r < reps; r++) {
    uint64_t a = now_ns();
    int st = webp_dec(d, n, &cfg, &why);
    t[r] = now_ns() - a;
    if (st || media_null_returns) die(media_null_returns ? "an allocator returned NULL (a harness failure)" : why);
    WebPFreeDecBuffer(&cfg.output);
  }
  print_samples(t, reps, bytes);
  return 0;
}

static int enc_webp_mode(const char *raw, int w, int h, int preset, int reps, const char *out) {
  size_t n;
  unsigned char *px = read_file(raw, &n), *o;
  if (n != (size_t)w * h * 4) die("raw input has the wrong size");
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
  print_samples(t, reps, sz);
  return 0;
}

int main(int argc, char **argv) {
  if (argc == 3 && !strcmp(argv[1], "prep")) return prep(argv[2]);
  if (argc == 3 && !strcmp(argv[1], "prep-report")) return prep_report(argv[2]);
  if (argc == 3 && !strcmp(argv[1], "mkflat")) return mkflat(argv[2]);
  if ((argc == 4 || argc == 5) && !strcmp(argv[1], "dec-png"))
    return dec_png_mode(argv[2], atoi(argv[3]), argc == 5 ? argv[4] : NULL);
  if ((argc == 7 || argc == 8) && !strcmp(argv[1], "enc-png"))
    return enc_png_mode(argv[2], atoi(argv[3]), atoi(argv[4]), atoi(argv[5]), atoi(argv[6]), argc == 8 ? argv[7] : NULL);
  if ((argc == 4 || argc == 5) && !strcmp(argv[1], "dec-webp"))
    return dec_webp_mode(argv[2], atoi(argv[3]), argc == 5 ? argv[4] : NULL);
  if ((argc == 7 || argc == 8) && !strcmp(argv[1], "enc-webp"))
    return enc_webp_mode(argv[2], atoi(argv[3]), atoi(argv[4]), atoi(argv[5]), atoi(argv[6]), argc == 8 ? argv[7] : NULL);
  fprintf(stderr, "usage: media_arms prep|dec-png|enc-png|dec-webp|enc-webp ... (see the header comment)\n");
  return 2;
}
