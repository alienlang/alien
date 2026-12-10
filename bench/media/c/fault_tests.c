// bench/media/c/fault_tests.c -- fault tests of the oracle harness (design Section 9.1); fault-test builds only.
//
// Built with -DMEDIA_FAULT_BUILD against a libwebp whose WEBP_MAX_ALLOCABLE_MEMORY is lowered to 1 MiB (patched like
// the harness build), with bench/media/c/oracle.c included, so every test drives the production tracks and asserts
// the outcome that media_outcome (alloc_hooks.h) assigns:
//   precedence               every step of the classification precedence, including an unexplained out-of-memory
//   cap      <512x512.webp>  the cap refuses the 1,083,392-byte ARGB cache (the 1,048,576-byte RGBA output fits): scap,
//                            with that refused size recorded and no request of that size reaching the allocator
//   inject   <small.webp>    an injected NULL inside WebPSafeMalloc (the malloc hook only): a harness failure, never a
//                            refusal; inject-calloc does the same through WebPSafeCalloc
//   probe-null <small.webp>  an injected NULL at each allocation of the diagnostic group probe: a harness failure
//   probe-bind <lossy.webp>  the diagnostics skip a VP8L chunk after a lossy image chunk (libwebp decodes the lossy
//                            one) and an over-limit VP8L header (writes <lossy.webp>.bind.webp)
//   pngwarn  <base.png>      an injected NULL on libpng's zTXt path: a harness failure although the decode succeeds
//   pngcap   <base.png>      a lowered chunk cap skips a large zTXt: an acceptance with the normal-cap pixels (sha=)
//   pngmixed <base.png>      a chunk-cap warning followed by a fatal data error: an ordinary rejection
//   warnheavy <gama.png> <phys.png>  4,096 warnings keep exact tagged counts but only 16 examples; both decode
//   trnsbound <rgb8.png>     otherwise identical RGB8 files without and with tRNS around a lowered byte limit
//   mkztxt   <base.png> <out>  writes the zTXt-augmented PNG the pngcap test decodes (for the Alien comparison)
//   mkraw    <out> <w> <h>   writes a deterministic RGBA8 raster for the cap fixture
// Each test prints "FAULT_OK <name> ..." or exits nonzero with a reason.

#define ORACLE_NO_MAIN
#include "oracle.c"

static int fail(const char *m) {
  fprintf(stderr, "fault test failed: %s\n", m);
  return 1;
}

static int expect(int got, int want, const char *what) {
  if (got == want) return 0;
  fprintf(stderr, "fault test failed: %s: outcome %s, expected %s\n", what, media_outcome_name(got), media_outcome_name(want));
  return 1;
}

static int t_precedence(void) {
  int bad = expect(media_outcome(1, 0, 0, 1, 0), MEDIA_HARNESS, "decoded with a recorded NULL") +
            expect(media_outcome(1, 0, 0, 0, 0), MEDIA_ACCEPT, "decoded") +
            expect(media_outcome(0, 1, 1, 0, 1), MEDIA_LIMIT, "limit before cap and out-of-memory") +
            expect(media_outcome(0, 0, 1, 0, 1), MEDIA_SCAP, "cap signal before out-of-memory") +
            expect(media_outcome(0, 0, 1, 0, 0), MEDIA_HARNESS, "unexplained out-of-memory") +
            expect(media_outcome(0, 0, 0, 0, 0), MEDIA_REJECT, "ordinary rejection");
  if (bad) return 1;
  printf("FAULT_OK precedence 6 cases\n");
  return 0;
}

static unsigned char *slurp(const char *p, size_t *n) {
  unsigned char *d = read_all(p, n);
  if (!d) exit(fail("cannot read input"));
  return d;
}

static int t_cap(const char *path) {
  size_t n;
  unsigned char *d = slurp(path, &n);
  char h[65];
  int st;
  media_largest_request = 0;
  int o = webp_track(d, n, h, &st);
  free(d);
  if (expect(o, MEDIA_SCAP, "the 1 MiB cap on the 512x512 ARGB cache")) return 1;
  if (media_last_refused != 1083392u) return fail("the refused request is not the 512x512 ARGB cache (1,083,392 bytes)");
  if (media_largest_request >= 1083392u) return fail("a request of the refused size reached the allocator");
  printf("FAULT_OK cap outcome=scap refused=%llu status=%d\n", (unsigned long long)media_last_refused, st);
  return 0;
}

