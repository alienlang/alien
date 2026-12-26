// bench/media/c/golden_gen.c -- what the golden generator (bench/media/golden_gen.aln) still needs a C compiler for.
//
// golden_gen.aln makes every pattern, packs every row, writes every file and the manifest, and calls zlib and libwebp's
// public encoder and decoder itself. This file keeps three things:
//
// - libpng's write and read sequences. libpng reports an error by longjmp'ing to a setjmp in the caller, so that C frame
//   has to stay live for the whole sequence, and the jump must not cross an Alien callback trampoline. The I/O callbacks
//   live here for the same reason: the reader calls png_error at end of input.
// - The macros and static inline functions that are not symbols the generator can call: PNG_LIBPNG_VER_STRING,
//   deflateInit and deflateInit2 (which pass the zlib version and the size of z_stream), WebPConfigInit and
//   WebPPictureInit (which pass the encoder ABI version), and the address of WebPMemoryWrite.
// - libwebp's own VP8L header decode, which needs its private headers and the layout of its decoder and Huffman tables.
//
// Each function returns 0 on success, 1 when the library refused, and 2 when an allocation failed. The libpng
// functions also return 3 when libpng warned, with its first warning in the caller's 256-byte buffer, because a
// warning can mean libpng quietly dropped something the manifest would still claim. The generator turns those into
// the messages and exit codes that the C generator had, so a library refusal never reads as out of memory.
// golden_abi.aln and golden_build.aln check the offsets, sizes, constants and prototypes the generator uses against
// these headers at build time.

#include <png.h>
#include <setjmp.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <webp/decode.h>
#include <webp/encode.h>
#include <zlib.h>

#include "src/dec/vp8i_dec.h"
#include "src/dec/vp8li_dec.h"

// ------------------------------------------------------------------------------------------------ macros and inlines
const char *media_png_version(void) { return PNG_LIBPNG_VER_STRING; }

int media_deflate_init(z_stream *st, int level) { return deflateInit(st, level); }

int media_deflate_init2(z_stream *st, int level, int method, int window_bits, int mem_level, int strategy) {
  return deflateInit2(st, level, method, window_bits, mem_level, strategy);
}

int media_webp_config_init(WebPConfig *cfg) { return WebPConfigInit(cfg); }

int media_webp_picture_init(WebPPicture *pic) { return WebPPictureInit(pic); }

WebPWriterFunction media_webp_memory_write(void) { return WebPMemoryWrite; }

// ------------------------------------------------------------------------------------------------ libpng, under setjmp
typedef struct {
  unsigned char *d;
  size_t n, cap;
  int oom;
} Buf;

typedef struct {
  const unsigned char *d;
  size_t n, pos;
} Rd;

static void *alloc(size_t n) { return malloc(n ? n : 1); }

// Records libpng's first warning in the caller's buffer instead of printing it and carrying on, which is what the
// old generator did. The sequence finishes, so cleanup stays simple, and the caller then refuses its output.
static void png_warn(png_structp p, png_const_charp message) {
  char *warning = png_get_error_ptr(p);
  if (warning && !warning[0]) {
    strncpy(warning, message, 255);
    warning[255] = 0;
  }
}

static void png_wr(png_structp p, png_bytep d, png_size_t n) {
  Buf *b = png_get_io_ptr(p);
  if (b->n + n > b->cap) {
    size_t cap = (b->n + n) * 2 + 64;
    unsigned char *grown = realloc(b->d, cap);
    if (!grown) {
      b->oom = 1;
      longjmp(png_jmpbuf(p), 1);  // no libpng error text: the generator reports the allocation failure itself
    }
    b->d = grown;
    b->cap = cap;
  }
  if (n) memcpy(b->d + b->n, d, n);
  b->n += n;
}

static void png_fl(png_structp p) { (void)p; }

static void png_rd(png_structp p, png_bytep out, png_size_t n) {
  Rd *r = png_get_io_ptr(p);
  if (r->pos + n > r->n) png_error(p, "eof");
  if (n) memcpy(out, r->d + r->pos, n);
  r->pos += n;
}

