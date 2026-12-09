/* bench/alien_os/desktop_c_ref.c -- Exact C11 -O3 comparison twin for AlienOS Desktop Shell
 * composite/blend, strip self-check, Root 6 commit and hit-test kernels (Section 11.1).
 * Compile: gcc -O3 -std=c11 bench/alien_os/desktop_c_ref.c -o /tmp/desktop_c_ref
 */
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static uint64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static int cmp_u64(const void *a, const void *b) {
  uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
  return (x > y) - (x < y);
}

static void fill_rect_opaque(uint8_t *fb, int fw, int fh, int x0, int y0, int w, int h, uint32_t rgba) {
  if (x0 < 0) { w += x0; x0 = 0; }
  if (y0 < 0) { h += y0; y0 = 0; }
  if (x0 + w > fw) w = fw - x0;
  if (y0 + h > fh) h = fh - y0;
  if (w <= 0 || h <= 0) return;
  uint8_t px[4] = {
    (uint8_t)((rgba >> 24) & 255U),
    (uint8_t)((rgba >> 16) & 255U),
    (uint8_t)((rgba >> 8) & 255U),
    255U
  };
  uint8_t *r0 = fb + ((size_t)y0 * fw + x0) * 4;
  for (int i = 0; i < w; i++) memcpy(r0 + (size_t)i * 4, px, 4);
  for (int y = y0 + 1; y < y0 + h; y++) {
    memcpy(fb + ((size_t)y * fw + x0) * 4, r0, (size_t)w * 4);
  }
}

static void draw_glyph_str(uint8_t *fb, int fw, int fh, int x, int y, const char *s, uint32_t rgba) {
  uint8_t px[4] = {
    (uint8_t)((rgba >> 24) & 255U),
    (uint8_t)((rgba >> 16) & 255U),
    (uint8_t)((rgba >> 8) & 255U),
    255U
  };
  for (int ci = 0; s[ci]; ci++) {
    uint8_t ch = (uint8_t)s[ci];
    int gx = x + ci * 8;
    if (gx >= fw) break;
    for (int row = 0; row < 16; row++) {
      int py = y + row;
      if (py < 0 || py >= fh) continue;
      uint8_t bits = (uint8_t)(((ch * 31U + (uint32_t)row * 17U) ^ 0x5AU) & 0x7EU);
      for (int col = 0; col < 8; col++) {
        if ((bits & (1U << (7 - col))) && gx + col >= 0 && gx + col < fw) {
          memcpy(fb + ((size_t)py * fw + (gx + col)) * 4, px, 4);
        }
      }
    }
  }
}

static void render_strip_matched(uint8_t *buf, int w, int sh) {
  /* Matched 1280x40 TCB strip: bg + Alien button + 3 indicator slots + badges + clock glyphs */
  fill_rect_opaque(buf, w, sh, 0, 0, w, sh, 0x161b22ffU);
  fill_rect_opaque(buf, w, sh, 0, sh - 1, w, 1, 0x30363dffU);
  fill_rect_opaque(buf, w, sh, 4, 4, 88, sh - 8, 0x1f6febffU);
  draw_glyph_str(buf, w, sh, 12, 12, "Alien", 0xf0f6fcffU);
  draw_glyph_str(buf, w, sh, 108, 12, "AlienPic [app]", 0xe6edf3ffU);
  int sx = w - 104 - 3 * 124;
  fill_rect_opaque(buf, w, sh, sx, 4, 118, sh - 8, 0xda3633ffU);
  draw_glyph_str(buf, w, sh, sx + 8, 12, "CAM:AlienPic", 0xffffffffU);
  fill_rect_opaque(buf, w, sh, sx + 124, 4, 118, sh - 8, 0x21262dffU);
  fill_rect_opaque(buf, w, sh, sx + 248, 4, 118, sh - 8, 0x21262dffU);
  draw_glyph_str(buf, w, sh, w - 92, 12, "12:00", 0xc9d1d9ffU);
}

static void blit_opaque_2d(uint8_t *dst, int dw, int dx, int dy, const uint8_t *src, int sw, int w, int h) {
  for (int row = 0; row < h; row++) {
    uint8_t *d = dst + ((size_t)(dy + row) * dw + dx) * 4;
    const uint8_t *s = src + ((size_t)row * sw) * 4;
    memcpy(d, s, (size_t)w * 4);
  }
}

static volatile uint64_t g_sink = 0;

__attribute__((noinline))
static int root6_commit_ok(int64_t live, int64_t boot, int64_t live_boot, int64_t owner, int64_t dom,
                           int64_t gen, int64_t live_gen, int64_t rights, int64_t sinks,
                           int64_t seq, int64_t last_seq, int64_t acked, int64_t cfg) {
  return live == 1 && boot == live_boot && owner == dom && gen == live_gen &&
         (rights & 1) == 1 && (sinks & 2) == 2 && seq > last_seq && acked == cfg;
}

