// bench/media/c/golden_gen.c -- writes the offline golden vectors of tests/data/media/ with the pinned
// libpng and libwebp writers, and records each file's oracle decode (libpng or libwebp) in a manifest.
//
// Usage: golden_gen <out-dir>              the golden vectors and golden.manifest
//        golden_gen acceptance <out-dir>   the Section 9.2 acceptance set (zlib stream structures, not timed)
//        golden_gen groups <out-dir>       the prefix-group vectors of the oracle job (built against the normal cap)
//
// Every file is small and synthetic (deterministic patterns, no repository images), so the whole set stays well
// under the 1 MiB golden budget. The PNG half covers every color type and bit depth with and without Adam7, every
// forced filter, tRNS keys and palette alpha, edge sizes, and many small IDAT chunks. The VP8L half asks libwebp
// for different contents and methods and records, from libwebp's own header decode, which transforms and which
// color-cache size each file uses; the run fails unless the set covers all four transforms and both cache cases.
//
// Oracle layout (what Alien's decoders return): PNG palette to RGB or RGBA, gray below 8 bits scaled to 8 bits,
// tRNS to alpha, 16-bit samples big-endian; VP8L to straight-alpha RGBA8.

#include <png.h>
#include <setjmp.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <webp/decode.h>
#include <webp/encode.h>
#include <zlib.h>

#include "sha256.h"
#include "src/dec/vp8i_dec.h"
#include "src/dec/vp8li_dec.h"

typedef struct {
  unsigned char *d;
  size_t n, cap;
} Buf;

typedef struct {
  const unsigned char *d;
  size_t n, pos;
} Rd;

static void die(const char *m) {
  fprintf(stderr, "golden_gen: %s\n", m);
  exit(2);
}

static void *xmalloc(size_t n) {
  void *p = malloc(n ? n : 1);
  if (!p) die("out of memory");
  return p;
}

static void buf_put(Buf *b, const void *p, size_t n) {
  if (b->n + n > b->cap) {
    b->cap = (b->n + n) * 2 + 64;
    b->d = realloc(b->d, b->cap);
    if (!b->d) die("out of memory");
  }
  memcpy(b->d + b->n, p, n);
  b->n += n;
}

// ------------------------------------------------------------------------------------------------ patterns
static uint32_t lcg(uint32_t *s) {
  *s = *s * 1664525u + 1013904223u;
  return *s >> 8;
}

// Fills n samples of `maxv`-limited values: smooth gradients with noise, so every filter type has work to do.
static void fill_samples(uint16_t *v, int w, int h, int ch, unsigned maxv, uint32_t seed) {
  uint32_t s = seed * 2654435761u + 7;
  for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++)
      for (int c = 0; c < ch; c++) {
        unsigned base = (unsigned)(((x * (3 + c) + y * (5 + 2 * c)) * (maxv + 1u)) / (unsigned)(w + h + 1));
        unsigned noise = lcg(&s) % (maxv / 8u + 2u);
        unsigned val = (base + noise) % (maxv + 1u);
        if (((x + y + c) & 15) == 0) val = maxv;  // saturated runs
        v[((size_t)y * w + x) * ch + c] = (uint16_t)val;
      }
}

// ------------------------------------------------------------------------------------------------ PNG I/O
static void png_wr(png_structp p, png_bytep d, png_size_t n) { buf_put(png_get_io_ptr(p), d, n); }
static void png_fl(png_structp p) { (void)p; }
static void png_rd(png_structp p, png_bytep out, png_size_t n) {
  Rd *r = png_get_io_ptr(p);
  if (r->pos + n > r->n) png_error(p, "eof");
  memcpy(out, r->d + r->pos, n);
  r->pos += n;
}

typedef struct {
  int ct, bd, il, filter;  // filter: -1 adaptive (PNG_ALL_FILTERS), else 0..4
  int trns;                // 0 none; 1 key (gray/RGB) or palette alpha
  int idat_buf;            // 0 default, else zlib output buffer size (small IDAT chunks)
} PngSpec;

static int png_channels(int ct) {
  return ct == PNG_COLOR_TYPE_GRAY ? 1 : ct == PNG_COLOR_TYPE_GRAY_ALPHA ? 2 : ct == PNG_COLOR_TYPE_RGB ? 3
         : ct == PNG_COLOR_TYPE_RGBA ? 4 : 1;
}