// Writes the rows the generator packed (h rows of rb bytes) as a PNG in a fresh buffer. The generator has already
// decided the palette, palette alpha and tRNS key, so each is either given or NULL here.
int media_png_write(int w, int h, int bd, int ct, int interlace, int filter, int64_t idat_buf, const png_color *pal,
                    int npal, const png_byte *pal_a, int pal_a_n, const png_color_16 *key, unsigned char *rows,
                    int64_t rb, unsigned char **out, int64_t *out_n, char *warning) {
  Buf *b = calloc(1, sizeof *b);
  if (!b) return 2;
  png_structp png = png_create_write_struct(PNG_LIBPNG_VER_STRING, warning, NULL, png_warn);
  if (!png) {
    free(b);
    return 1;
  }
  png_infop info = png_create_info_struct(png);
  if (!info) {
    png_destroy_write_struct(&png, NULL);
    free(b);
    return 1;
  }
  png_bytep *volatile rp = NULL;
  if (setjmp(png_jmpbuf(png))) {
    int status = b->oom ? 2 : 1;
    png_destroy_write_struct(&png, &info);
    free(rp);
    free(b->d);
    free(b);
    return status;
  }
  png_set_write_fn(png, b, png_wr, png_fl);
  png_set_IHDR(png, info, (png_uint_32)w, (png_uint_32)h, bd, ct, interlace, PNG_COMPRESSION_TYPE_DEFAULT,
               PNG_FILTER_TYPE_DEFAULT);
  if (pal) png_set_PLTE(png, info, pal, npal);
  if (pal_a) png_set_tRNS(png, info, pal_a, pal_a_n, NULL);
  else if (key) png_set_tRNS(png, info, NULL, 0, key);
  png_set_filter(png, PNG_FILTER_TYPE_BASE, filter);
  if (idat_buf) png_set_compression_buffer_size(png, (size_t)idat_buf);
  png_write_info(png, info);
  rp = alloc(sizeof(png_bytep) * (size_t)h);
  if (!rp) {
    b->oom = 1;
    longjmp(png_jmpbuf(png), 1);
  }
  for (int y = 0; y < h; y++) rp[y] = rows + (size_t)y * (size_t)rb;
  png_write_image(png, rp);
  png_write_end(png, NULL);
  png_destroy_write_struct(&png, &info);
  free(rp);
  if (warning[0]) {
    free(b->d);
    free(b);
    return 3;
  }
  *out = b->d;
  *out_n = (int64_t)b->n;
  free(b);
  return 0;
}

// Decodes a PNG with libpng into the layout Alien's decoder returns: palette to RGB or RGBA, gray below 8 bits scaled
// to 8 bits, tRNS to alpha and 16-bit samples big-endian. Returns 1 on a libpng error and 3 on a warning.
int media_png_read(const unsigned char *d, int64_t n, int64_t *w, int64_t *h, int64_t *ch, int64_t *depth,
                   unsigned char **out, int64_t *out_n, char *warning) {
  png_structp png = png_create_read_struct(PNG_LIBPNG_VER_STRING, warning, NULL, png_warn);
  if (!png) return 1;
  png_infop info = png_create_info_struct(png);
  if (!info) {
    png_destroy_read_struct(&png, NULL, NULL);
    return 1;
  }
  unsigned char *volatile pix = NULL;
  png_bytep *volatile rows = NULL;
  volatile int oom = 0;
  if (setjmp(png_jmpbuf(png))) {
    png_destroy_read_struct(&png, &info, NULL);
    free(pix);
    free(rows);
    return oom ? 2 : 1;
  }
  Rd r = {d, (size_t)n, 0};
  png_set_read_fn(png, &r, png_rd);
  png_read_info(png, info);
  int ct = png_get_color_type(png, info), bd = png_get_bit_depth(png, info);
  if (ct == PNG_COLOR_TYPE_PALETTE) png_set_palette_to_rgb(png);
  if (ct == PNG_COLOR_TYPE_GRAY && bd < 8) png_set_expand_gray_1_2_4_to_8(png);
  if (png_get_valid(png, info, PNG_INFO_tRNS)) png_set_tRNS_to_alpha(png);
  (void)png_set_interlace_handling(png);
  png_read_update_info(png, info);
  size_t rb = png_get_rowbytes(png, info);
  *w = png_get_image_width(png, info);
  *h = png_get_image_height(png, info);
  *ch = png_get_channels(png, info);
  *depth = png_get_bit_depth(png, info);
  pix = alloc(rb * (size_t)*h);
  rows = alloc(sizeof(png_bytep) * (size_t)*h);
  if (!pix || !rows) {
    oom = 1;
    longjmp(png_jmpbuf(png), 1);
  }
  for (int64_t y = 0; y < *h; y++) rows[y] = pix + (size_t)y * rb;
  png_read_image(png, rows);
  png_read_end(png, NULL);
  png_destroy_read_struct(&png, &info, NULL);
  free(rows);
  if (warning[0]) {
    free(pix);
    return 3;
  }
  *out = pix;
  *out_n = (int64_t)(rb * (size_t)*h);
  return 0;
}

// ------------------------------------------------------------------------------------------------ libwebp internals
// Reads libwebp's own header decode of a VP8L chunk: the transform bitset, the main color-cache size, and the longest
// main-image Huffman code length (from the root tables: an entry that points to a second-level table carries the root
// bits plus that table's bits, which is the longest code below it). Returns 1 when libwebp refuses the header.
int media_vp8l_inspect(const unsigned char *d, int64_t n, int64_t *transforms, int64_t *cache, int64_t *maxlen) {
  VP8Io io;
  VP8InitIo(&io);
  io.data = d;
  io.data_size = (size_t)n;
  VP8LDecoder *dec = VP8LNew();
  if (!dec || !VP8LDecodeHeader(dec, &io)) {
    VP8LDelete(dec);
    return 1;
  }
  *transforms = dec->transforms_seen;
  *cache = dec->hdr.color_cache_size;
  *maxlen = 0;
  for (int g = 0; g < dec->hdr.num_htree_groups; g++)
    for (int t = 0; t < HUFFMAN_CODES_PER_META_CODE; t++)
      for (int i = 0; i < (1 << HUFFMAN_TABLE_BITS); i++)
        if (dec->hdr.htree_groups[g].htrees[t][i].bits > *maxlen) *maxlen = dec->hdr.htree_groups[g].htrees[t][i].bits;
  VP8LDelete(dec);
  return 0;
}
