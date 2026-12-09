// bench/media/c/yuv_arm.c -- the libyuv reference arm (design Sections 2 and 7.4): reference-only camera rows until
// W5 lands Alien's camera pipeline, and the libyuv C-path golden data of Section 9.5.
//
// Usage: yuv_arm time <stage> <rgb-1920x1080-file> <reps> <reused|fresh>
//          stage: nv21-rgba | bilinear-720p | box-480x270 | rgba-gray. Prints "ns=<samples> bytes=<n> meta=<geometry>"
//          after one untimed warm-up. "reused" writes into a destination allocated and touched before timing (the
//          camera ring-buffer contract); "fresh" allocates a zeroed destination inside the timed region.
//        yuv_arm golden <out-dir>
//          Writes nv21_64x48.yuv and prints the libyuv C-path digests of Section 9.5: the RGBA output of I444ToABGR on
//          the 65^3 grid of Y, U, V triples (every 4th value per channel plus 255), and the RGBA output of NV21ToABGR on
//          the 64x48 frame. MaskCpuFlags(1) disables every SIMD path, so the digests are the portable C rows'.
//
// The input frame is the photo raster in libyuv's naming: RGB bytes are "RAW", RGBA bytes are "ABGR"; the NV21 frame is
// derived from it with ABGRToI420 and I420ToNV21, both outside the timed region.

#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "libyuv.h"
#include "sha256.h"

#define W 1920
#define H 1080

static void die(const char *m) {
  fprintf(stderr, "yuv_arm: %s\n", m);
  exit(2);
}

static void *xcalloc(size_t n) {
  void *p = calloc(n ? n : 1, 1);
  if (!p) die("allocation failed (a harness failure)");
  return p;
}

static uint64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

typedef struct {
  uint8_t *rgba, *y, *vu;  // immutable inputs
} Frame;

// Loads the RGB raster and derives the RGBA and NV21 inputs.
static Frame load_frame(const char *path) {
  FILE *f = fopen(path, "rb");
  uint8_t *rgb = xcalloc((size_t)W * H * 3), *argb = xcalloc((size_t)W * H * 4);
  if (!f || fread(rgb, 1, (size_t)W * H * 3, f) != (size_t)W * H * 3) die("cannot read the 1920x1080 RGB raster");
  fclose(f);
  Frame fr = {xcalloc((size_t)W * H * 4), xcalloc((size_t)W * H), xcalloc((size_t)W * H / 2)};
  uint8_t *u = xcalloc((size_t)W * H / 4), *v = xcalloc((size_t)W * H / 4);
  if (RAWToARGB(rgb, W * 3, argb, W * 4, W, H) || ARGBToABGR(argb, W * 4, fr.rgba, W * 4, W, H) ||
      ABGRToI420(fr.rgba, W * 4, fr.y, W, u, W / 2, v, W / 2, W, H) ||
      I420ToNV21(fr.y, W, u, W / 2, v, W / 2, fr.y, W, fr.vu, W, W, H))
    die("libyuv input conversion failed");
  free(rgb), free(argb), free(u), free(v);
  return fr;
}

typedef struct {
  size_t bytes;
  int ow, oh, ch;
} Shape;

static Shape shape_of(const char *stage) {
  if (!strcmp(stage, "nv21-rgba")) return (Shape){(size_t)W * H * 4, W, H, 4};
  if (!strcmp(stage, "bilinear-720p")) return (Shape){(size_t)1280 * 720 * 4, 1280, 720, 4};
  if (!strcmp(stage, "box-480x270")) return (Shape){(size_t)480 * 270 * 4, 480, 270, 4};
  if (!strcmp(stage, "rgba-gray")) return (Shape){(size_t)W * H, W, H, 1};
  die("unknown stage");
  return (Shape){0, 0, 0, 0};
}

// One stage call into dst; returns libyuv's status.
static int run_stage(const char *stage, const Frame *fr, uint8_t *dst) {
  if (!strcmp(stage, "nv21-rgba")) return NV21ToABGR(fr->y, W, fr->vu, W, dst, W * 4, W, H);
  if (!strcmp(stage, "bilinear-720p")) return ARGBScale(fr->rgba, W * 4, W, H, dst, 1280 * 4, 1280, 720, kFilterBilinear);
  if (!strcmp(stage, "box-480x270")) return ARGBScale(fr->rgba, W * 4, W, H, dst, 480 * 4, 480, 270, kFilterBox);
  return ABGRToJ400(fr->rgba, W * 4, dst, W, W, H);
}

static int time_mode(const char *stage, const char *path, int reps, int fresh) {
  if (reps < 1) die("reps must be positive");
  Frame fr = load_frame(path);
  Shape sh = shape_of(stage);
  uint8_t *dst = xcalloc(sh.bytes);
  memset(dst, 1, sh.bytes);
  if (run_stage(stage, &fr, dst)) die("libyuv stage failed");  // the untimed warm-up
  uint64_t *t = xcalloc(sizeof(uint64_t) * (size_t)reps);
  unsigned sink = 0;
  for (int r = 0; r < reps; r++) {
    uint8_t *o = dst;
    uint64_t a = now_ns();
    if (fresh) o = xcalloc(sh.bytes);
    int st = run_stage(stage, &fr, o);
    t[r] = now_ns() - a;
    if (st) die("libyuv stage failed");
    sink += o[(size_t)r % sh.bytes];
    if (fresh) free(o);
  }
  printf("ns=");
  for (int r = 0; r < reps; r++) printf(r ? ",%llu" : "%llu", (unsigned long long)t[r]);
  printf(" bytes=%zu meta=%dx%dx%dx8 sink=%u\n", sh.bytes, sh.ow, sh.oh, sh.ch, sink);
  return 0;
}