// Packs samples into libpng rows (sub-byte depths MSB first, 16-bit big-endian) and writes the PNG.
static void png_write_file(const char *path, int w, int h, const PngSpec *sp, uint32_t seed, Buf *out) {
  int ch = png_channels(sp->ct);
  unsigned maxv = (1u << sp->bd) - 1u;
  int npal = 0;
  png_color pal[256];
  png_byte pal_a[256];
  if (sp->ct == PNG_COLOR_TYPE_PALETTE) {
    npal = sp->bd == 8 ? 200 : (int)maxv + 1;  // a partial 8-bit palette, full palettes below 8 bits
    if (sp->bd > 1 && sp->bd < 8) npal -= 1;   // and one short sub-byte palette per depth above 1 bit
    uint32_t ps = seed + 99;
    for (int i = 0; i < npal; i++) {
      pal[i].red = (png_byte)lcg(&ps), pal[i].green = (png_byte)lcg(&ps), pal[i].blue = (png_byte)lcg(&ps);
      pal_a[i] = (png_byte)(i % 3 == 0 ? 0 : (i * 37) & 255);
    }
    maxv = (unsigned)npal - 1u;
  }
  uint16_t *v = xmalloc((size_t)w * h * ch * sizeof(uint16_t));
  fill_samples(v, w, h, ch, maxv, seed);
  size_t rb = ((size_t)w * ch * sp->bd + 7) / 8;
  unsigned char *rows = calloc((size_t)h, rb ? rb : 1);
  if (!rows) die("out of memory");
  for (int y = 0; y < h; y++) {
    unsigned char *r = rows + (size_t)y * rb;
    for (int i = 0; i < w * ch; i++) {
      unsigned s = v[(size_t)y * w * ch + i];
      if (sp->bd == 16) r[2 * i] = (unsigned char)(s >> 8), r[2 * i + 1] = (unsigned char)s;
      else if (sp->bd == 8) r[i] = (unsigned char)s;
      else {
        int per = 8 / sp->bd, shift = 8 - sp->bd * (1 + i % per);
        r[i / per] |= (unsigned char)(s << shift);
      }
    }
  }
  png_structp png = png_create_write_struct(PNG_LIBPNG_VER_STRING, NULL, NULL, NULL);
  png_infop info = png_create_info_struct(png);
  if (!png || !info || setjmp(png_jmpbuf(png))) die("libpng write failed");
  out->n = 0;
  png_set_write_fn(png, out, png_wr, png_fl);
  png_set_IHDR(png, info, (png_uint_32)w, (png_uint_32)h, sp->bd, sp->ct,
               sp->il ? PNG_INTERLACE_ADAM7 : PNG_INTERLACE_NONE, PNG_COMPRESSION_TYPE_DEFAULT,
               PNG_FILTER_TYPE_DEFAULT);
  if (sp->ct == PNG_COLOR_TYPE_PALETTE) {
    png_set_PLTE(png, info, pal, npal);
    if (sp->trns) png_set_tRNS(png, info, pal_a, npal > 8 ? npal / 2 : npal, NULL);
  } else if (sp->trns) {
    png_color_16 key = {0};
    key.gray = (png_uint_16)v[0];
    if (ch >= 3) key.red = v[0], key.green = v[1], key.blue = v[2];
    png_set_tRNS(png, info, NULL, 0, &key);
  }
  static const int fmask[5] = {PNG_FILTER_NONE, PNG_FILTER_SUB, PNG_FILTER_UP, PNG_FILTER_AVG, PNG_FILTER_PAETH};
  png_set_filter(png, PNG_FILTER_TYPE_BASE, sp->filter < 0 ? PNG_ALL_FILTERS : fmask[sp->filter]);
  if (sp->idat_buf) png_set_compression_buffer_size(png, (size_t)sp->idat_buf);
  png_write_info(png, info);
  png_bytep *rp = xmalloc(sizeof(png_bytep) * (size_t)h);
  for (int y = 0; y < h; y++) rp[y] = rows + (size_t)y * rb;
  png_write_image(png, rp);
  png_write_end(png, NULL);
  png_destroy_write_struct(&png, &info);
  free(rp);
  free(rows);
  free(v);
  FILE *f = fopen(path, "wb");
  if (!f || fwrite(out->d, 1, out->n, f) != out->n || fclose(f)) die("cannot write PNG file");
}

// Decodes with libpng into Alien's layout; returns NULL on a libpng error.
static unsigned char *png_oracle(const unsigned char *d, size_t n, int *w, int *h, int *ch, int *depth,
                                 size_t *outlen) {
  png_structp png = png_create_read_struct(PNG_LIBPNG_VER_STRING, NULL, NULL, NULL);
  png_infop info = png_create_info_struct(png);
  unsigned char *volatile pix = NULL;
  png_bytep *volatile rows = NULL;
  if (setjmp(png_jmpbuf(png))) {
    png_destroy_read_struct(&png, &info, NULL);
    free(pix);
    free(rows);
    return NULL;
  }
  Rd r = {d, n, 0};
  png_set_read_fn(png, &r, png_rd);
  png_read_info(png, info);
  int ct = png_get_color_type(png, info), bd = png_get_bit_depth(png, info);
  if (ct == PNG_COLOR_TYPE_PALETTE) png_set_palette_to_rgb(png);
  if (ct == PNG_COLOR_TYPE_GRAY && bd < 8) png_set_expand_gray_1_2_4_to_8(png);
  if (png_get_valid(png, info, PNG_INFO_tRNS)) png_set_tRNS_to_alpha(png);
  (void)png_set_interlace_handling(png);
  png_read_update_info(png, info);
  size_t rb = png_get_rowbytes(png, info);
  *w = (int)png_get_image_width(png, info);
  *h = (int)png_get_image_height(png, info);
  *ch = png_get_channels(png, info);
  *depth = png_get_bit_depth(png, info);
  pix = xmalloc(rb * (size_t)*h);
  rows = xmalloc(sizeof(png_bytep) * (size_t)*h);
  for (int y = 0; y < *h; y++) rows[y] = pix + (size_t)y * rb;
  png_read_image(png, rows);
  png_read_end(png, NULL);
  png_destroy_read_struct(&png, &info, NULL);
  free(rows);
  *outlen = rb * (size_t)*h;
  return pix;
}

// ------------------------------------------------------------------------------------------------ VP8L
// Reads libwebp's own header decode of a VP8L file: the transform bitset, the main color-cache size, and the longest
// main-image Huffman code length (from the root tables: an entry that points to a second-level table carries the
// root bits plus that table's bits, which is the longest code below it).
static void vp8l_inspect(const unsigned char *d, size_t n, unsigned *transforms, int *cache, int *maxlen) {
  if (n < 21 || memcmp(d + 12, "VP8L", 4)) die("not a simple VP8L file");
  size_t sz = (size_t)d[16] | (size_t)d[17] << 8 | (size_t)d[18] << 16 | (size_t)d[19] << 24;
  if (20 + sz > n) die("truncated VP8L chunk");
  VP8Io io;
  VP8InitIo(&io);
  io.data = d + 20;
  io.data_size = sz;
  VP8LDecoder *dec = VP8LNew();
  if (!dec || !VP8LDecodeHeader(dec, &io)) die("VP8LDecodeHeader failed");
  *transforms = dec->transforms_seen;
  *cache = dec->hdr.color_cache_size;
  *maxlen = 0;
  for (int g = 0; g < dec->hdr.num_htree_groups; g++)
    for (int t = 0; t < HUFFMAN_CODES_PER_META_CODE; t++)
      for (int i = 0; i < (1 << HUFFMAN_TABLE_BITS); i++)
        if (dec->hdr.htree_groups[g].htrees[t][i].bits > *maxlen) *maxlen = dec->hdr.htree_groups[g].htrees[t][i].bits;
  VP8LDelete(dec);
}

typedef struct {
  int kind;  // 0 smooth photo-like, 1 few colors, 2 alpha with transparent pixels, 3 repeated tiles, 4 Fibonacci green
  int ncolors, method, quality;
} WebpSpec;

// Shuffles n bytes (Fisher-Yates with the pattern generator).
static void shuffle(unsigned char *pool, size_t n, uint32_t seed) {
  for (size_t i = n - 1; i > 0; i--) {
    size_t j = lcg(&seed) % (i + 1);
    unsigned char t = pool[i];
    pool[i] = pool[j], pool[j] = t;
  }
}