// The diagnostic group probe under an injected NULL at each of its allocations in turn (VP8LNew, then each one inside
// VP8LDecodeHeader): every injection must flag a harness failure, and the clean run after the last must not.
static int t_probe_null(const char *path) {
  size_t n;
  unsigned char *d = slurp(path, &n);
  int injected = 0, clean = 0;
  for (long k = 1; k < 100000 && !clean; k++) {
    harness_seen = 0;
    media_fail_countdown = k;
    int g = vp8l_groups(d + 20, n - 20);
    long left = media_fail_countdown;
    media_fail_countdown = 0;
    if (left > 0) {  // the probe made fewer than k hooked allocations: this run had no injection
      if (harness_seen || g < 1) {
        fprintf(stderr, "FAULT_FAIL probe-null: the uninjected probe returned %d with harness flag %d\n", g, harness_seen);
        free(d);
        return 1;
      }
      clean = 1;
    } else if (!harness_seen) {
      fprintf(stderr, "FAULT_FAIL probe-null: a NULL at allocation %ld returned %d without a harness flag\n", k, g);
      free(d);
      return 1;
    } else {
      injected++;
    }
  }
  free(d);
  if (!clean || injected < 2) {
    fprintf(stderr, "FAULT_FAIL probe-null: %d injections, clean run %d (expected at least VP8LNew and one header allocation)\n", injected, clean);
    return 1;
  }
  printf("FAULT_OK probe-null a NULL at each of the group probe's %d allocations is flagged as a harness failure\n", injected);
  return 0;
}

// Little-endian u32 into p.
static void put_le32(unsigned char *p, uint32_t v) {
  p[0] = (unsigned char)v, p[1] = (unsigned char)(v >> 8), p[2] = (unsigned char)(v >> 16), p[3] = (unsigned char)(v >> 24);
}

// A VP8L chunk whose 5-byte header declares 4000x4000 (above the pixel limit), padded to an even size.
static size_t over_limit_vp8l(unsigned char *out) {
  memcpy(out, "VP8L", 4);
  put_le32(out + 4, 5);
  out[8] = 0x2f;
  put_le32(out + 9, 3999u | 3999u << 14);
  out[13] = 0;  // the pad byte
  return 14;
}

static int t_probe_bind(const char *lossy) {
  size_t n;
  unsigned char *d = slurp(lossy, &n);
  if (n < 20 || memcmp(d + 12, "VP8 ", 4)) return fail("probe-bind needs a simple lossy WebP file");
  uint32_t sz = (uint32_t)d[16] | (uint32_t)d[17] << 8 | (uint32_t)d[18] << 16 | (uint32_t)d[19] << 24;
  size_t vp8 = 8 + (size_t)sz + (sz & 1);
  if (12 + vp8 > n) return fail("probe-bind: truncated lossy chunk");
  unsigned char *a = malloc(12 + vp8 + 14);
  if (!a) return fail("probe-bind: allocation");
  memcpy(a, d, 12);
  memcpy(a + 12, d + 12, vp8);
  size_t an = 12 + vp8 + over_limit_vp8l(a + 12 + vp8);
  put_le32(a + 4, (uint32_t)(an - 8));
  long long cs, rest, off;
  vp8l_find(a, an, &cs, &rest, &off);  // libwebp decodes the first image chunk, the lossy one
  free(a), free(d);
  if (cs != -1) {
    fprintf(stderr, "FAULT_FAIL probe-bind: a VP8L chunk after a lossy image chunk was selected (size %lld)\n", cs);
    return 1;
  }
  unsigned char b[26];
  memcpy(b, "RIFF", 4), memcpy(b + 8, "WEBP", 4);
  size_t bn = 12 + over_limit_vp8l(b + 12);
  put_le32(b + 4, (uint32_t)(bn - 8));
  char path[4096];
  snprintf(path, sizeof path, "%s.bind.webp", lossy);
  FILE *f = fopen(path, "wb");
  if (!f || fwrite(b, 1, bn, f) != bn || fclose(f)) return fail("probe-bind: cannot write the over-limit header file");
  harness_seen = 0;
  inspect_out = stderr;  // keep this test's stdout to its one FAULT_OK line
  int ir = inspect_one(path);
  inspect_out = NULL;
  if (ir != INSPECT_SKIPPED || harness_seen) {
    fprintf(stderr, "FAULT_FAIL probe-bind: the inspection of an over-limit VP8L header returned %d (harness %d)\n", ir, harness_seen);
    return 1;
  }
  printf("FAULT_OK probe-bind the diagnostics skip a VP8L chunk after a lossy image chunk and an over-limit VP8L header\n");
  return 0;
}

