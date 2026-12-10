/* Portable-C SIMD-disabled WebP VP8 / VP8X / ALPH / ANIM oracle (Addendum Section 9).
 * Build against libwebp 1.6.0 compiled with -DWEBP_DISABLE_SIMD (libwebpdemux.a + libwebp.a).
 * Sets VP8GetCPUInfo = NULL before any libwebp call and alpha_dithering_strength = 0.
 * Modes:
 *   yuv  <in.webp> <out.yuv>     Stage 1 WebPDecodeYUV packed Y|U|V planes
 *   rgba <in.webp> <out.rgba>    Stage 2 portable-C WebPDecode MODE_RGBA
 *   anim <in.webp> <out.frames>  WebPAnimDecoderGetNext RGBA frames + loop/count on stdout
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "webp/decode.h"
#include "webp/demux.h"

extern void* VP8GetCPUInfo;

static uint8_t* read_all(const char* path, size_t* out_len) {
  FILE* f = fopen(path, "rb");
  if (!f) return NULL;
  if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return NULL; }
  long sz = ftell(f);
  if (sz < 0) { fclose(f); return NULL; }
  rewind(f);
  uint8_t* buf = (uint8_t*)malloc((size_t)sz + 1u);
  if (!buf) { fclose(f); return NULL; }
  if (sz > 0 && fread(buf, 1u, (size_t)sz, f) != (size_t)sz) {
    free(buf); fclose(f); return NULL;
  }
  fclose(f);
  *out_len = (size_t)sz;
  return buf;
}

static int write_all(const char* path, const uint8_t* data, size_t len) {
  FILE* f = fopen(path, "wb");
  if (!f) return 0;
  int ok = (len == 0u) || (fwrite(data, 1u, len, f) == len);
  fclose(f);
  return ok;
}

int main(int argc, char** argv) {
  VP8GetCPUInfo = NULL;
  if (argc != 4) {
    fprintf(stderr, "usage: %s <yuv|rgba|anim> <in.webp> <out>\n", argv[0]);
    return 2;
  }
  const char* mode = argv[1];
  size_t sz = 0;
  uint8_t* data = read_all(argv[2], &sz);
  if (!data) { fprintf(stderr, "cannot read %s\n", argv[2]); return 2; }

  if (strcmp(mode, "yuv") == 0) {
    int w = 0, h = 0, y_st = 0, uv_st = 0;
    uint8_t *u = NULL, *v = NULL;
    uint8_t* y = WebPDecodeYUV(data, sz, &w, &h, &u, &v, &y_st, &uv_st);
    free(data);
    if (!y) { fprintf(stderr, "WebPDecodeYUV failed\n"); return 1; }
    int cw = (w + 1) / 2, ch = (h + 1) / 2;
    size_t tot = (size_t)w * (size_t)h + 2u * (size_t)cw * (size_t)ch;
    uint8_t* out = (uint8_t*)malloc(tot);
    if (!out) { WebPFree(y); return 2; }
    uint8_t* p = out;
    for (int r = 0; r < h; ++r) { memcpy(p, y + (size_t)r * (size_t)y_st, (size_t)w); p += w; }
    for (int r = 0; r < ch; ++r) { memcpy(p, u + (size_t)r * (size_t)uv_st, (size_t)cw); p += cw; }
    for (int r = 0; r < ch; ++r) { memcpy(p, v + (size_t)r * (size_t)uv_st, (size_t)cw); p += cw; }
    int ok = write_all(argv[3], out, tot);
    free(out); WebPFree(y);
    if (!ok) return 2;
    printf("ok w=%d h=%d bytes=%zu\n", w, h, tot);
    return 0;
  }

  if (strcmp(mode, "rgba") == 0) {
    WebPDecoderConfig cfg;
    if (!WebPInitDecoderConfig(&cfg)) { free(data); return 2; }
    cfg.output.colorspace = MODE_RGBA;
    cfg.options.no_fancy_upsampling = 0;
    cfg.options.dithering_strength = 0;
    cfg.options.alpha_dithering_strength = 0;
    VP8StatusCode st = WebPDecode(data, sz, &cfg);
    free(data);
    if (st != VP8_STATUS_OK) { fprintf(stderr, "WebPDecode failed (%d)\n", (int)st); return 1; }
    size_t tot = (size_t)cfg.output.width * (size_t)cfg.output.height * 4u;
    int ok = write_all(argv[3], cfg.output.u.RGBA.rgba, tot);
    int w = cfg.output.width, h = cfg.output.height;
    WebPFreeDecBuffer(&cfg.output);
    if (!ok) return 2;
    printf("ok w=%d h=%d bytes=%zu\n", w, h, tot);
    return 0;
  }

  if (strcmp(mode, "anim") == 0) {
    WebPAnimDecoderOptions opt;
    if (!WebPAnimDecoderOptionsInit(&opt)) { free(data); return 2; }
    opt.color_mode = MODE_RGBA;
    opt.use_threads = 0;
    WebPData wd = { data, sz };
    WebPAnimDecoder* dec = WebPAnimDecoderNew(&wd, &opt);
    if (!dec) { free(data); fprintf(stderr, "WebPAnimDecoderNew failed\n"); return 1; }
    WebPAnimInfo info;
    if (!WebPAnimDecoderGetInfo(dec, &info)) { WebPAnimDecoderDelete(dec); free(data); return 1; }
    FILE* f = fopen(argv[3], "wb");
    if (!f) { WebPAnimDecoderDelete(dec); free(data); return 2; }
    size_t fbytes = (size_t)info.canvas_width * (size_t)info.canvas_height * 4u;
    uint32_t count = 0;
    uint8_t* buf = NULL;
    int ts = 0;
    while (WebPAnimDecoderHasMoreFrames(dec)) {
      if (!WebPAnimDecoderGetNext(dec, &buf, &ts)) {
        fclose(f); WebPAnimDecoderDelete(dec); free(data); return 1;
      }
      if (fwrite(buf, 1u, fbytes, f) != fbytes) {
        fclose(f); WebPAnimDecoderDelete(dec); free(data); return 2;
      }
      ++count;
    }
    fclose(f);
    WebPAnimDecoderDelete(dec);
    free(data);
    printf("ok w=%u h=%u frames=%u loops=%u\n",
           info.canvas_width, info.canvas_height, count, info.loop_count);
    return 0;
  }

  free(data);
  fprintf(stderr, "unknown mode: %s\n", mode);
  return 2;
}