// Fills n bytes with symbols 0..k-1 occurring Fibonacci(1..k) times (the rest the last symbol), shuffled: the
// skew forces a Huffman code deeper than 15 bits before length limiting.
static void fib_pool(unsigned char *pool, size_t n, int k, uint32_t seed) {
  size_t at = 0;
  uint32_t fa = 1, fb = 1;
  for (int sym = 0; sym < k; sym++) {
    for (uint32_t c = 0; c < fa && at < n; c++) pool[at++] = (unsigned char)sym;
    uint32_t t = fa + fb;
    fa = fb, fb = t;
  }
  while (at < n) pool[at++] = (unsigned char)(k - 1);
  shuffle(pool, n, seed);
}

static void webp_pixels(unsigned char *px, int w, int h, const WebpSpec *sp, uint32_t seed) {
  uint32_t s = seed * 2246822519u + 3;
  uint32_t pal[256];
  for (int i = 0; i < 256; i++) pal[i] = lcg(&s) | 0xff000000u;
  if (sp->kind == 4) {  // Fibonacci-frequency green under 2-bit random red and blue: few useful matches
    unsigned char *pool = xmalloc((size_t)w * h);
    fib_pool(pool, (size_t)w * h, sp->ncolors, seed);
    for (size_t i = 0; i < (size_t)w * h; i++) {
      px[i * 4] = (unsigned char)((lcg(&s) & 3) * 85), px[i * 4 + 1] = (unsigned char)(pool[i] * 7 + 3);
      px[i * 4 + 2] = (unsigned char)((lcg(&s) & 3) * 85), px[i * 4 + 3] = 255;
    }
    free(pool);
    return;
  }
  for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++) {
      unsigned char *p = px + ((size_t)y * w + x) * 4;
      uint32_t c;
      switch (sp->kind) {
        case 0:
          p[0] = (unsigned char)(x * 4 + (lcg(&s) & 3)), p[1] = (unsigned char)(y * 5 + x),
          p[2] = (unsigned char)(255 - y * 3), p[3] = 255;
          break;
        case 1:
          c = pal[(unsigned)((x / 3 + y / 2 + (lcg(&s) % 2)) % (unsigned)sp->ncolors)];
          p[0] = (unsigned char)c, p[1] = (unsigned char)(c >> 8), p[2] = (unsigned char)(c >> 16), p[3] = 255;
          break;
        case 2:
          p[0] = (unsigned char)(x * 7), p[1] = (unsigned char)(y * 11), p[2] = (unsigned char)(lcg(&s) & 255);
          p[3] = (unsigned char)((x + y) % 4 == 0 ? 0 : 128 + (x * y) % 128);
          break;
        default:
          c = pal[(unsigned)((x % 8) + 8 * (y % 4))];
          p[0] = (unsigned char)c, p[1] = (unsigned char)(c >> 8), p[2] = (unsigned char)(c >> 16), p[3] = 255;
          break;
      }
    }
}

static size_t webp_encode(const unsigned char *px, int w, int h, const WebpSpec *sp, unsigned char **out) {
  WebPConfig cfg;
  WebPPicture pic;
  WebPMemoryWriter wr;
  if (!WebPConfigInit(&cfg) || !WebPPictureInit(&pic)) die("libwebp init failed");
  cfg.lossless = 1;
  cfg.exact = 1;
  cfg.method = sp->method;
  cfg.quality = (float)sp->quality;
  if (!WebPValidateConfig(&cfg)) die("invalid libwebp config");
  pic.use_argb = 1;
  pic.width = w;
  pic.height = h;
  if (!WebPPictureImportRGBA(&pic, px, w * 4)) die("WebPPictureImportRGBA failed");
  WebPMemoryWriterInit(&wr);
  pic.writer = WebPMemoryWrite;
  pic.custom_ptr = &wr;
  if (!WebPEncode(&cfg, &pic)) die("WebPEncode failed");
  WebPPictureFree(&pic);
  *out = wr.mem;
  return wr.size;
}

// ------------------------------------------------------------------------------------------------ driver
static FILE *manifest;
static size_t total_bytes;

static void emit_png(const char *dir, const char *name, int w, int h, PngSpec sp, uint32_t seed) {
  char path[1024];
  snprintf(path, sizeof path, "%s/%s", dir, name);
  Buf b = {0};
  png_write_file(path, w, h, &sp, seed, &b);
  int ow, oh, och, od;
  size_t ol;
  unsigned char *pix = png_oracle(b.d, b.n, &ow, &oh, &och, &od, &ol);
  if (!pix) die("libpng rejected its own output");
  char hex[65];
  sha256_hex(pix, ol, hex);
  fprintf(manifest, "png %s %d %d %d %d %s ct=%d bd=%d il=%d filter=%d trns=%d idat_buf=%d\n", name, ow, oh, och,
          od, hex, sp.ct, sp.bd, sp.il, sp.filter, sp.trns, sp.idat_buf);
  total_bytes += b.n;
  free(pix);
  free(b.d);
}

static unsigned webp_seen;
static int webp_cache_on, webp_cache_off, webp_maxlen;

static void emit_webp(const char *dir, const char *name, int w, int h, WebpSpec sp, uint32_t seed) {
  unsigned char *px = xmalloc((size_t)w * h * 4), *enc = NULL;
  webp_pixels(px, w, h, &sp, seed);
  size_t n = webp_encode(px, w, h, &sp, &enc);
  unsigned tr;
  int cache, maxlen;
  vp8l_inspect(enc, n, &tr, &cache, &maxlen);
  int dw, dh;
  uint8_t *dec = WebPDecodeRGBA(enc, n, &dw, &dh);
  if (!dec || dw != w || dh != h || memcmp(dec, px, (size_t)w * h * 4)) die("libwebp lossless round trip failed");
  char path[1024], hex[65];
  snprintf(path, sizeof path, "%s/%s", dir, name);
  FILE *f = fopen(path, "wb");
  if (!f || fwrite(enc, 1, n, f) != n || fclose(f)) die("cannot write WebP file");
  sha256_hex(dec, (size_t)w * h * 4, hex);
  fprintf(manifest, "webp %s %d %d 4 8 %s transforms=%u cache=%d maxlen=%d method=%d quality=%d\n", name, w, h, hex,
          tr, cache, maxlen, sp.method, sp.quality);
  webp_seen |= tr;
  if (maxlen > webp_maxlen) webp_maxlen = maxlen;
  if (cache > 0) webp_cache_on++; else webp_cache_off++;
  total_bytes += n;
  WebPFree(dec);
  WebPFree(enc);
  free(px);
}

