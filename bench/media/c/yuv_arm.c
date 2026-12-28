// bench/media/c/yuv_arm.c -- what the libyuv reference arm (bench/media/yuv_arm.aln) still needs a C compiler for
// (design Sections 2 and 7.4): the timed camera stages.
//
// yuv_arm.aln parses the arguments, loads and converts the input frame, makes the Section 9.5 golden data, dumps
// and hashes the NV21 frame, and reports the samples. The timed loop stays here with the stage calls it times,
// because that loop is the rival the benchmark measures: it still chooses the call by name inside the timer, and
// moving the warm-up, the touched destination or the samples allocation across that boundary would change the
// allocator state a repetition starts from. golden_abi.aln and golden_build.aln check the prototypes yuv_arm.aln
// uses against libyuv's headers at build time.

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
  const uint8_t *rgba, *y, *vu;  // immutable inputs the driver loaded
} Frame;

// One stage call into dst; returns libyuv's status.
static int run_stage(const char *stage, const Frame *fr, uint8_t *dst) {
  if (!strcmp(stage, "nv21-rgba")) return NV21ToABGR(fr->y, W, fr->vu, W, dst, W * 4, W, H);
  if (!strcmp(stage, "bilinear-720p")) return ARGBScale(fr->rgba, W * 4, W, H, dst, 1280 * 4, 1280, 720, kFilterBilinear);
  if (!strcmp(stage, "box-480x270")) return ARGBScale(fr->rgba, W * 4, W, H, dst, 480 * 4, 480, 270, kFilterBox);
  return ABGRToJ400(fr->rgba, W * 4, dst, W, W, H);
}

// One timed invocation: the untimed warm-up, the samples allocation, and the timed repetitions. "reused" writes
// into a destination allocated and touched before timing (the camera ring-buffer contract); a fresh destination is
// allocated and zeroed inside the timed region. The sink stays in a global with a typed getter, so the driver
// allocates no result record, and the frame is freed here in the order the C program freed it.
static int64_t yuv_sink;

int64_t media_yuv_sink(void) { return yuv_sink; }

uint64_t *media_yuv_time(const char *stage, const uint8_t *rgba, const uint8_t *y, const uint8_t *vu,
                         int64_t out_bytes, int reps, int fresh) {
  Frame fr = {rgba, y, vu};
  size_t bytes = (size_t)out_bytes;
  uint8_t *dst = xcalloc(bytes);
  memset(dst, 1, bytes);
  if (run_stage(stage, &fr, dst)) die("libyuv stage failed");  // the untimed warm-up
  uint64_t *t = xcalloc(sizeof(uint64_t) * (size_t)reps);
  unsigned sink = 0;
  for (int r = 0; r < reps; r++) {
    uint8_t *o = dst;
    uint64_t a = now_ns();
    if (fresh) o = xcalloc(bytes);
    int st = run_stage(stage, &fr, o);
    t[r] = now_ns() - a;
    if (st) die("libyuv stage failed");
    sink += o[(size_t)r % bytes];
    if (fresh) free(o);
  }
  yuv_sink = sink;
  free(dst);
  free((void *)fr.rgba);
  free((void *)fr.y);
  free((void *)fr.vu);
  return t;
}