// An injected NULL at the first request through one recording hook (WebPSafeMalloc's or WebPSafeCalloc's): the
// decode must be a harness failure, that hook must be the one that returned the NULL, and no cap refusal may explain it.
static int t_inject_hook(const char *path, int kind, const char *name) {
  size_t n;
  unsigned char *d = slurp(path, &n);
  char h[65];
  int st;
  media_fail_kind = kind, media_fail_hit = 0, media_fail_countdown = 1;
  int o = webp_track(d, n, h, &st);
  int hit = media_fail_hit;
  media_fail_countdown = 0, media_fail_kind = 0;
  free(d);
  if (expect(o, MEDIA_HARNESS, kind == MEDIA_HOOK_MALLOC ? "an injected NULL in WebPSafeMalloc" : "an injected NULL in WebPSafeCalloc")) return 1;
  if (hit != kind || media_null_returns < 1 || media_cap_refusals != 0) {
    fprintf(stderr, "FAULT_FAIL %s: hook=%d null_returns=%lu cap_refusals=%lu\n", name, hit, media_null_returns, media_cap_refusals);
    return 1;
  }
  printf("FAULT_OK %s outcome=harness status=%d null_returns=%lu cap_refusals=0 hook=%s\n", name, st, media_null_returns,
         kind == MEDIA_HOOK_MALLOC ? "WebPSafeMalloc" : "WebPSafeCalloc");
  return 0;
}

static int t_inject(const char *path) { return t_inject_hook(path, MEDIA_HOOK_MALLOC, "inject"); }

// A copy of base with a zTXt chunk of text_len decompressed bytes inserted before the first IDAT.
static unsigned char *with_ztxt(const unsigned char *b, size_t n, size_t text_len, size_t *out_n) {
  size_t idat = find_chunk(b, n, 8, "IDAT");
  unsigned char *text = malloc(text_len), *z = malloc(compressBound(text_len) + 16);
  for (size_t i = 0; i < text_len; i++) text[i] = (unsigned char)('a' + i % 26);
  uLongf zl = compressBound(text_len);
  if (!idat || compress(z, &zl, text, text_len) != Z_OK) exit(fail("cannot build the zTXt fixture"));
  size_t plen = 9 + zl;  // "Comment" NUL, compression method 0, zlib stream
  unsigned char *o = malloc(n + 12 + plen);
  memcpy(o, b, idat);
  unsigned char *c = o + idat;
  put_be32(c, (uint32_t)plen);
  memcpy(c + 4, "zTXt", 4);
  memcpy(c + 8, "Comment", 7);
  c[15] = 0, c[16] = 0;
  memcpy(c + 17, z, zl);
  put_be32(c + 8 + plen, (uint32_t)crc32(0, c + 4, (uInt)(4 + plen)));
  memcpy(c + 12 + plen, b + idat, n - idat);
  *out_n = n + 12 + plen;
  free(text), free(z);
  return o;
}