// ------------------------------------------------------------------------------------------------ VP8L table limits
// A least-significant-bit-first bit writer (VP8L, RFC 9649).
typedef struct {
  unsigned char d[65536];
  size_t bit;
} BitW;

static void bw_put(BitW *b, uint32_t v, int n) {
  for (int i = 0; i < n; i++, b->bit++) {
    if (b->bit / 8 >= sizeof b->d) die("VP8L writer overflow");
    if ((v >> i) & 1) b->d[b->bit / 8] |= (unsigned char)(1u << (b->bit % 8));
  }
}

// A Huffman code of length n, most significant bit first (the order VP8L reads code bits).
static void bw_code(BitW *b, uint32_t code, int n) {
  for (int i = n - 1; i >= 0; i--) bw_put(b, (code >> i) & 1, 1);
}

// A simple one-symbol prefix code (no bits per symbol).
static void bw_simple1(BitW *b, unsigned sym) {
  bw_put(b, 1, 1), bw_put(b, 0, 1), bw_put(b, 1, 1), bw_put(b, sym, 8);
}

// The valid boundary vector of the VP8L table limits: a 1x1 image with no transforms, a color cache of 11 bits (the
// largest allowed, so the green alphabet has 256 + 24 + 2048 = 2,328 symbols), one Huffman group, and a green code of
// lengths 1, 2, ..., 14, 15, 15 (complete, the 15-bit maximum). Every field is written at a known bit offset, which
// the manifest records so the presubmit mutator can edit the cache size and a 15-bit code length in place.
static void emit_vp8l_table_limits(const char *dir) {
  static const int order[19] = {17, 18, 0, 1, 2, 3, 4, 5, 16, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15};
  BitW b;
  memset(&b, 0, sizeof b);
  bw_put(&b, 0x2f, 8);                         // signature
  bw_put(&b, 0, 14), bw_put(&b, 0, 14);        // width - 1, height - 1: 1x1
  bw_put(&b, 1, 1), bw_put(&b, 0, 3);          // alpha used, version 0
  bw_put(&b, 0, 1);                            // no transforms
  bw_put(&b, 1, 1);                            // a color cache
  size_t cache_at = b.bit + 160;               // file bit offset of the 4-bit cache size (the chunk data starts at 20)
  bw_put(&b, 11, 4);                           // 11 bits
  bw_put(&b, 0, 1);                            // one Huffman group
  bw_put(&b, 0, 1), bw_put(&b, 15, 4);         // green: a normal code with 4 + 15 = 19 code-length codes
  for (int k = 0; k < 19; k++) bw_put(&b, order[k] <= 15 ? 4 : 0, 3);  // lengths 0..15 get 4-bit codes, repeats none
  bw_put(&b, 0, 1);                            // no max_symbol: every symbol of the alphabet has a length
  size_t lens_at = b.bit + 160;
  for (int s = 0; s < 2328; s++) bw_code(&b, (uint32_t)(s < 14 ? s + 1 : s < 16 ? 15 : 0), 4);
  bw_simple1(&b, 0x40), bw_simple1(&b, 0x80), bw_simple1(&b, 0xff), bw_simple1(&b, 0);  // red, blue, alpha, distance
  bw_code(&b, 0, 1);                           // the pixel: green symbol 0 (code "0"), then red, blue, alpha (no bits)
  size_t n = (b.bit + 7) / 8;
  Buf f = {0};
  uint32_t padded = (uint32_t)(n + (n & 1));
  unsigned char hdr[20] = {'R', 'I', 'F', 'F', 0, 0, 0, 0, 'W', 'E', 'B', 'P', 'V', 'P', '8', 'L', 0, 0, 0, 0};
  uint32_t riff = 12 + padded;
  for (int k = 0; k < 4; k++) hdr[4 + k] = (unsigned char)(riff >> (8 * k)), hdr[16 + k] = (unsigned char)(n >> (8 * k));
  buf_put(&f, hdr, 20);
  buf_put(&f, b.d, n);
  if (n & 1) buf_put(&f, "", 1);
  unsigned tr;
  int cache, maxlen;
  vp8l_inspect(f.d, f.n, &tr, &cache, &maxlen);
  int dw, dh;
  uint8_t *dec = WebPDecodeRGBA(f.d, f.n, &dw, &dh);
  static const unsigned char want[4] = {0x40, 0x00, 0x80, 0xff};
  if (!dec || dw != 1 || dh != 1 || memcmp(dec, want, 4) || tr || cache != 2048 || maxlen != 15)
    die("the VP8L table-limit vector does not decode as designed");
  char path[1024], hex[65];
  snprintf(path, sizeof path, "%s/vp8l_cache11_len15.webp", dir);
  FILE *o = fopen(path, "wb");
  if (!o || fwrite(f.d, 1, f.n, o) != f.n || fclose(o)) die("cannot write vp8l_cache11_len15.webp");
  sha256_hex(dec, 4, hex);
  // symbol 15's length is the 16th 4-bit length field
  fprintf(manifest, "webp vp8l_cache11_len15.webp 1 1 4 8 %s transforms=%u cache=%d maxlen=%d method=-1 quality=-1 cache_at=%zu len15_at=%zu\n",
          hex, tr, cache, maxlen, cache_at, lens_at + 4 * 15);
  if (maxlen > webp_maxlen) webp_maxlen = maxlen;
  webp_cache_on++;
  total_bytes += f.n;
  WebPFree(dec);
  free(f.d);
}

// A normal prefix code of n symbols whose code lengths are lens (each written as the 4-bit code of the code-length code
// in which the 16 literal lengths all have 4-bit codes).
static void bw_normal(BitW *b, const unsigned char *lens, int n) {
  static const int order[19] = {17, 18, 0, 1, 2, 3, 4, 5, 16, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15};
  bw_put(b, 0, 1), bw_put(b, 15, 4);
  for (int k = 0; k < 19; k++) bw_put(b, order[k] <= 15 ? 4 : 0, 3);
  bw_put(b, 0, 1);
  for (int i = 0; i < n; i++) bw_code(b, lens[i], 4);
}

