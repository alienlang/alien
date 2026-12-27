// bench/media/c/yuv_arm.c -- what the libyuv reference arm (bench/media/yuv_arm.aln) still needs a C compiler for
// (design Sections 2 and 7.4): the timed camera stages, and the input frame they share with the NV21 dump.
//
// yuv_arm.aln parses the arguments, makes the Section 9.5 golden data, dumps and hashes the NV21 frame, and reports
// the samples. The timed loop stays here with the stage calls it times, because that loop is the rival the
// benchmark measures. load_frame stays with it, so a timed invocation still reads and converts its input exactly
// as the C program did, in the same order and with the same allocations.
//
// The input frame is the photo raster in libyuv's naming: RGB bytes are "RAW", RGBA bytes are "ABGR"; the NV21 frame is
// derived from it with ABGRToI420 and I420ToNV21, both outside the timed region. golden_abi.aln and golden_build.aln
// check the prototypes yuv_arm.aln uses against libyuv's headers at build time.

#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "libyuv.h"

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

// One timed invocation: the input frame, the untimed warm-up, the samples allocation, and the timed repetitions.
// "reused" writes into a destination allocated and touched before timing (the camera ring-buffer contract); a fresh
// destination is allocated and zeroed inside the timed region. The output bytes, width, height, channels and
// sink stay in globals with typed getters, so the driver allocates no result record whose layout the
// build would have to guess at.
static int64_t yuv_facts[5];
static Frame yuv_frame;

int64_t media_yuv_bytes(void) { return yuv_facts[0]; }
int64_t media_yuv_width(void) { return yuv_facts[1]; }
int64_t media_yuv_height(void) { return yuv_facts[2]; }
int64_t media_yuv_channels(void) { return yuv_facts[3]; }
int64_t media_yuv_sink(void) { return yuv_facts[4]; }
uint8_t *media_yuv_rgba(void) { return yuv_frame.rgba; }
uint8_t *media_yuv_y(void) { return yuv_frame.y; }
uint8_t *media_yuv_vu(void) { return yuv_frame.vu; }

uint64_t *media_yuv_time(const char *stage, const char *path, int reps, int fresh) {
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
  yuv_facts[0] = (int64_t)sh.bytes, yuv_facts[1] = sh.ow, yuv_facts[2] = sh.oh, yuv_facts[3] = sh.ch, yuv_facts[4] = sink;
  free(dst);
  free(fr.rgba);
  free(fr.y);
  free(fr.vu);
  return t;
}

// The same input frame for the NV21 dump: the RGBA raster and the two NV21 planes, which the caller frees.
void media_yuv_load_frame(const char *path) { yuv_frame = load_frame(path); }