static int t_pngwarn(const unsigned char *b, size_t n) {
  size_t zn, ol;
  unsigned char *z = with_ztxt(b, n, 4096, &zn), *px = NULL;
  PngIo io;
  for (long k = 1; k < 64; k++) {
    media_fail_countdown = k;
    int o = png_track(z, zn, 0, &io, &px, &ol, NULL, NULL);
    long left = media_fail_countdown;
    int decoded = px != NULL;
    media_fail_countdown = 0;
    free(px);
    px = NULL;
    if (left == 0 && decoded && io.warnings > 0 && o == MEDIA_HARNESS) {
      printf("FAULT_OK pngwarn allocation=%ld warning=%s outcome=harness (the decode itself succeeded)\n", k, io.kept_text[0]);
      free(z);
      return 0;
    }
  }
  free(z);
  return fail("no injected libpng allocation failure was downgraded to a warning on a successful decode");
}

static int t_pngcap(const unsigned char *b, size_t n) {
  size_t zn, l1, l2;
  unsigned char *z = with_ztxt(b, n, 4096, &zn), *p1 = NULL, *p2 = NULL;
  PngIo io;
  int r1 = png_track(z, zn, 0, &io, &p1, &l1, NULL, NULL);
  oracle_chunk_max = 64;
  int r2 = png_track(z, zn, 0, &io, &p2, &l2, NULL, NULL);
  oracle_chunk_max = 8u << 20;
  int same = r1 == MEDIA_ACCEPT && r2 == MEDIA_ACCEPT && l1 == l2 && !memcmp(p1, p2, l1);
  char h[65] = "-";
  if (p2) sha256_hex(p2, l2, h);
  free(p1), free(p2), free(z);
  if (!same) return fail("the capped decode is not an acceptance with the normal-cap pixels");
  if (!io.chunk_cap) return fail("the lowered chunk cap produced no chunk-cap warning");
  printf("FAULT_OK pngcap outcome=acc warning=%s sha=%s\n", io.kept_text[0], h);
  return 0;
}

static int t_pngmixed(const unsigned char *b, size_t n) {
  size_t zn, ol;
  unsigned char *z = with_ztxt(b, n, 4096, &zn), *px = NULL;
  size_t idat = find_chunk(z, zn, 8, "IDAT");
  uint32_t ilen = be32(z + idat);
  z[idat + 8] ^= 0x0f;  // corrupt the zlib header and keep the chunk CRC valid
  put_be32(z + idat + 8 + ilen, (uint32_t)crc32(0, z + idat + 4, 4 + ilen));
  PngIo io;
  oracle_chunk_max = 64;
  int o = png_track(z, zn, 0, &io, &px, &ol, NULL, NULL);
  oracle_chunk_max = 8u << 20;
  free(px), free(z);
  if (expect(o, MEDIA_REJECT, "a chunk-cap warning followed by a fatal data error")) return 1;
  if (!io.chunk_cap) return fail("the chunk-cap warning was missing");
  printf("FAULT_OK pngmixed outcome=rej warning=%s error=%s\n", io.kept_text[0], io.error);
  return 0;
}

static int t_warnheavy(const char *gama, const char *phys) {
  size_t n1, n2, l1, l2;
  unsigned char *d1 = slurp(gama, &n1), *d2 = slurp(phys, &n2), *p1 = NULL, *p2 = NULL;
  PngIo a, b;
  int o1 = png_track(d1, n1, 0, &a, &p1, &l1, NULL, NULL);
  int o2 = png_track(d2, n2, 0, &b, &p2, &l2, NULL, NULL);
  free(p1), free(p2), free(d1), free(d2);
  if (expect(o1, MEDIA_ACCEPT, "4,096 zero-length gAMA chunks") || expect(o2, MEDIA_ACCEPT, "4,096 zero-length pHYs chunks")) return 1;
  if (a.warnings < 4096 || b.warnings < 4096) return fail("fewer warnings than chunks");
  if (a.kept != KEPT_WARNINGS || b.kept != KEPT_WARNINGS) return fail("the kept examples are not bounded at 16");
  if (a.user_limit + a.chunk_cap + a.other != a.warnings) return fail("the tagged counts do not add up");
  printf("FAULT_OK warnheavy gama_warnings=%lu phys_warnings=%lu kept=%d omitted=%lu\n", a.warnings, b.warnings, a.kept,
         a.warnings - (unsigned long)a.kept);
  return 0;
}