// Wraps a VP8L bitstream in a RIFF container (with its pad byte).
static void vp8l_file(const BitW *b, Buf *f) {
  size_t n = (b->bit + 7) / 8;
  uint32_t padded = (uint32_t)(n + (n & 1)), riff = 12 + padded;
  unsigned char hdr[20] = {'R', 'I', 'F', 'F', 0, 0, 0, 0, 'W', 'E', 'B', 'P', 'V', 'P', '8', 'L', 0, 0, 0, 0};
  for (int k = 0; k < 4; k++) hdr[4 + k] = (unsigned char)(riff >> (8 * k)), hdr[16 + k] = (unsigned char)(n >> (8 * k));
  buf_put(f, hdr, 20);
  buf_put(f, b->d, n);
  if (n & 1) buf_put(f, "", 1);
}

// A w x h VP8L image with no transforms, a color cache of cache_bits (0 for none), and an entropy image (prefix bits 2,
// so one group per 4x4 tile) whose tile k selects group min(k, groups - 1); every group's five prefix codes are simple
// one-symbol codes, so every pixel costs no bits. libwebp allocates the Huffman tables of all groups in one block of
// groups * kTableSize[cache_bits] entries, the largest single allocation of a VP8L decode.
static void vp8l_groups(BitW *b, int w, int h, int groups, int cache_bits) {
  memset(b, 0, sizeof *b);
  bw_put(b, 0x2f, 8), bw_put(b, (uint32_t)(w - 1), 14), bw_put(b, (uint32_t)(h - 1), 14), bw_put(b, 1, 1), bw_put(b, 0, 3);
  bw_put(b, 0, 1);  // no transforms
  if (cache_bits) bw_put(b, 1, 1), bw_put(b, (uint32_t)cache_bits, 4);
  else bw_put(b, 0, 1);
  bw_put(b, 1, 1), bw_put(b, 0, 3);  // an entropy image with prefix bits 2 + 0
  int tw = (w + 3) / 4, th = (h + 3) / 4;
  bw_put(b, 0, 1);  // the entropy image has no color cache
  unsigned char g[280] = {0}, r[256] = {0};
  for (int i = 0; i < 256; i++) g[i] = 8;   // green: 256 literals of 8 bits
  for (int i = 0; i < 32; i++) r[i] = 5;    // red: 32 values of 5 bits (group indices below 32 x 256 = 8,192)
  bw_normal(b, g, 280), bw_normal(b, r, 256), bw_simple1(b, 0), bw_simple1(b, 0), bw_simple1(b, 0);
  for (int k = 0; k < tw * th; k++) {
    int gi = k < groups - 1 ? k : groups - 1;
    bw_code(b, (uint32_t)(gi & 255), 8), bw_code(b, (uint32_t)(gi >> 8), 5);
  }
  for (int k = 0; k < groups; k++) bw_simple1(b, 0x80), bw_simple1(b, 0x40), bw_simple1(b, 0x20), bw_simple1(b, 0xff), bw_simple1(b, 0);
}

// The prefix-group vectors of the oracle job (written into bench/media/divergences): 4,096 groups with an 11-bit cache
// (Alien's group limit), and 4,097 groups without a cache and with an 11-bit cache (over Alien's limit). libwebp
// decodes all three: the normal cap covers the Huffman tables of any image within the raster limits (up to 65,536
// groups * 5,004 entries of 4 bytes with an 11-bit cache).
static int groups_mode(const char *dir) {
  static BitW b;
  struct { const char *name; int w, h, groups, cache, expect_ok; } v[] = {{"vp8l_groups4096_cache11.webp", 256, 256, 4096, 11, 1},
                                                                         {"vp8l_groups4097.webp", 260, 256, 4097, 0, 1},
                                                                         {"vp8l_groups4097_cache11.webp", 260, 256, 4097, 11, 1}};
  for (size_t k = 0; k < sizeof v / sizeof v[0]; k++) {
    vp8l_groups(&b, v[k].w, v[k].h, v[k].groups, v[k].cache);
    Buf f = {0};
    vp8l_file(&b, &f);
    int dw, dh;
    uint8_t *dec = WebPDecodeRGBA(f.d, f.n, &dw, &dh);
    if ((dec != NULL) != v[k].expect_ok) die("a prefix-group vector does not decode as designed under this libwebp cap");
    if (dec && (dw != v[k].w || dh != v[k].h || dec[0] != 0x40 || dec[1] != 0x80 || dec[2] != 0x20 || dec[3] != 0xff))
      die("a prefix-group vector decodes to the wrong pixels");
    char path[1024];
    snprintf(path, sizeof path, "%s/%s", dir, v[k].name);
    FILE *o = fopen(path, "wb");
    if (!o || fwrite(f.d, 1, f.n, o) != f.n || fclose(o)) die("cannot write a prefix-group vector");
    printf("groups %s %zu bytes %s\n", v[k].name, f.n, dec ? "decodes" : "refused");
    WebPFree(dec);
    free(f.d);
  }
  return 0;
}

// ------------------------------------------------------------------------------------------------ acceptance set
// Appends a PNG chunk with its CRC.
static void put_chunk(Buf *o, const char *type, const unsigned char *data, uint32_t n) {
  unsigned char hdr[8] = {(unsigned char)(n >> 24), (unsigned char)(n >> 16), (unsigned char)(n >> 8), (unsigned char)n,
                          (unsigned char)type[0], (unsigned char)type[1], (unsigned char)type[2], (unsigned char)type[3]};
  buf_put(o, hdr, 8);
  if (n) buf_put(o, data, n);
  uLong c = crc32(crc32(0, hdr + 4, 4), data ? data : hdr, n);  // zlib returns its seed for a NULL buffer
  unsigned char t[4] = {(unsigned char)(c >> 24), (unsigned char)(c >> 16), (unsigned char)(c >> 8), (unsigned char)c};
  buf_put(o, t, 4);
}

// Builds an RGB8 PNG whose single IDAT carries the given zlib stream.
static void rgb8_png(Buf *o, int w, int h, const Buf *z) {
  static const unsigned char sig[8] = {137, 80, 78, 71, 13, 10, 26, 10};
  unsigned char ihdr[13] = {(unsigned char)(w >> 24), (unsigned char)(w >> 16), (unsigned char)(w >> 8), (unsigned char)w,
                            (unsigned char)(h >> 24), (unsigned char)(h >> 16), (unsigned char)(h >> 8), (unsigned char)h,
                            8, 2, 0, 0, 0};
  buf_put(o, sig, 8);
  put_chunk(o, "IHDR", ihdr, 13);
  put_chunk(o, "IDAT", z->d, (uint32_t)z->n);
  put_chunk(o, "IEND", NULL, 0);
}