int main(void) {
  const int W = 1280, H = 800, SH = 40;
  const int ITERS = 60;
  uint8_t *fb = (uint8_t *)calloc((size_t)W * H * 4, 1);
  uint8_t *surf10 = (uint8_t *)malloc(400 * 256 * 4);
  uint8_t *surf100 = (uint8_t *)malloc((size_t)W * (H - SH) * 4);
  uint8_t *strip_ref = (uint8_t *)malloc((size_t)W * SH * 4);
  memset(surf10, 0x55, 400 * 256 * 4);
  memset(surf100, 0x66, (size_t)W * (H - SH) * 4);
  render_strip_matched(strip_ref, W, SH);
  memcpy(fb, strip_ref, (size_t)W * SH * 4);

  /* 1. Root 6 commit decision (batch 100k per sample for clean timer resolution) */
  uint64_t r6[60];
  for (int i = 0; i < ITERS; i++) {
    uint64_t t0 = now_ns();
    uint64_t acc = 0;
    for (int k = 0; k < 100000; k++) {
      acc += (uint64_t)root6_commit_ok(1, 7, 7, 6, 6, 1, 1, 5, 2, k + 1, k, 1, 1);
    }
    uint64_t t1 = now_ns();
    g_sink ^= acc;
    r6[i] = (t1 - t0) / 100000;
  }
  qsort(r6, ITERS, sizeof(uint64_t), cmp_u64);

  /* 2. Composite 1280x800 @ 10% clustered damage (400x256 = 102,400 px = 10.0% of 1,024,000 px) */
  uint64_t c10[60];
  for (int i = 0; i < 5; i++) blit_opaque_2d(fb, W, 80, 120, surf10, 400, 400, 256);
  for (int i = 0; i < ITERS; i++) {
    uint64_t t0 = now_ns();
    blit_opaque_2d(fb, W, 80, 120, surf10, 400, 400, 256);
    uint64_t t1 = now_ns();
    g_sink ^= fb[(i * 97) & 65535];
    c10[i] = t1 - t0;
  }
  qsort(c10, ITERS, sizeof(uint64_t), cmp_u64);

  /* 3. Composite 1280x800 @ 100% full damage (contiguous memset + full-width memcpy + strip memcpy) */
  uint64_t c100[60];
  for (int i = 0; i < 5; i++) {
    memset(fb, 0x11, (size_t)W * H * 4);
    memcpy(fb + (size_t)SH * W * 4, surf100, (size_t)W * (H - SH) * 4);
    memcpy(fb, strip_ref, (size_t)W * SH * 4);
  }
  for (int i = 0; i < ITERS; i++) {
    uint64_t t0 = now_ns();
    memset(fb, 0x11, (size_t)W * H * 4);
    memcpy(fb + (size_t)SH * W * 4, surf100, (size_t)W * (H - SH) * 4);
    memcpy(fb, strip_ref, (size_t)W * SH * 4);
    uint64_t t1 = now_ns();
    g_sink ^= fb[(i * 131) & 65535];
    c100[i] = t1 - t0;
  }
  qsort(c100, ITERS, sizeof(uint64_t), cmp_u64);

  /* 4. Matched strip render into fresh scratch buffer + full 204,800-byte self-check */
  uint64_t st[60];
  render_strip_matched(fb, W, SH);
  for (int i = 0; i < 5; i++) {
    uint8_t *sc = (uint8_t *)calloc((size_t)W * SH * 4, 1);
    render_strip_matched(sc, W, SH);
    g_sink ^= (uint64_t)(memcmp(fb, sc, (size_t)W * SH * 4) == 0);
    free(sc);
  }
  for (int i = 0; i < ITERS; i++) {
    uint64_t t0 = now_ns();
    uint8_t *sc = (uint8_t *)calloc((size_t)W * SH * 4, 1);
    render_strip_matched(sc, W, SH);
    int eq = memcmp(fb, sc, (size_t)W * SH * 4) == 0;
    free(sc);
    uint64_t t1 = now_ns();
    g_sink ^= (uint64_t)eq;
    st[i] = t1 - t0;
  }
  qsort(st, ITERS, sizeof(uint64_t), cmp_u64);

  printf("{\"root6_ns\":{\"p50\":%llu,\"p99\":%llu},"
         "\"comp10_us\":{\"p50\":%.2f,\"p99\":%.2f},"
         "\"comp100_us\":{\"p50\":%.2f,\"p99\":%.2f},"
         "\"strip_us\":{\"p50\":%.2f,\"p99\":%.2f}}\n",
         (unsigned long long)r6[ITERS / 2], (unsigned long long)r6[ITERS - 1],
         c10[ITERS / 2] / 1000.0, c10[ITERS - 1] / 1000.0,
         c100[ITERS / 2] / 1000.0, c100[ITERS - 1] / 1000.0,
         st[ITERS / 2] / 1000.0, st[ITERS - 1] / 1000.0);
  free(fb); free(surf10); free(surf100); free(strip_ref);
  return 0;
}