static int t_trnsbound(const unsigned char *b, size_t n) {
  if (n < 29 || b[25] != 2 || b[24] != 8) return fail("the tRNS boundary test needs an RGB8 PNG");
  size_t idat = find_chunk(b, n, 8, "IDAT");
  unsigned char *t = malloc(n + 18), *px = NULL;
  memcpy(t, b, idat);
  unsigned char *c = t + idat;
  put_be32(c, 6);
  memcpy(c + 4, "tRNS", 4);
  memset(c + 8, 0, 6);
  put_be32(c + 14, (uint32_t)crc32(0, c + 4, 10));
  memcpy(c + 18, b + idat, n - idat);
  uint64_t rgb_bytes = (uint64_t)be32(b + 16) * be32(b + 20) * 3;
  PngIo io;
  size_t ol;
  oracle_png_max_bytes = rgb_bytes;  // RGB8 fits exactly; the tRNS-expanded RGBA8 raster does not
  int o1 = png_track(b, n, 0, &io, &px, &ol, NULL, NULL);
  free(px);
  px = NULL;
  int o2 = png_track(t, n + 18, 0, &io, &px, &ol, NULL, NULL);
  oracle_png_max_bytes = PNG_MAX_BYTES;
  free(px), free(t);
  if (expect(o1, MEDIA_ACCEPT, "RGB8 at the byte limit") || expect(o2, MEDIA_LIMIT, "the same RGB8 with tRNS")) return 1;
  printf("FAULT_OK trnsbound limit=%llu rgb8=acc rgb8+tRNS=lim\n", (unsigned long long)rgb_bytes);
  return 0;
}

int main(int argc, char **argv) {
  if (argc == 2 && !strcmp(argv[1], "precedence")) return t_precedence();
  if (argc == 5 && !strcmp(argv[1], "mkraw")) {
    int w = atoi(argv[3]), h = atoi(argv[4]);
    unsigned char *px = malloc((size_t)w * h * 4);
    for (int i = 0; i < w * h; i++)
      px[4 * i] = (unsigned char)(i * 7), px[4 * i + 1] = (unsigned char)(i / w * 3), px[4 * i + 2] = (unsigned char)(i % 251),
      px[4 * i + 3] = (unsigned char)(i % 3 ? 255 : 128);
    FILE *f = fopen(argv[2], "wb");
    if (!f || fwrite(px, 1, (size_t)w * h * 4, f) != (size_t)w * h * 4 || fclose(f)) return fail("cannot write raster");
    return 0;
  }
  if (argc == 4 && !strcmp(argv[1], "mkztxt")) {
    size_t n, zn;
    unsigned char *b = slurp(argv[2], &n), *z = with_ztxt(b, n, 4096, &zn);
    FILE *f = fopen(argv[3], "wb");
    if (!f || fwrite(z, 1, zn, f) != zn || fclose(f)) return fail("cannot write the zTXt fixture");
    return 0;
  }
  if (argc == 4 && !strcmp(argv[1], "warnheavy")) return t_warnheavy(argv[2], argv[3]);
  if (argc != 3) return fail("usage: see the header comment of bench/media/c/fault_tests.c");
  if (!strcmp(argv[1], "cap")) return t_cap(argv[2]);
  if (!strcmp(argv[1], "inject")) return t_inject(argv[2]);
  if (!strcmp(argv[1], "inject-calloc")) return t_inject_hook(argv[2], MEDIA_HOOK_CALLOC, "inject-calloc");
  if (!strcmp(argv[1], "probe-null")) return t_probe_null(argv[2]);
  if (!strcmp(argv[1], "probe-bind")) return t_probe_bind(argv[2]);
  size_t n = 0;
  unsigned char *b = slurp(argv[2], &n);
  if (!strcmp(argv[1], "pngwarn")) return t_pngwarn(b, n);
  if (!strcmp(argv[1], "pngcap")) return t_pngcap(b, n);
  if (!strcmp(argv[1], "pngmixed")) return t_pngmixed(b, n);
  if (!strcmp(argv[1], "trnsbound")) return t_trnsbound(b, n);
  return fail("unknown fault test");
}