// Writes an RGB8 PNG whose single IDAT carries the given zlib stream.
static void write_rgb8_png(const char *dir, const char *name, int w, int h, const Buf *z) {
  Buf o = {0};
  rgb8_png(&o, w, h, z);
  char path[1024];
  snprintf(path, sizeof path, "%s/%s", dir, name);
  FILE *f = fopen(path, "wb");
  if (!f || fwrite(o.d, 1, o.n, f) != o.n || fclose(f)) die("cannot write acceptance file");
  printf("acceptance %s %zu\n", name, o.n);
  free(o.d);
}

// One stored block (final or not) of n <= 65535 bytes.
static void stored(Buf *z, const unsigned char *d, uint32_t n, int final) {
  unsigned char h[5] = {(unsigned char)(final ? 1 : 0), (unsigned char)n, (unsigned char)(n >> 8), (unsigned char)~n,
                        (unsigned char)(~n >> 8)};
  buf_put(z, h, 5);
  if (n) buf_put(z, d, n);
}

static void zlib_trailer(Buf *z, const unsigned char *raw, size_t n) {
  uLong a = adler32(1, raw, (uInt)n);
  unsigned char t[4] = {(unsigned char)(a >> 24), (unsigned char)(a >> 16), (unsigned char)(a >> 8), (unsigned char)a};
  buf_put(z, t, 4);
}

// ------------------------------------------------------------------------------------------------ Huffman limits
typedef struct {
  const unsigned char *d;
  size_t n, bit;
} Bits;

// Reads k bits, least significant first (RFC 1951 3.1.1).
static unsigned bits_get(Bits *b, int k) {
  unsigned v = 0;
  for (int i = 0; i < k; i++, b->bit++) {
    if (b->bit / 8 >= b->n) die("truncated DEFLATE header");
    v |= (unsigned)((b->d[b->bit / 8] >> (b->bit % 8)) & 1) << i;
  }
  return v;
}

// Decodes one symbol of a canonical Huffman code from its per-length counts and its symbols in code order.
static int huff_sym(Bits *b, const int *count, const int *symbol) {
  int code = 0, first = 0, index = 0;
  for (int len = 1; len <= 15; len++) {
    code |= (int)bits_get(b, 1);
    if (code - count[len] < first) return symbol[index + (code - first)];
    index += count[len], first = (first + count[len]) << 1, code <<= 1;
  }
  die("invalid code-length code");
  return -1;
}

typedef struct {
  int btype, hlit, hdist, maxlen;
} DeflateHead;

// The first DEFLATE block of a zlib stream: its type and, for a dynamic block, HLIT, HDIST, and the longest
// literal/length or distance code length.
static DeflateHead deflate_head(const unsigned char *z, size_t n) {
  DeflateHead hd = {0, 0, 0, 0};
  Bits b = {z + 2, n - 2, 0};
  bits_get(&b, 1);
  hd.btype = (int)bits_get(&b, 2);
  if (hd.btype != 2) return hd;
  hd.hlit = (int)bits_get(&b, 5) + 257, hd.hdist = (int)bits_get(&b, 5) + 1;
  int hclen = (int)bits_get(&b, 4) + 4, cl[19] = {0}, count[16] = {0}, offs[16], symbol[19], lens[320];
  static const int ord[19] = {16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15};
  for (int i = 0; i < hclen; i++) cl[ord[i]] = (int)bits_get(&b, 3);
  for (int i = 0; i < 19; i++) count[cl[i]]++;
  count[0] = 0, offs[1] = 0;
  for (int l = 1; l < 15; l++) offs[l + 1] = offs[l] + count[l];
  for (int i = 0; i < 19; i++)
    if (cl[i]) symbol[offs[cl[i]]++] = i;
  for (int i = 0; i < hd.hlit + hd.hdist;) {
    int sym = huff_sym(&b, count, symbol), rep, v = 0;
    if (sym < 16) {
      lens[i++] = sym;
      continue;
    }
    if (sym == 16) {
      if (!i) die("repeat with no previous length");
      v = lens[i - 1], rep = 3 + (int)bits_get(&b, 2);
    } else rep = sym == 17 ? 3 + (int)bits_get(&b, 3) : 11 + (int)bits_get(&b, 7);
    if (i + rep > hd.hlit + hd.hdist) die("code lengths overrun");
    while (rep--) lens[i++] = v;
  }
  for (int i = 0; i < hd.hlit + hd.hdist; i++)
    if (lens[i] > hd.maxlen) hd.maxlen = lens[i];
  return hd;
}

// Compresses filtered RGB8 rows into one zlib stream (level 9, memLevel 9, the given strategy), writes the PNG, and
// records its libpng decode and first-block header facts in the manifest.
static DeflateHead emit_zlib_png(const char *dir, const char *name, int w, int h, const unsigned char *rows,
                                 int strategy) {
  size_t n = (size_t)h * (1 + (size_t)w * 3);
  z_stream st;
  memset(&st, 0, sizeof st);
  if (deflateInit2(&st, 9, Z_DEFLATED, 15, 9, strategy) != Z_OK) die("deflateInit2 failed");
  uLong cap = deflateBound(&st, (uLong)n);
  Buf z = {xmalloc(cap), 0, cap}, o = {0};
  st.next_in = (unsigned char *)rows, st.avail_in = (uInt)n, st.next_out = z.d, st.avail_out = (uInt)cap;
  if (deflate(&st, Z_FINISH) != Z_STREAM_END) die("deflate failed");
  z.n = st.total_out;
  deflateEnd(&st);
  DeflateHead hd = deflate_head(z.d, z.n);
  rgb8_png(&o, w, h, &z);
  char path[1024], hex[65];
  snprintf(path, sizeof path, "%s/%s", dir, name);
  FILE *f = fopen(path, "wb");
  if (!f || fwrite(o.d, 1, o.n, f) != o.n || fclose(f)) die("cannot write PNG file");
  int ow, oh, och, od;
  size_t ol;
  unsigned char *pix = png_oracle(o.d, o.n, &ow, &oh, &och, &od, &ol);
  if (!pix) die("libpng rejected a Huffman-limit vector");
  sha256_hex(pix, ol, hex);
  fprintf(manifest, "png %s %d %d %d %d %s ct=2 bd=8 il=0 filter=0 trns=0 idat_buf=0 deflate=btype%d,hlit%d,hdist%d,maxlen%d\n",
          name, ow, oh, och, od, hex, hd.btype, hd.hlit, hd.hdist, hd.maxlen);
  total_bytes += o.n;
  free(pix), free(o.d), free(z.d);
  return hd;
}