// The Section 9.5 grid value k of 65: every 4th value, then 255.
static uint8_t grid(int k) { return (uint8_t)(k == 64 ? 255 : 4 * k); }

static int golden_mode(const char *dir) {
  MaskCpuFlags(1);  // the portable C rows only
  int gw = 65, gh = 65 * 65;
  uint8_t *y = xcalloc((size_t)gw * gh), *u = xcalloc((size_t)gw * gh), *v = xcalloc((size_t)gw * gh);
  for (int r = 0; r < gh; r++)
    for (int c = 0; c < gw; c++) {
      size_t i = (size_t)r * gw + c;
      y[i] = grid(c), u[i] = grid(r / 65), v[i] = grid(r % 65);
    }
  uint8_t *out = xcalloc((size_t)gw * gh * 4);
  if (I444ToABGR(y, gw, u, gw, v, gw, out, gw * 4, gw, gh)) die("I444ToABGR failed");
  char hex[65];
  sha256_hex(out, (size_t)gw * gh * 4, hex);
  printf("yuv-grid i444-to-rgba bt601-limited c-path triples=274625 sha256=%s\n", hex);
  int fw = 64, fh = 48;
  size_t fn = (size_t)fw * fh * 3 / 2;
  uint8_t *nv = xcalloc(fn), *rgba = xcalloc((size_t)fw * fh * 4);
  uint32_t s = 20261210;
  for (size_t i = 0; i < fn; i++) {
    s = s * 1664525u + 1013904223u;
    nv[i] = (uint8_t)(i < (size_t)fw * fh ? (i % fw) * 3 + (i / fw) * 2 + (s >> 29) : 64 + (s >> 26));
  }
  char path[1024];
  snprintf(path, sizeof path, "%s/nv21_64x48.yuv", dir);
  FILE *f = fopen(path, "wb");
  if (!f || fwrite(nv, 1, fn, f) != fn || fclose(f)) die("cannot write nv21_64x48.yuv");
  if (NV21ToABGR(nv, fw, nv + (size_t)fw * fh, fw, rgba, fw * 4, fw, fh)) die("NV21ToABGR failed");
  sha256_hex(rgba, (size_t)fw * fh * 4, hex);
  printf("nv21 nv21_64x48.yuv 64 48 nv21-to-rgba bt601-limited c-path sha256=%s\n", hex);
  return 0;
}

static int dump_nv21_mode(const char *rgb_path, const char *nv21_out, const char *rgba_out) {
  MaskCpuFlags(1);  // deterministic portable C path per W5 Addendum Section 2
  Frame fr = load_frame(rgb_path);
  size_t y_n = (size_t)W * H, vu_n = (size_t)W * H / 2, rgba_n = (size_t)W * H * 4;
  uint8_t *nv = xcalloc(y_n + vu_n);
  memcpy(nv, fr.y, y_n);
  memcpy(nv + y_n, fr.vu, vu_n);
  FILE *f1 = fopen(nv21_out, "wb");
  if (!f1 || fwrite(nv, 1, y_n + vu_n, f1) != y_n + vu_n || fclose(f1)) die("cannot write nv21 output");
  FILE *f2 = fopen(rgba_out, "wb");
  if (!f2 || fwrite(fr.rgba, 1, rgba_n, f2) != rgba_n || fclose(f2)) die("cannot write rgba output");
  uint8_t *conv = xcalloc(rgba_n);
  if (NV21ToABGR(fr.y, W, fr.vu, W, conv, W * 4, W, H)) die("NV21ToABGR failed");
  char h_nv[65], h_rg[65], h_cv[65];
  sha256_hex(nv, y_n + vu_n, h_nv);
  sha256_hex(fr.rgba, rgba_n, h_rg);
  sha256_hex(conv, rgba_n, h_cv);
  printf("nv21_sha256=%s rgba_sha256=%s nv21_rgba_c_sha256=%s\n", h_nv, h_rg, h_cv);
  free(nv);
  free(conv);
  free(fr.rgba);
  free(fr.y);
  free(fr.vu);
  return 0;
}

int main(int argc, char **argv) {
  if (argc == 6 && !strcmp(argv[1], "time")) return time_mode(argv[2], argv[3], atoi(argv[4]), !strcmp(argv[5], "fresh"));
  if (argc == 3 && !strcmp(argv[1], "golden")) return golden_mode(argv[2]);
  if (argc == 5 && !strcmp(argv[1], "dump-nv21")) return dump_nv21_mode(argv[2], argv[3], argv[4]);
  die("usage: yuv_arm time <stage> <rgb-file> <reps> <reused|fresh> | yuv_arm golden <out-dir> | yuv_arm dump-nv21 <rgb> <nv21> <rgba>");
  return 2;
}