// Two PNG vectors at the DEFLATE Huffman limits: a literal-only stream whose Fibonacci byte frequencies force the
// 15-bit maximum code length, and one dynamic block whose alphabets reach HLIT 286 and HDIST 30 (a 258-byte match and
// a match 30,000 bytes back), each checked from the written stream.
static void emit_huffman_limits(const char *dir, uint32_t seed) {
  int w = 100, h = 60;
  size_t row = 1 + (size_t)w * 3, data = (size_t)w * 3 * h;
  unsigned char *pool = xmalloc(data), *rows = xmalloc(row * h);
  // The end-of-block code occurs once (Fibonacci 1); data bytes take Fibonacci 2..20, the zero byte (which every
  // filter byte also is) takes Fibonacci 11 in total, and the largest symbol absorbs the remainder: an unlimited
  // Huffman code for these frequencies is 19 deep.
  size_t at = 0;
  uint32_t fa = 1, fb = 2;
  for (int k = 2; k <= 20; k++) {
    uint32_t cnt = k == 11 ? fa - (uint32_t)h : fa;
    for (uint32_t c = 0; c < cnt; c++) pool[at++] = k == 11 ? 0 : (unsigned char)(k * 7 + 3);
    uint32_t t = fa + fb;
    fa = fb, fb = t;
  }
  while (at < data) pool[at++] = (unsigned char)(20 * 7 + 3);
  shuffle(pool, data, seed);
  for (int y = 0; y < h; y++) {
    rows[y * row] = 0;
    memcpy(rows + y * row + 1, pool + (size_t)y * w * 3, (size_t)w * 3);
  }
  DeflateHead a = emit_zlib_png(dir, "png_huff_len15_ct2_bd8.png", w, h, rows, Z_HUFFMAN_ONLY);
  if (a.btype != 2 || a.maxlen != 15) die("the Fibonacci vector does not reach the 15-bit code length");
  free(pool), free(rows);
  w = 400, h = 30, row = 1 + (size_t)w * 3;
  rows = xmalloc(row * h);
  uint32_t s = seed + 1;
  for (int y = 0; y < h; y++) {
    rows[y * row] = 0;
    for (size_t i = 1; i < row; i++) rows[y * row + i] = (unsigned char)((lcg(&s) & 15) * 17);
  }
  memset(rows + 2 * row + 101, 0, 600);  // matches of the maximum length 258 (length code 285)
  size_t src = row + 301, dst = src + 30000;  // both spans stay inside one row, clear of filter bytes
  if (dst / row != (dst + 64) / row || dst % row == 0) die("misplaced far match");
  for (size_t i = 0; i < 64; i++) rows[src + i] = (unsigned char)lcg(&s);
  memcpy(rows + dst, rows + src, 64);  // a match 30,000 bytes back (distance code 29)
  DeflateHead b = emit_zlib_png(dir, "png_huff_alphabets_ct2_bd8.png", w, h, rows, Z_DEFAULT_STRATEGY);
  if (b.btype != 2 || b.hlit != 286 || b.hdist != 30) die("the alphabet vector does not reach HLIT 286 and HDIST 30");
  free(rows);
}

// The Section 9.2 acceptance set: one stored block per row, a sync flush per row, empty stored blocks between rows,
// and a 1x1 image with 1 MiB of valid extra DEFLATE blocks (empty stored blocks) inside the stream.
static int acceptance(const char *dir) {
  int w = 64, h = 48;
  size_t row = 1 + (size_t)w * 3;
  unsigned char *raw = xmalloc(row * h);
  uint32_t st = 77;
  for (int y = 0; y < h; y++) {
    raw[y * row] = (unsigned char)(y % 5);
    for (size_t i = 1; i < row; i++) raw[y * row + i] = (unsigned char)(lcg(&st) & 0x3f);
  }
  static const unsigned char zhdr[2] = {0x78, 0x01};
  Buf z = {0};
  buf_put(&z, zhdr, 2);
  for (int y = 0; y < h; y++) stored(&z, raw + y * row, (uint32_t)row, y == h - 1);
  zlib_trailer(&z, raw, row * h);
  write_rgb8_png(dir, "acc_stored_per_row.png", w, h, &z);
  z.n = 0;
  buf_put(&z, zhdr, 2);
  for (int y = 0; y < h; y++) {
    stored(&z, NULL, 0, 0);
    stored(&z, NULL, 0, 0);
    stored(&z, raw + y * row, (uint32_t)row, y == h - 1);
  }
  zlib_trailer(&z, raw, row * h);
  write_rgb8_png(dir, "acc_empty_stored_blocks.png", w, h, &z);
  z_stream s;
  memset(&s, 0, sizeof s);
  if (deflateInit(&s, 6) != Z_OK) die("deflateInit failed");
  unsigned char *out = xmalloc(row * h * 2 + 1024);
  s.next_out = out, s.avail_out = (uInt)(row * h * 2 + 1024);
  for (int y = 0; y < h; y++) {
    s.next_in = raw + y * row, s.avail_in = (uInt)row;
    if (deflate(&s, y == h - 1 ? Z_FINISH : Z_SYNC_FLUSH) == Z_STREAM_ERROR) die("deflate failed");
  }
  z.n = 0;
  buf_put(&z, out, s.total_out);
  deflateEnd(&s);
  write_rgb8_png(dir, "acc_sync_flush_per_row.png", w, h, &z);
  unsigned char one[4] = {0, 200, 100, 50};
  z.n = 0;
  buf_put(&z, zhdr, 2);
  while (z.n < (1u << 20)) stored(&z, NULL, 0, 0);
  stored(&z, one, 4, 1);
  zlib_trailer(&z, one, 4);
  write_rgb8_png(dir, "acc_1x1_1mib_idat.png", 1, 1, &z);
  free(z.d), free(out), free(raw);
  return 0;
}

int main(int argc, char **argv) {
  if (argc == 3 && !strcmp(argv[1], "acceptance")) return acceptance(argv[2]);
  if (argc == 3 && !strcmp(argv[1], "groups")) return groups_mode(argv[2]);
  if (argc != 2) die("usage: golden_gen <out-dir> | golden_gen acceptance <out-dir> | golden_gen groups <out-dir>");
  const char *dir = argv[1];
  char mpath[1024];
  snprintf(mpath, sizeof mpath, "%s/golden.manifest", dir);
  manifest = fopen(mpath, "w");
  if (!manifest) die("cannot write manifest");
  fprintf(manifest, "# Generated by bench/media/c/golden_gen.c; do not edit.\n");
  fprintf(manifest, "# oracle libpng %s zlib %s libwebp %d.%d.%d\n", PNG_LIBPNG_VER_STRING, zlibVersion(),
          WebPGetDecoderVersion() >> 16, (WebPGetDecoderVersion() >> 8) & 255, WebPGetDecoderVersion() & 255);
  fprintf(manifest, "# kind file width height channels depth sha256(decoded bytes) details\n");
  static const int combos[][2] = {{0, 1}, {0, 2}, {0, 4}, {0, 8}, {0, 16}, {2, 8}, {2, 16}, {3, 1},
                                  {3, 2}, {3, 4}, {3, 8}, {4, 8}, {4, 16}, {6, 8}, {6, 16}};
  char name[256];
  uint32_t seed = 1;
  for (size_t i = 0; i < sizeof combos / sizeof combos[0]; i++)
    for (int il = 0; il < 2; il++) {
      PngSpec sp = {combos[i][0], combos[i][1], il, -1, 0, 0};
      snprintf(name, sizeof name, "png_ct%d_bd%d_%s.png", sp.ct, sp.bd, il ? "adam7" : "plain");
      emit_png(dir, name, il ? 33 : 37, il ? 29 : 19, sp, seed++);
    }
  static const char *fname[5] = {"none", "sub", "up", "avg", "paeth"};
  static const int fcombo[][2] = {{6, 8}, {0, 1}, {3, 4}, {2, 16}};
  for (int f = 0; f < 5; f++)
    for (int k = 0; k < 4; k++) {
      PngSpec sp = {fcombo[k][0], fcombo[k][1], 0, f, 0, 0};
      snprintf(name, sizeof name, "png_filter_%s_ct%d_bd%d.png", fname[f], sp.ct, sp.bd);
      emit_png(dir, name, 13 + 4 * k, 11 - k, sp, seed++);
    }
  static const int tcombo[][3] = {{0, 8, 0}, {0, 16, 0}, {2, 8, 0}, {2, 16, 0}, {3, 8, 0},
                                  {3, 2, 0}, {2, 8, 1}, {3, 4, 1}, {0, 2, 0}};
  for (size_t k = 0; k < sizeof tcombo / sizeof tcombo[0]; k++) {
    PngSpec sp = {tcombo[k][0], tcombo[k][1], tcombo[k][2], -1, 1, 0};
    snprintf(name, sizeof name, "png_trns_ct%d_bd%d_%s.png", sp.ct, sp.bd, sp.il ? "adam7" : "plain");
    emit_png(dir, name, 21, 17, sp, seed++);
  }
  struct { int ct, bd, il, w, h; } edge[] = {{6, 8, 1, 1, 1}, {0, 1, 0, 1, 1}, {0, 2, 0, 1, 37},
                                             {2, 8, 1, 37, 1}, {3, 1, 1, 3, 3}, {4, 16, 1, 2, 5}};
  for (size_t k = 0; k < sizeof edge / sizeof edge[0]; k++) {
    PngSpec sp = {edge[k].ct, edge[k].bd, edge[k].il, -1, 0, 0};
    snprintf(name, sizeof name, "png_edge_ct%d_bd%d_%dx%d_%s.png", sp.ct, sp.bd, edge[k].w, edge[k].h,
             sp.il ? "adam7" : "plain");
    emit_png(dir, name, edge[k].w, edge[k].h, sp, seed++);
  }
  PngSpec small_idat = {2, 8, 0, -1, 0, 64};
  emit_png(dir, "png_small_idat_ct2_bd8.png", 40, 30, small_idat, seed++);
  PngSpec small_idat_il = {6, 16, 1, -1, 0, 97};
  emit_png(dir, "png_small_idat_ct6_bd16_adam7.png", 19, 23, small_idat_il, seed++);
  emit_huffman_limits(dir, 4242);  // a fixed seed keeps the earlier vectors byte-identical

  struct { const char *name; WebpSpec sp; int w, h; } wv[] = {
      {"vp8l_photo_m0.webp", {0, 0, 0, 0}, 64, 48},     {"vp8l_photo_m4.webp", {0, 0, 4, 75}, 64, 48},
      {"vp8l_photo_m6.webp", {0, 0, 6, 100}, 61, 47},   {"vp8l_colors2.webp", {1, 2, 4, 75}, 45, 30},
      {"vp8l_colors4.webp", {1, 4, 4, 75}, 46, 31},     {"vp8l_colors16.webp", {1, 16, 4, 75}, 47, 32},
      {"vp8l_colors200.webp", {1, 200, 4, 75}, 48, 33}, {"vp8l_alpha_m2.webp", {2, 0, 2, 50}, 50, 40},
      {"vp8l_alpha_m6.webp", {2, 0, 6, 100}, 49, 41},   {"vp8l_tiles_m4.webp", {3, 0, 4, 75}, 64, 32},
      {"vp8l_tiles_m6.webp", {3, 0, 6, 100}, 64, 32},   {"vp8l_1x1.webp", {0, 0, 4, 75}, 1, 1},
      {"vp8l_1x29.webp", {2, 0, 4, 75}, 1, 29},         {"vp8l_29x1.webp", {1, 16, 4, 75}, 29, 1},
      {"vp8l_huff_len15.webp", {4, 21, 0, 0}, 170, 170}};
  for (size_t k = 0; k < sizeof wv / sizeof wv[0]; k++) emit_webp(dir, wv[k].name, wv[k].w, wv[k].h, wv[k].sp, seed++);
  emit_vp8l_table_limits(dir);
  if (webp_seen != 15u) {
    fprintf(stderr, "golden_gen: VP8L transforms seen 0x%x, need all four (0xf)\n", webp_seen);
    return 3;
  }
  if (!webp_cache_on || !webp_cache_off) die("VP8L set must contain files with and without a color cache");
  if (webp_maxlen != 15) die("VP8L set must contain a 15-bit Huffman code");
  fprintf(manifest, "# total %zu bytes\n", total_bytes);
  if (fclose(manifest)) die("cannot close manifest");
  printf("golden_gen: wrote %zu bytes of fixtures (VP8L transforms 0x%x, cache on %d, off %d)\n", total_bytes,
         webp_seen, webp_cache_on, webp_cache_off);
  return total_bytes <= 900u * 1024u ? 0 : 4;
}
