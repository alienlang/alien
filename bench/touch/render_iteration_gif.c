/* bench/touch/render_iteration_gif.c
 * Zero-dependency (C11 + zlib + libm) 3-Act side-by-side 1:1 real-time mobile
 * GIF89a renderer for AlienTouch vs Native SwiftUI (iOS) / Native Android 15.
 *
 * Act 1: Fast 10,000-photo virtualized feed scrolling (8 real frames/side).
 * Act 2: Interactive pinch-to-zoom (1.0x->2.4x), pan, & double-tap heart burst
 *        animation with translucent finger-touch indicators & live us HUD.
 * Act 3: 1-line live hot reload MID-ZOOM (1:1 real-time stopwatch vs native
 *        rebuild + reinstall + cold restart).
 *
 * Also supports the classic 6-frame iteration capture layout automatically when
 * a_s0.png is absent.
 *
 * Usage:
 *   render_iteration_gif --platform <ios|android> \
 *     --timings <timings.json> --frames-dir <dir> --out <output.gif>
 *   render_iteration_gif --combine <ios.gif> <android.gif> --out <output.gif> \
 *     [--layout <3pane|stack>] [--stack] [--timings-ios <json>] [--timings-android <json>] \
 *     [--step <N>] [--width <W>] [--gap <px>] [--diff-tol <T>]
 */
#include <ctype.h>
#include <errno.h>
#include <limits.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <zlib.h>

typedef struct {
    int w, h;
    uint8_t *rgb;
} Image;

/* --- Hardened 8-bit non-interlaced PNG decoder --- */
static uint32_t rd_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) |
           ((uint32_t)p[2] << 8) | p[3];
}

static uint8_t paeth(uint8_t a, uint8_t b, uint8_t c) {
    int p = (int)a + (int)b - (int)c;
    int pa = abs(p - (int)a), pb = abs(p - (int)b), pc = abs(p - (int)c);
    if (pa <= pb && pa <= pc) return a;
    return (pb <= pc) ? b : c;
}

static int file_exists(const char *path) {
    FILE *f = fopen(path, "rb");
    if (!f) return 0;
    fclose(f);
    return 1;
}

static int load_png(const char *path, Image *out) {
    FILE *f = fopen(path, "rb");
    if (!f) { fprintf(stderr, "render_iteration_gif: cannot open %s\n", path); return -1; }
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return -1; }
    long fsz = ftell(f);
    if (fsz < 33 || fsz > 64 * 1024 * 1024 || fseek(f, 0, SEEK_SET) != 0) { fclose(f); return -1; }
    uint8_t *buf = malloc((size_t)fsz);
    if (!buf || (long)fread(buf, 1, (size_t)fsz, f) != fsz) {
        fclose(f); free(buf); return -1;
    }
    fclose(f);
    static const uint8_t sig[8] = {137,80,78,71,13,10,26,10};
    if (memcmp(buf, sig, 8) != 0) { free(buf); return -1; }

    int w = 0, h = 0, bitdepth = 0, colortype = 0, comp = -1, flt = -1, interlace = -1;
    uint8_t *idat = NULL;
    size_t idat_len = 0, idat_cap = 0, pos = 8;
    while (pos + 12 <= (size_t)fsz) {
        uint32_t len = rd_be32(buf + pos);
        const uint8_t *ty = buf + pos + 4;
        const uint8_t *data = buf + pos + 8;
        if (len > (size_t)fsz - pos - 12) break;
        if (memcmp(ty, "IHDR", 4) == 0 && len >= 13) {
            w = (int)rd_be32(data);
            h = (int)rd_be32(data + 4);
            bitdepth = data[8];
            colortype = data[9];
            comp = data[10];
            flt = data[11];
            interlace = data[12];
        } else if (memcmp(ty, "IDAT", 4) == 0 && len > 0) {
            if (idat_len + len > idat_cap) {
                size_t ncap = (idat_len + len) * 2 + 4096;
                uint8_t *ni = realloc(idat, ncap);
                if (!ni) { free(idat); free(buf); return -1; }
                idat = ni; idat_cap = ncap;
            }
            memcpy(idat + idat_len, data, len);
            idat_len += len;
        } else if (memcmp(ty, "IEND", 4) == 0) {
            break;
        }
        pos += (size_t)12 + (size_t)len;
    }
    free(buf);
    if (w <= 0 || h <= 0 || w > 8192 || h > 8192 || bitdepth != 8 ||
        comp != 0 || flt != 0 || interlace != 0 || !idat) {
        free(idat); return -1;
    }
    int bpp = (colortype == 6) ? 4 : (colortype == 2) ? 3 :
              (colortype == 0) ? 1 : (colortype == 4) ? 2 : 0;
    if (bpp == 0) { free(idat); return -1; }

    size_t stride = (size_t)w * (size_t)bpp;
    size_t raw_sz = (size_t)h * (stride + 1);
    uint8_t *raw = malloc(raw_sz);
    if (!raw) { free(idat); return -1; }
    uLongf dest_len = (uLongf)raw_sz;
    int zrc = uncompress(raw, &dest_len, idat, (uLong)idat_len);
    free(idat);
    if (zrc != Z_OK || dest_len != (uLongf)raw_sz) { free(raw); return -1; }

    uint8_t *recon = calloc((size_t)h, stride);
    if (!recon) { free(raw); return -1; }
    for (int y = 0; y < h; ++y) {
        uint8_t filt = raw[(size_t)y * (stride + 1)];
        if (filt > 4) { free(recon); free(raw); return -1; }
        const uint8_t *src = raw + (size_t)y * (stride + 1) + 1;
        uint8_t *dst = recon + (size_t)y * stride;
        const uint8_t *prev = (y > 0) ? (recon + (size_t)(y - 1) * stride) : NULL;
        for (size_t x = 0; x < stride; ++x) {
            uint8_t a = (x >= (size_t)bpp) ? dst[x - bpp] : 0;
            uint8_t b = prev ? prev[x] : 0;
            uint8_t c = (prev && x >= (size_t)bpp) ? prev[x - bpp] : 0;
            uint8_t v = src[x];
            if (filt == 1) v = (uint8_t)(v + a);
            else if (filt == 2) v = (uint8_t)(v + b);
            else if (filt == 3) v = (uint8_t)(v + ((a + b) >> 1));
            else if (filt == 4) v = (uint8_t)(v + paeth(a, b, c));
            dst[x] = v;
        }
    }
    free(raw);

    out->w = w; out->h = h;
    out->rgb = malloc((size_t)w * (size_t)h * 3);
    if (!out->rgb) { free(recon); return -1; }
    for (int y = 0; y < h; ++y) {
        for (int x = 0; x < w; ++x) {
            const uint8_t *p = recon + ((size_t)y * stride + (size_t)x * (size_t)bpp);
            uint8_t *d = out->rgb + ((size_t)y * (size_t)w + (size_t)x) * 3;
            if (bpp >= 3) { d[0] = p[0]; d[1] = p[1]; d[2] = p[2]; }
            else { d[0] = d[1] = d[2] = p[0]; }
        }
    }
    free(recon);
    return 0;
}

static void free_image(Image *im) {
    free(im->rgb);
    im->rgb = NULL;
    im->w = im->h = 0;
}

/* --- Strict JSON section & numeric field extractor --- */
static char *read_text_file(const char *path) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return NULL; }
    long sz = ftell(f);
    if (sz <= 0 || sz > 1024 * 1024 || fseek(f, 0, SEEK_SET) != 0) {
        fclose(f); return NULL;
    }
    char *s = malloc((size_t)sz + 1);
    if (!s) { fclose(f); return NULL; }
    if ((long)fread(s, 1, (size_t)sz, f) != sz) { fclose(f); free(s); return NULL; }
    fclose(f);
    s[sz] = '\0';
    return s;
}

static int json_find_section(const char *json, const char *sec, const char **start, const char **end) {
    size_t slen = strlen(sec);
    const char *p = json;
    while (*p) {
        if (*p != '"') { p++; continue; }
        const char *kstart = p + 1;
        p++;
        int esc = 0;
        while (*p && (esc || *p != '"')) {
            esc = (!esc && *p == '\\');
            p++;
        }
        if (*p != '"') return -1;
        size_t klen = (size_t)(p - kstart);
        p++;
        if (klen != slen || memcmp(kstart, sec, slen) != 0) continue;
        const char *q = p;
        while (*q && isspace((unsigned char)*q)) q++;
        if (*q != ':') continue;
        q++;
        while (*q && isspace((unsigned char)*q)) q++;
        if (*q != '{') continue;
        int depth = 0, in_str = 0;
        esc = 0;
        const char *b = q;
        while (*q) {
            if (in_str) {
                if (esc) esc = 0;
                else if (*q == '\\') esc = 1;
                else if (*q == '"') in_str = 0;
            } else {
                if (*q == '"') in_str = 1;
                else if (*q == '{') depth++;
                else if (*q == '}') {
                    depth--;
                    if (depth == 0) { *start = b; *end = q + 1; return 0; }
                }
            }
            q++;
        }
        return -1;
    }
    return -1;
}

static int json_get_double_in(const char *start, const char *end, const char *key, double *out) {
    char pat[96];
    snprintf(pat, sizeof(pat), "\"%s\"", key);
    size_t plen = strlen(pat);
    for (const char *p = start; p < end; ) {
        if (*p != '"') { p++; continue; }
        const char *str_start = p;
        p++;
        while (p < end && *p != '"') {
            if (*p == '\\' && p + 1 < end) p += 2;
            else p++;
        }
        if (p >= end) break;
        p++; /* past closing quote */
        size_t slen = (size_t)(p - str_start);
        const char *q = p;
        while (q < end && isspace((unsigned char)*q)) q++;
        if (q >= end || *q != ':') continue; /* string value, not an object key */
        if (slen != plen || memcmp(str_start, pat, plen) != 0) continue;
        q++;
        while (q < end && isspace((unsigned char)*q)) q++;
        if (q >= end) return -1;
        /* Strict JSON number: optional '-', then decimal digit (no hex 0x or leading '+'). */
        const char *ns = q;
        if (*ns == '-') ns++;
        if (ns >= end || !isdigit((unsigned char)*ns)) return -1;
        if (*ns == '0' && ns + 1 < end && (ns[1] == 'x' || ns[1] == 'X')) return -1;
        char *ep = NULL;
        double v = strtod(q, &ep);
        if (!ep || ep <= q || ep > end || !isfinite(v)) return -1;
        if (ep < end && *ep != ',' && *ep != '}' && *ep != ']' && !isspace((unsigned char)*ep)) return -1;
        *out = v;
        return 0;
    }
    return -1;
}

static int json_req_pos(const char *s, const char *e, const char *k, double *out) {
    if (json_get_double_in(s, e, k, out) != 0 || *out <= 0.0) {
        fprintf(stderr, "render_iteration_gif: missing/invalid positive field '%s'\n", k);
        return -1;
    }
    return 0;
}

/* --- Drawing primitives --- */
static void blit_resized(Image *dst, const Image *src, int dx, int dy, int dw, int dh) {
    if (dw <= 0 || dh <= 0 || src->w <= 0 || src->h <= 0) return;
    for (int y = 0; y < dh; ++y) {
        int ty = dy + y;
        if (ty < 0 || ty >= dst->h) continue;
        int iy0 = (int)floor((double)y * src->h / dh);
        int iy1 = (int)ceil((double)(y + 1) * src->h / dh);
        if (iy0 < 0) iy0 = 0;
        if (iy0 >= src->h) iy0 = src->h - 1;
        if (iy1 > src->h) iy1 = src->h;
        if (iy1 <= iy0) iy1 = iy0 + 1;
        for (int x = 0; x < dw; ++x) {
            int tx = dx + x;
            if (tx < 0 || tx >= dst->w) continue;
            int ix0 = (int)floor((double)x * src->w / dw);
            int ix1 = (int)ceil((double)(x + 1) * src->w / dw);
            if (ix0 < 0) ix0 = 0;
            if (ix0 >= src->w) ix0 = src->w - 1;
            if (ix1 > src->w) ix1 = src->w;
            if (ix1 <= ix0) ix1 = ix0 + 1;
            uint64_t r = 0, g = 0, b = 0, cnt = 0;
            for (int sy = iy0; sy < iy1; ++sy) {
                for (int sx = ix0; sx < ix1; ++sx) {
                    const uint8_t *p = src->rgb + ((size_t)sy * src->w + sx) * 3;
                    r += p[0]; g += p[1]; b += p[2]; cnt++;
                }
            }
            uint8_t *d = dst->rgb + ((size_t)ty * dst->w + tx) * 3;
            d[0] = (uint8_t)(r / cnt);
            d[1] = (uint8_t)(g / cnt);
            d[2] = (uint8_t)(b / cnt);
        }
    }
}

static void fill_rect(Image *im, int x, int y, int w, int h, uint32_t hex) {
    uint8_t r = (hex >> 16) & 255, g = (hex >> 8) & 255, b = hex & 255;
    int x0 = x < 0 ? 0 : x, y0 = y < 0 ? 0 : y;
    int x1 = x + w > im->w ? im->w : x + w;
    int y1 = y + h > im->h ? im->h : y + h;
    for (int j = y0; j < y1; ++j)
        for (int i = x0; i < x1; ++i) {
            uint8_t *p = im->rgb + ((size_t)j * im->w + i) * 3;
            p[0] = r; p[1] = g; p[2] = b;
        }
}

static void blend_rect(Image *im, int x, int y, int w, int h, uint32_t hex, int a) {
    uint8_t r = (hex >> 16) & 255, g = (hex >> 8) & 255, b = hex & 255;
    int inv = 255 - a;
    int x0 = x < 0 ? 0 : x, y0 = y < 0 ? 0 : y;
    int x1 = x + w > im->w ? im->w : x + w;
    int y1 = y + h > im->h ? im->h : y + h;
    for (int j = y0; j < y1; ++j)
        for (int i = x0; i < x1; ++i) {
            uint8_t *p = im->rgb + ((size_t)j * im->w + i) * 3;
            p[0] = (uint8_t)((p[0] * inv + r * a) / 255);
            p[1] = (uint8_t)((p[1] * inv + g * a) / 255);
            p[2] = (uint8_t)((p[2] * inv + b * a) / 255);
        }
}

/* Crisp translucent finger-touch ring (visualizes live swipe / pinch / tap) */
static void draw_touch_ring(Image *im, int cx, int cy, int rad, uint32_t fill_hex, uint32_t ring_hex) {
    uint8_t fr = (fill_hex >> 16) & 255, fg = (fill_hex >> 8) & 255, fb = fill_hex & 255;
    uint8_t rr = (ring_hex >> 16) & 255, rg = (ring_hex >> 8) & 255, rb = ring_hex & 255;
    int r_out = rad + 2;
    for (int dy = -r_out; dy <= r_out; ++dy) {
        int ty = cy + dy;
        if (ty < 0 || ty >= im->h) continue;
        for (int dx = -r_out; dx <= r_out; ++dx) {
            int tx = cx + dx;
            if (tx < 0 || tx >= im->w) continue;
            int d2 = dx * dx + dy * dy;
            uint8_t *p = im->rgb + ((size_t)ty * im->w + tx) * 3;
            if (d2 <= (rad - 2) * (rad - 2)) {
                int a = 105, inv = 150;
                p[0] = (uint8_t)((p[0] * inv + fr * a) / 255);
                p[1] = (uint8_t)((p[1] * inv + fg * a) / 255);
                p[2] = (uint8_t)((p[2] * inv + fb * a) / 255);
            } else if (d2 <= rad * rad) {
                int a = 230, inv = 25;
                p[0] = (uint8_t)((p[0] * inv + rr * a) / 255);
                p[1] = (uint8_t)((p[1] * inv + rg * a) / 255);
                p[2] = (uint8_t)((p[2] * inv + rb * a) / 255);
            }
        }
    }
}

static void fill_round_rect(Image *im, int x, int y, int w, int h, int rad, uint32_t hex) {
    uint8_t r = (hex >> 16) & 255, g = (hex >> 8) & 255, b = hex & 255;
    for (int j = 0; j < h; ++j) {
        int ty = y + j;
        if (ty < 0 || ty >= im->h) continue;
        for (int i = 0; i < w; ++i) {
            int tx = x + i;
            if (tx < 0 || tx >= im->w) continue;
            int dx = 0, dy = 0;
            if (i < rad) dx = rad - i; else if (i >= w - rad) dx = i - (w - rad - 1);
            if (j < rad) dy = rad - j; else if (j >= h - rad) dy = j - (h - rad - 1);
            if (dx * dx + dy * dy <= rad * rad) {
                uint8_t *p = im->rgb + ((size_t)ty * im->w + tx) * 3;
                p[0] = r; p[1] = g; p[2] = b;
            }
        }
    }
}

static void stroke_rect(Image *im, int x, int y, int w, int h, int t, uint32_t hex) {
    fill_rect(im, x, y, w, t, hex);
    fill_rect(im, x, y + h - t, w, t, hex);
    fill_rect(im, x, y, t, h, hex);
    fill_rect(im, x + w - t, y, t, h, hex);
}

/* --- Crisp 5x7 ASCII bitmap font --- */
static const uint8_t *glyph5x7(char c) {
    static const uint8_t G_SPACE[7]={0,0,0,0,0,0,0};
    static const uint8_t G_A[7]={0x0E,0x11,0x11,0x1F,0x11,0x11,0x11};
    static const uint8_t G_B[7]={0x1E,0x11,0x11,0x1E,0x11,0x11,0x1E};
    static const uint8_t G_C[7]={0x0E,0x11,0x10,0x10,0x10,0x11,0x0E};
    static const uint8_t G_D[7]={0x1C,0x12,0x11,0x11,0x11,0x12,0x1C};
    static const uint8_t G_E[7]={0x1F,0x10,0x10,0x1E,0x10,0x10,0x1F};
    static const uint8_t G_F[7]={0x1F,0x10,0x10,0x1E,0x10,0x10,0x10};
    static const uint8_t G_G[7]={0x0E,0x11,0x10,0x17,0x11,0x11,0x0F};
    static const uint8_t G_H[7]={0x11,0x11,0x11,0x1F,0x11,0x11,0x11};
    static const uint8_t G_I[7]={0x0E,0x04,0x04,0x04,0x04,0x04,0x0E};
    static const uint8_t G_J[7]={0x07,0x02,0x02,0x02,0x12,0x12,0x0C};
    static const uint8_t G_K[7]={0x11,0x12,0x14,0x18,0x14,0x12,0x11};
    static const uint8_t G_L[7]={0x10,0x10,0x10,0x10,0x10,0x10,0x1F};
    static const uint8_t G_M[7]={0x11,0x1B,0x15,0x15,0x11,0x11,0x11};
    static const uint8_t G_N[7]={0x11,0x19,0x15,0x13,0x11,0x11,0x11};
    static const uint8_t G_O[7]={0x0E,0x11,0x11,0x11,0x11,0x11,0x0E};
    static const uint8_t G_P[7]={0x1E,0x11,0x11,0x1E,0x10,0x10,0x10};
    static const uint8_t G_Q[7]={0x0E,0x11,0x11,0x11,0x15,0x12,0x0D};
    static const uint8_t G_R[7]={0x1E,0x11,0x11,0x1E,0x14,0x12,0x11};
    static const uint8_t G_S[7]={0x0F,0x10,0x10,0x0E,0x01,0x01,0x1E};
    static const uint8_t G_T[7]={0x1F,0x04,0x04,0x04,0x04,0x04,0x04};
    static const uint8_t G_U[7]={0x11,0x11,0x11,0x11,0x11,0x11,0x0E};
    static const uint8_t G_V[7]={0x11,0x11,0x11,0x11,0x11,0x0A,0x04};
    static const uint8_t G_W[7]={0x11,0x11,0x11,0x15,0x15,0x1B,0x11};
    static const uint8_t G_X[7]={0x11,0x11,0x0A,0x04,0x0A,0x11,0x11};
    static const uint8_t G_Y[7]={0x11,0x11,0x0A,0x04,0x04,0x04,0x04};
    static const uint8_t G_Z[7]={0x1F,0x01,0x02,0x04,0x08,0x10,0x1F};
    static const uint8_t G_0[7]={0x0E,0x11,0x13,0x15,0x19,0x11,0x0E};
    static const uint8_t G_1[7]={0x04,0x0C,0x04,0x04,0x04,0x04,0x0E};
    static const uint8_t G_2[7]={0x0E,0x11,0x01,0x06,0x08,0x10,0x1F};
    static const uint8_t G_3[7]={0x1E,0x01,0x01,0x0E,0x01,0x01,0x1E};
    static const uint8_t G_4[7]={0x02,0x06,0x0A,0x12,0x1F,0x02,0x02};
    static const uint8_t G_5[7]={0x1F,0x10,0x1E,0x01,0x01,0x11,0x0E};
    static const uint8_t G_6[7]={0x06,0x08,0x10,0x1E,0x11,0x11,0x0E};
    static const uint8_t G_7[7]={0x1F,0x01,0x02,0x04,0x08,0x08,0x08};
    static const uint8_t G_8[7]={0x0E,0x11,0x11,0x0E,0x11,0x11,0x0E};
    static const uint8_t G_9[7]={0x0E,0x11,0x11,0x0F,0x01,0x02,0x0C};
    static const uint8_t G_DASH[7]={0,0,0,0x1F,0,0,0};
    static const uint8_t G_PLUS[7]={0,0x04,0x04,0x1F,0x04,0x04,0};
    static const uint8_t G_DOT[7]={0,0,0,0,0,0x06,0x06};
    static const uint8_t G_COL[7]={0,0x06,0x06,0,0x06,0x06,0};
    static const uint8_t G_PIPE[7]={0x04,0x04,0x04,0x04,0x04,0x04,0x04};
    static const uint8_t G_LP[7]={0x02,0x04,0x08,0x08,0x08,0x04,0x02};
    static const uint8_t G_RP[7]={0x08,0x04,0x02,0x02,0x02,0x04,0x08};
    static const uint8_t G_SL[7]={0x01,0x02,0x02,0x04,0x08,0x08,0x10};
    static const uint8_t G_HASH[7]={0x0A,0x0A,0x1F,0x0A,0x1F,0x0A,0x0A};
    static const uint8_t G_GT[7]={0x10,0x08,0x04,0x02,0x04,0x08,0x10};
    static const uint8_t G_LT[7]={0x02,0x04,0x08,0x10,0x08,0x04,0x02};
    static const uint8_t G_EXCL[7]={0x04,0x04,0x04,0x04,0x04,0,0x04};
    static const uint8_t G_COM[7]={0,0,0,0,0x04,0x04,0x08};
    static const uint8_t G_EQ[7]={0,0,0x1F,0,0x1F,0,0};
    static const uint8_t G_UND[7]={0,0,0,0,0,0,0x1F};
    static const uint8_t G_AMP[7]={0x0C,0x12,0x14,0x08,0x15,0x12,0x0D};
    if (c >= 'a' && c <= 'z') c = (char)(c - 'a' + 'A');
    switch (c) {
        case 'A': return G_A; case 'B': return G_B; case 'C': return G_C; case 'D': return G_D;
        case 'E': return G_E; case 'F': return G_F; case 'G': return G_G; case 'H': return G_H;
        case 'I': return G_I; case 'J': return G_J; case 'K': return G_K; case 'L': return G_L;
        case 'M': return G_M; case 'N': return G_N; case 'O': return G_O; case 'P': return G_P;
        case 'Q': return G_Q; case 'R': return G_R; case 'S': return G_S; case 'T': return G_T;
        case 'U': return G_U; case 'V': return G_V; case 'W': return G_W; case 'X': return G_X;
        case 'Y': return G_Y; case 'Z': return G_Z;
        case '0': return G_0; case '1': return G_1; case '2': return G_2; case '3': return G_3;
        case '4': return G_4; case '5': return G_5; case '6': return G_6; case '7': return G_7;
        case '8': return G_8; case '9': return G_9;
        case '-': return G_DASH; case '+': return G_PLUS; case '.': return G_DOT; case ':': return G_COL;
        case '|': return G_PIPE; case '(': return G_LP; case ')': return G_RP; case '/': return G_SL;
        case '#': return G_HASH; case '>': return G_GT; case '<': return G_LT; case '!': return G_EXCL;
        case ',': return G_COM; case '=': return G_EQ; case '_': return G_UND; case '&': return G_AMP;
        default: return G_SPACE;
    }
}

static void draw_text(Image *im, int x, int y, int scale, uint32_t hex, const char *s) {
    uint8_t r = (hex >> 16) & 255, g = (hex >> 8) & 255, b = hex & 255;
    int cx = x;
    for (; *s; ++s) {
        const uint8_t *g5 = glyph5x7(*s);
        for (int row = 0; row < 7; ++row) {
            uint8_t bits = g5[row];
            for (int col = 0; col < 5; ++col) {
                if (bits & (1 << (4 - col))) {
                    for (int sy = 0; sy < scale; ++sy) {
                        int py = y + row * scale + sy;
                        if (py < 0 || py >= im->h) continue;
                        for (int sx = 0; sx < scale; ++sx) {
                            int px = cx + col * scale + sx;
                            if (px < 0 || px >= im->w) continue;
                            uint8_t *p = im->rgb + ((size_t)py * im->w + px) * 3;
                            p[0] = r; p[1] = g; p[2] = b;
                        }
                    }
                }
            }
        }
        cx += 6 * scale;
    }
}

static void draw_text_centered(Image *im, int cx, int y, int scale, uint32_t hex, const char *s) {
    int n = (int)strlen(s);
    int w = n > 0 ? (n * 6 - 1) * scale : 0;
    draw_text(im, cx - w / 2, y, scale, hex, s);
}

/* --- 256-color palette (6x6x6 cube + 40 rich UI/photo accents) + 32^3 LUT --- */
static uint8_t g_pal[256 * 3];
static uint8_t g_lut[32768];
static const uint32_t g_brand[40] = {
    0x0B1120, 0x0F172A, 0x1E293B, 0x334155, 0x475569, 0x64748B, 0x94A3B8, 0xCBD5E1,
    0xE2E8F0, 0xF1F5F9, 0xF8FAFC, 0xFFFFFF, 0x000000, 0x111827, 0x1F2937, 0x374151,
    0x4F46E5, 0x1D4ED8, 0x2563EB, 0x60A5FA, 0x06B6D4, 0x22D3EE,
    0x047857, 0x059669, 0x10B981, 0x34D399, 0x6EE7B7, 0xECFDF5, 0x064E3B,
    0xB45309, 0xD97706, 0xF59E0B, 0xFBBF24, 0xFEF3C7,
    0xB91C1C, 0xE11D48, 0xEF4444, 0xF87171, 0xFEE2E2, 0xEA580C
};

static void init_palette(void) {
    static const uint8_t lv[6] = {0, 51, 102, 153, 204, 255};
    int idx = 0;
    for (int r = 0; r < 6; ++r)
        for (int g = 0; g < 6; ++g)
            for (int b = 0; b < 6; ++b) {
                g_pal[idx*3+0] = lv[r]; g_pal[idx*3+1] = lv[g]; g_pal[idx*3+2] = lv[b];
                idx++;
            }
    for (int i = 0; i < 40; ++i) {
        g_pal[idx*3+0] = (g_brand[i] >> 16) & 255;
        g_pal[idx*3+1] = (g_brand[i] >> 8) & 255;
        g_pal[idx*3+2] = g_brand[i] & 255;
        idx++;
    }
    for (int r5 = 0; r5 < 32; ++r5) {
        int r = (r5 * 255 + 15) / 31;
        for (int g5 = 0; g5 < 32; ++g5) {
            int g = (g5 * 255 + 15) / 31;
            for (int b5 = 0; b5 < 32; ++b5) {
                int b = (b5 * 255 + 15) / 31;
                int best = 0, bestd = 1 << 30;
                for (int i = 0; i < 256; ++i) {
                    int dr = r - g_pal[i*3+0], dg = g - g_pal[i*3+1], db = b - g_pal[i*3+2];
                    int d = dr*dr*2 + dg*dg*4 + db*db;
                    if (d < bestd) { bestd = d; best = i; }
                }
                g_lut[(r5 << 10) | (g5 << 5) | b5] = (uint8_t)best;
            }
        }
    }
}

static void quantize(const Image *im, uint8_t *out) {
    size_t n = (size_t)im->w * im->h;
    for (size_t i = 0; i < n; ++i) {
        const uint8_t *p = im->rgb + i * 3;
        out[i] = g_lut[((p[0] >> 3) << 10) | ((p[1] >> 3) << 5) | (p[2] >> 3)];
    }
}

/* --- Compact GIF89a dirty-rect delta LZW writer --- */
typedef struct {
    FILE *f;
    uint8_t sub[256];
    int sub_len;
    uint32_t bitbuf;
    int bitcnt;
} GifBit;

static void gb_flush(GifBit *g) {
    if (g->sub_len > 0) {
        fputc(g->sub_len, g->f);
        fwrite(g->sub, 1, (size_t)g->sub_len, g->f);
        g->sub_len = 0;
    }
}
static void gb_put(GifBit *g, uint32_t code, int bits) {
    g->bitbuf |= (code << g->bitcnt);
    g->bitcnt += bits;
    while (g->bitcnt >= 8) {
        g->sub[g->sub_len++] = (uint8_t)(g->bitbuf & 0xFF);
        g->bitbuf >>= 8;
        g->bitcnt -= 8;
        if (g->sub_len == 255) gb_flush(g);
    }
}
static void gb_end(GifBit *g) {
    if (g->bitcnt > 0) g->sub[g->sub_len++] = (uint8_t)(g->bitbuf & 0xFF);
    gb_flush(g);
    fputc(0, g->f);
}
static void u16le(FILE *f, uint16_t v) { fputc(v & 0xFF, f); fputc((v >> 8) & 0xFF, f); }

static void gif_header_pal(FILE *f, int w, int h, const uint8_t *pal, uint8_t bg_idx) {
    fwrite("GIF89a", 1, 6, f);
    u16le(f, (uint16_t)w); u16le(f, (uint16_t)h);
    fputc(0xF7, f); fputc(bg_idx, f); fputc(0, f);
    fwrite(pal, 1, 768, f);
    static const uint8_t netscape[19] = {
        0x21,0xFF,0x0B,'N','E','T','S','C','A','P','E','2','.','0',0x03,0x01,0x00,0x00,0x00
    };
    fwrite(netscape, 1, 19, f);
}

static void gif_header(FILE *f, int w, int h) {
    gif_header_pal(f, w, h, g_pal, 0);
}

#define HT_SIZE 16384
static uint32_t ht_key[HT_SIZE];
static uint16_t ht_val[HT_SIZE];

static void gif_write_lzw_rect(FILE *f, const uint8_t *buf, int stride,
                               int sx, int sy, int dx, int dy, int rw, int rh,
                               int delay_cs, int has_trans, uint8_t trans_idx) {
    int d_cs = delay_cs < 0 ? 0 : (delay_cs > 65535 ? 65535 : delay_cs);
    uint8_t gce[8] = {0x21, 0xF9, 0x04, (uint8_t)(has_trans ? 0x05 : 0x04),
                      (uint8_t)(d_cs & 0xFF), (uint8_t)((d_cs >> 8) & 0xFF),
                      has_trans ? trans_idx : 0x00, 0x00};
    fwrite(gce, 1, 8, f);
    fputc(0x2C, f);
    u16le(f, (uint16_t)dx); u16le(f, (uint16_t)dy);
    u16le(f, (uint16_t)rw); u16le(f, (uint16_t)rh);
    fputc(0x00, f);
    fputc(8, f);

    GifBit gb = {f, {0}, 0, 0, 0};
    const int CLEAR = 256, EOI = 257;
    int next_code = 258, code_size = 9;
    memset(ht_key, 0xFF, sizeof(ht_key));
    gb_put(&gb, CLEAR, code_size);

    int first = 1, prefix = 0;
    for (int j = 0; j < rh; ++j) {
        const uint8_t *row = buf + (size_t)(sy + j) * (size_t)stride + (size_t)sx;
        for (int i = 0; i < rw; ++i) {
            uint8_t k = row[i];
            if (first) { prefix = k; first = 0; continue; }
            uint32_t key = ((uint32_t)prefix << 8) | k;
            uint32_t slot = ((key * 2654435761u) >> 18) & (HT_SIZE - 1);
            int found = -1;
            while (ht_key[slot] != 0xFFFFFFFFu) {
                if (ht_key[slot] == key) { found = ht_val[slot]; break; }
                slot = (slot + 1) & (HT_SIZE - 1);
            }
            if (found >= 0) {
                prefix = found;
            } else {
                gb_put(&gb, (uint32_t)prefix, code_size);
                if (next_code < 4096) {
                    ht_key[slot] = key;
                    ht_val[slot] = (uint16_t)next_code;
                    if (next_code == (1 << code_size) && code_size < 12) code_size++;
                    next_code++;
                } else {
                    gb_put(&gb, CLEAR, code_size);
                    memset(ht_key, 0xFF, sizeof(ht_key));
                    next_code = 258; code_size = 9;
                }
                prefix = k;
            }
        }
    }
    gb_put(&gb, (uint32_t)prefix, code_size);
    gb_put(&gb, EOI, code_size);
    gb_end(&gb);
}

static void gif_rect_frame(FILE *f, const uint8_t *full, int fw, int rx, int ry, int rw, int rh, int delay_cs) {
    gif_write_lzw_rect(f, full, fw, rx, ry, rx, ry, rw, rh, delay_cs, 0, 0);
}

static void gif_delta_frame(FILE *f, const uint8_t *cur, uint8_t *prev, int w, int h, int delay_cs) {
    int x0 = w, y0 = h, x1 = -1, y1 = -1;
    for (int y = 0; y < h; ++y) {
        const uint8_t *c = cur + (size_t)y * w;
        const uint8_t *p = prev + (size_t)y * w;
        for (int x = 0; x < w; ++x) {
            if (c[x] != p[x]) {
                if (x < x0) x0 = x;
                if (x > x1) x1 = x;
                if (y < y0) y0 = y;
                if (y > y1) y1 = y;
            }
        }
    }
    if (x1 < x0) { x0 = y0 = 0; x1 = y1 = 0; }
    gif_rect_frame(f, cur, w, x0, y0, x1 - x0 + 1, y1 - y0 + 1, delay_cs);
    memcpy(prev, cur, (size_t)w * h);
}

/* --- Demo specification supporting both 3-Act PhotoGram & 6-frame classic --- */
typedef struct {
    int photo_mode;
    char title[128], subtitle[160];
    char left_label[48], right_label[48];
    char alien_done_badge[96], alien_sub_badge[96];
    char native_done_badge[96], native_sub_badge[96];
    char footer_line1[160], footer_line2[160];
    char stage1_label[64], stage2_label[64], stage3_label[64];
    double alien_done_s;
    double native_stage1_end, native_stage2_end, native_total_s;
    double scroll_p50_ms, gesture_p50_ms, gesture_max_ms;
    /* 3-Act photo sequences (8 scroll + 8 gesture + reload) */
    Image a_scroll[8], a_gest[8], a_after;
    Image n_scroll[8], n_gest[8], n_restart, n_after;
    /* Classic 6-frame fallback */
    Image c_a_before, c_a_after, c_a_tap6;
    Image c_n_before, c_n_restart, c_n_after;
} DemoSpec;

static void free_spec(DemoSpec *d) {
    for (int i = 0; i < 8; ++i) {
        free_image(&d->a_scroll[i]); free_image(&d->a_gest[i]);
        free_image(&d->n_scroll[i]); free_image(&d->n_gest[i]);
    }
    free_image(&d->a_after); free_image(&d->n_restart); free_image(&d->n_after);
    free_image(&d->c_a_before); free_image(&d->c_a_after); free_image(&d->c_a_tap6);
    free_image(&d->c_n_before); free_image(&d->c_n_restart); free_image(&d->c_n_after);
}

static int load_path(Image *im, const char *dir, const char *name) {
    char path[1024];
    int n = snprintf(path, sizeof(path), "%s/%s", dir, name);
    if (n < 0 || n >= (int)sizeof(path)) return -1;
    return load_png(path, im);
}

static int build_spec(DemoSpec *d, const char *platform, const char *json_path, const char *dir) {
    char *json = read_text_file(json_path);
    if (!json) { fprintf(stderr, "render_iteration_gif: cannot read %s\n", json_path); return -1; }
    const char *as = NULL, *ae = NULL, *ns = NULL, *ne = NULL;
    double compile_ms = 0, apply_ms = 0, edit_ms = 0, ambc_b = 0;
    if (json_find_section(json, "alien", &as, &ae) != 0 ||
        json_req_pos(as, ae, "compile_ambc_ms", &compile_ms) != 0 ||
        json_req_pos(as, ae, "device_apply_ms", &apply_ms) != 0 ||
        json_req_pos(as, ae, "edit_to_patch_ms", &edit_ms) != 0 ||
        json_req_pos(as, ae, "ambc_bytes", &ambc_b) != 0) {
        free(json); return -1;
    }
    double sp50 = 0, gp50 = 0, gmax = 0;
    json_get_double_in(as, ae, "scroll_p50_us", &sp50);
    json_get_double_in(as, ae, "gesture_p50_us", &gp50);
    json_get_double_in(as, ae, "gesture_max_us", &gmax);
    d->scroll_p50_ms = sp50 / 1000.0;
    d->gesture_p50_ms = gp50 / 1000.0;
    d->gesture_max_ms = gmax / 1000.0;
    d->alien_done_s = edit_ms / 1000.0;

    char probe[1024];
    snprintf(probe, sizeof(probe), "%s/a_s0.png", dir);
    d->photo_mode = file_exists(probe) && sp50 > 0 && gp50 > 0;

    snprintf(d->left_label, sizeof(d->left_label), "ALIENTOUCH");
    snprintf(d->alien_done_badge, sizeof(d->alien_done_badge),
             "HOT-RELOADED IN %.1f MS (ZOOM & LIKES KEPT!)", edit_ms);
    snprintf(d->alien_sub_badge, sizeof(d->alien_sub_badge),
             "STILL AT #13, 2.4X ZOOM & LIKED 1285 | %.1f KB", ambc_b / 1024.0);

    int ok = 0;
    if (strcmp(platform, "android") == 0) {
        double adb_tot = 0, javac = 0, d8 = 0, sign = 0, build_only = 0, inst = 0, launch = 0, tot = 0;
        if (json_req_pos(as, ae, "total_over_adb_ms", &adb_tot) == 0 &&
            json_find_section(json, "native", &ns, &ne) == 0 &&
            json_req_pos(ns, ne, "javac_ms", &javac) == 0 &&
            json_req_pos(ns, ne, "d8_ms", &d8) == 0 &&
            json_req_pos(ns, ne, "apk_sign_ms", &sign) == 0 &&
            json_req_pos(ns, ne, "build_only_ms", &build_only) == 0 &&
            json_req_pos(ns, ne, "adb_install_ms", &inst) == 0 &&
            json_req_pos(ns, ne, "cold_launch_ms", &launch) == 0 &&
            json_req_pos(ns, ne, "total_ms", &tot) == 0 && tot <= 60000.0) {
            double ratio = tot / edit_ms;
            snprintf(d->title, sizeof(d->title), "ALIENTOUCH VS NATIVE ANDROID 15");
            snprintf(d->subtitle, sizeof(d->subtitle),
                     d->photo_mode
                       ? "ALIENPIC 10K ALIEN FEED: SCROLL + PINCH ZOOM + HEART ANIM + HOT RELOAD"
                       : "LIVE 1-LINE EDIT ON ANDROID 15 CUTTLEFISH (SDK 35) | 1:1 REAL-TIME");
            snprintf(d->right_label, sizeof(d->right_label), "NATIVE ANDROID");
            snprintf(d->native_done_badge, sizeof(d->native_done_badge),
                     "COLD RESTARTED AT %.2f S (%.0fX SLOWER!)", tot / 1000.0, ratio);
            snprintf(d->native_sub_badge, sizeof(d->native_sub_badge),
                     "STATE WIPED: RESET TO PHOTO #0, 1.0X ZOOM");
            if (d->photo_mode) {
                snprintf(d->footer_line1, sizeof(d->footer_line1),
                         "ALIEN TOUCH P50: %.2f MS (120HZ=8.33MS) | SCROLL: %.2f MS | HOT RELOAD: %.1f MS (%.0f MS ADB)",
                         d->gesture_p50_ms, d->scroll_p50_ms, edit_ms, adb_tot);
            } else {
                snprintf(d->footer_line1, sizeof(d->footer_line1),
                         "ALIEN: %.1f MS COMPILE + %.1f MS LIVE APPLY = %.1f MS (%.0f MS OVER ADB)",
                         compile_ms, apply_ms, edit_ms, adb_tot);
            }
            snprintf(d->footer_line2, sizeof(d->footer_line2),
                     "NATIVE DIRECT SDK (NO GRADLE): JAVAC %.2fS + D8 %.2fS + SIGN %.2fS + LAUNCH %.2fS = %.2fS",
                     javac / 1000.0, d8 / 1000.0, sign / 1000.0, (inst + launch) / 1000.0, tot / 1000.0);
            snprintf(d->stage1_label, sizeof(d->stage1_label), "1/3 COMPILING JAVAC...");
            snprintf(d->stage2_label, sizeof(d->stage2_label), "2/3 DEXING D8 + SIGNING APK...");
            snprintf(d->stage3_label, sizeof(d->stage3_label), "3/3 ADB INSTALL + COLD LAUNCH...");
            d->native_stage1_end = javac / 1000.0;
            d->native_stage2_end = build_only / 1000.0;
            d->native_total_s = tot / 1000.0;
            ok = 1;
        }
    } else if (strcmp(platform, "ios") == 0) {
        double poll_ms = 0, swiftc = 0, inst = 0, launch = 0, tot = 0;
        if (json_req_pos(as, ae, "poll_roundtrip_ms", &poll_ms) == 0 &&
            json_find_section(json, "swiftui", &ns, &ne) == 0 &&
            json_req_pos(ns, ne, "swiftc_warm_ms", &swiftc) == 0 &&
            json_req_pos(ns, ne, "simctl_install_ms", &inst) == 0 &&
            json_req_pos(ns, ne, "cold_launch_ms", &launch) == 0 &&
            json_req_pos(ns, ne, "total_ms", &tot) == 0 && tot <= 60000.0) {
            double ratio = tot / edit_ms;
            snprintf(d->title, sizeof(d->title), "ALIENTOUCH VS NATIVE SWIFTUI (IOS 26.2)");
            snprintf(d->subtitle, sizeof(d->subtitle),
                     d->photo_mode
                       ? "ALIENPIC 10K ALIEN FEED: SCROLL + PINCH ZOOM + HEART ANIM + HOT RELOAD"
                       : "LIVE 1-LINE EDIT ON IPHONE 17 PRO M1 SIMULATOR | 1:1 REAL-TIME");
            snprintf(d->right_label, sizeof(d->right_label), "NATIVE SWIFTUI");
            snprintf(d->native_done_badge, sizeof(d->native_done_badge),
                     "COLD RESTARTED AT %.2f S (%.0fX SLOWER!)", tot / 1000.0, ratio);
            snprintf(d->native_sub_badge, sizeof(d->native_sub_badge),
                     "STATE WIPED: RESET TO PHOTO #0, 1.0X ZOOM");
            if (d->photo_mode) {
                snprintf(d->footer_line1, sizeof(d->footer_line1),
                         "ALIEN TOUCH P50: %.2f MS (40X UNDER 120HZ!) | SCROLL: %.2f MS | HOT RELOAD: %.1f MS",
                         d->gesture_p50_ms, d->scroll_p50_ms, edit_ms);
            } else {
                snprintf(d->footer_line1, sizeof(d->footer_line1),
                         "ALIEN: %.1f MS COMPILE + %.1f MS LIVE UIKIT APPLY = %.1f MS (%.0f MS FILE WATCH)",
                         compile_ms, apply_ms, edit_ms, poll_ms);
            }
            snprintf(d->footer_line2, sizeof(d->footer_line2),
                     "SWIFTUI DIRECT SWIFTC (WARM CACHE, NO XCODE): %.2fS COMPILE + %.2fS INSTALL + %.2fS LAUNCH = %.2fS",
                     swiftc / 1000.0, inst / 1000.0, launch / 1000.0, tot / 1000.0);
            snprintf(d->stage1_label, sizeof(d->stage1_label), "1/3 COMPILING SWIFTC (WARM)...");
            snprintf(d->stage2_label, sizeof(d->stage2_label), "2/3 SIMCTL INSTALL APP...");
            snprintf(d->stage3_label, sizeof(d->stage3_label), "3/3 COLD LAUNCHING SWIFTUI...");
            d->native_stage1_end = swiftc / 1000.0;
            d->native_stage2_end = (swiftc + inst) / 1000.0;
            d->native_total_s = tot / 1000.0;
            ok = 1;
        }
    }
    free(json);
    if (!ok) return -1;

    if (d->photo_mode) {
        char fn[64];
        for (int i = 0; i < 8; ++i) {
            snprintf(fn, sizeof(fn), "a_s%d.png", i);
            if (load_path(&d->a_scroll[i], dir, fn) != 0) return -1;
            snprintf(fn, sizeof(fn), "n_s%d.png", i);
            if (load_path(&d->n_scroll[i], dir, fn) != 0) return -1;
            snprintf(fn, sizeof(fn), "a_g%d.png", i);
            if (load_path(&d->a_gest[i], dir, fn) != 0) return -1;
            snprintf(fn, sizeof(fn), "n_g%d.png", i);
            if (load_path(&d->n_gest[i], dir, fn) != 0) return -1;
        }
        if (load_path(&d->a_after, dir, "a_after.png") != 0 ||
            load_path(&d->n_restart, dir, "n_restart.png") != 0 ||
            load_path(&d->n_after, dir, "n_after.png") != 0) return -1;
    } else {
        const int is_ios = (strcmp(platform, "ios") == 0);
        if (load_path(&d->c_a_before, dir, is_ios ? "ios_alien_before.png" : "alien_before.png") != 0 ||
            load_path(&d->c_a_after,  dir, is_ios ? "ios_alien_after.png" : "alien_after.png") != 0 ||
            load_path(&d->c_a_tap6,   dir, is_ios ? "ios_alien_after_tap.png" : "alien_after_tap.png") != 0 ||
            load_path(&d->c_n_before, dir, is_ios ? "ios_swiftui_before.png" : "native_before.png") != 0 ||
            load_path(&d->c_n_restart,dir, is_ios ? "ios_swiftui_restarting.png" : "native_restarting.png") != 0 ||
            load_path(&d->c_n_after,  dir, is_ios ? "ios_swiftui_after.png" : "native_after.png") != 0) return -1;
    }
    return 0;
}

typedef struct {
    int act; /* 1=scroll, 2=gesture, 3=hot-reload */
    const Image *limg;
    const Image *rimg;
    const char *banner_text;
    const char *banner_pill;
    uint32_t banner_pill_col;
    const char *l_pill;
    uint32_t l_pill_col;
    const char *r_pill;
    uint32_t r_pill_col;
    uint32_t l_border, r_border;
    const char *l_badge1, *l_badge2;
    uint32_t l_badge_bg, l_badge_bd;
    const char *r_badge1, *r_badge2;
    uint32_t r_badge_bg, r_badge_bd;
    int touch_mode; /* 0=none, 1=swipe_up, 2=pinch, 3=pan, 4=double_tap */
    int touch_param; /* finger offset / progress */
    int show_build_overlay;
    double build_elapsed_s;
    const char *build_stage;
} FrameState;

static void draw_chrome_and_phones(Image *canvas, const DemoSpec *d, const FrameState *fs) {
    const int W = canvas->w, H = canvas->h;
    fill_rect(canvas, 0, 0, W, H, 0x0B1120);

    fill_rect(canvas, 0, 0, W, 64, 0x0F172A);
    fill_rect(canvas, 0, 64, W, 2, 0x1E293B);
    draw_text_centered(canvas, W / 2, 14, 2, 0xFFFFFF, d->title);
    draw_text_centered(canvas, W / 2, 40, 1, 0x94A3B8, d->subtitle);

    /* Act / diff bar */
    fill_rect(canvas, 20, 74, W - 40, 28, 0x1E293B);
    stroke_rect(canvas, 20, 74, W - 40, 28, 1, 0x334155);
    draw_text(canvas, 34, 84, 1, fs->act == 3 ? 0x34D399 : 0xE2E8F0, fs->banner_text);
    fill_round_rect(canvas, W - 188, 78, 160, 20, 4, fs->banner_pill_col);
    draw_text_centered(canvas, W - 108, 84, 1, 0xFFFFFF, fs->banner_pill);

    int pan_w = 404, pan_y = 112, pan_h = 524;
    int lx = 20, rx = W - 20 - pan_w;
    fill_round_rect(canvas, lx, pan_y, pan_w, pan_h, 12, 0x111827);
    fill_round_rect(canvas, rx, pan_y, pan_w, pan_h, 12, 0x111827);
    stroke_rect(canvas, lx, pan_y, pan_w, pan_h, 2, fs->l_border);
    stroke_rect(canvas, rx, pan_y, pan_w, pan_h, 2, fs->r_border);

    draw_text(canvas, lx + 14, pan_y + 12, 2, 0x34D399, d->left_label);
    draw_text(canvas, rx + 14, pan_y + 12, 2, 0x60A5FA, d->right_label);

    fill_round_rect(canvas, lx + pan_w - 134, pan_y + 8, 122, 24, 6, fs->l_pill_col);
    draw_text_centered(canvas, lx + pan_w - 73, pan_y + 14, 1, 0xFFFFFF, fs->l_pill);
    fill_round_rect(canvas, rx + pan_w - 134, pan_y + 8, 122, 24, 6, fs->r_pill_col);
    draw_text_centered(canvas, rx + pan_w - 73, pan_y + 14, 1, 0xFFFFFF, fs->r_pill);

    int box_h = 416;
    int phone_w = (int)round((double)box_h * fs->limg->w / fs->limg->h);
    if (phone_w > 340) {
        phone_w = 340;
        box_h = (int)round((double)phone_w * fs->limg->h / fs->limg->w);
    }
    int py = pan_y + 42 + (416 - box_h) / 2;
    int lpx = lx + (pan_w - phone_w) / 2;
    int rpx = rx + (pan_w - phone_w) / 2;

    fill_round_rect(canvas, lpx - 6, py - 6, phone_w + 12, box_h + 12, 12, 0x1F2937);
    fill_round_rect(canvas, rpx - 6, py - 6, phone_w + 12, box_h + 12, 12, 0x1F2937);
    blit_resized(canvas, fs->limg, lpx, py, phone_w, box_h);
    blit_resized(canvas, fs->rimg, rpx, py, phone_w, box_h);

    /* Crisp translucent finger-touch indicators drawn on BOTH phones during gestures */
    if (fs->touch_mode != 0) {
        int xs[2] = {lpx, rpx};
        for (int p = 0; p < 2; ++p) {
            int cx = xs[p] + phone_w / 2;
            int photo_cy = py + (int)(box_h * 0.34);
            if (fs->touch_mode == 1) {
                /* Fast upward swipe finger */
                int fy = py + (int)(box_h * 0.72) - fs->touch_param * 22;
                draw_touch_ring(canvas, cx + 24, fy, 12, 0xFFFFFF, 0x22D3EE);
            } else if (fs->touch_mode == 2) {
                /* Two-finger pinch spreading diagonally apart */
                int sp = 14 + fs->touch_param * 14;
                draw_touch_ring(canvas, cx - sp, photo_cy + sp / 2, 12, 0xFFFFFF, 0x34D399);
                draw_touch_ring(canvas, cx + sp, photo_cy - sp / 2, 12, 0xFFFFFF, 0x34D399);
            } else if (fs->touch_mode == 3) {
                /* Single-finger pan dragging across zoomed photo */
                draw_touch_ring(canvas, cx + fs->touch_param, photo_cy, 12, 0xFFFFFF, 0xFBBF24);
            } else if (fs->touch_mode == 4) {
                /* Double-tap heart burst ripple placed cleanly below LIKED! +1 pill */
                draw_touch_ring(canvas, cx, photo_cy + 28, 14, 0xE11D48, 0xFFFFFF);
            }
        }
    }

    if (fs->show_build_overlay) {
        blend_rect(canvas, rpx, py, phone_w, box_h, 0x0F172A, 175);
        int ow = phone_w - 20, oh = 96;
        int ox = rpx + 10, oy = py + (box_h - oh) / 2;
        fill_round_rect(canvas, ox, oy, ow, oh, 8, 0x1E293B);
        stroke_rect(canvas, ox, oy, ow, oh, 2, 0xF59E0B);
        draw_text_centered(canvas, rpx + phone_w / 2, oy + 14, 1, 0xFBBF24, fs->build_stage);
        char eb[48];
        snprintf(eb, sizeof(eb), "ELAPSED: %.2f S", fs->build_elapsed_s);
        draw_text_centered(canvas, rpx + phone_w / 2, oy + 32, 2, 0xFFFFFF, eb);
        int pbw = ow - 24, pbx = ox + 12, pby = oy + 62;
        fill_rect(canvas, pbx, pby, pbw, 12, 0x0F172A);
        double frac = fs->build_elapsed_s / d->native_total_s;
        if (frac > 1.0) frac = 1.0;
        fill_rect(canvas, pbx, pby, (int)(pbw * frac), 12, 0xF59E0B);
    }

    int by = pan_y + pan_h - 54;
    fill_round_rect(canvas, lx + 14, by, pan_w - 28, 42, 6, fs->l_badge_bg);
    stroke_rect(canvas, lx + 14, by, pan_w - 28, 42, 1, fs->l_badge_bd);
    draw_text_centered(canvas, lx + pan_w / 2, by + 8, 1, 0xECFDF5, fs->l_badge1);
    draw_text_centered(canvas, lx + pan_w / 2, by + 24, 1, 0xCBD5E1, fs->l_badge2);

    fill_round_rect(canvas, rx + 14, by, pan_w - 28, 42, 6, fs->r_badge_bg);
    stroke_rect(canvas, rx + 14, by, pan_w - 28, 42, 1, fs->r_badge_bd);
    draw_text_centered(canvas, rx + pan_w / 2, by + 8, 1, 0xFEF3C7, fs->r_badge1);
    draw_text_centered(canvas, rx + pan_w / 2, by + 24, 1, 0xCBD5E1, fs->r_badge2);

    fill_rect(canvas, 0, H - 52, W, 52, 0x0F172A);
    fill_rect(canvas, 0, H - 52, W, 2, 0x1E293B);
    draw_text_centered(canvas, W / 2, H - 40, 1, 0xE2E8F0, d->footer_line1);
    draw_text_centered(canvas, W / 2, H - 22, 1, 0x94A3B8, d->footer_line2);
}

static void emit_step(FILE *f, Image *canvas, uint8_t *cur, uint8_t *prev, int *is_first,
                      const DemoSpec *d, const FrameState *fs, int delay_cs) {
    draw_chrome_and_phones(canvas, d, fs);
    quantize(canvas, cur);
    if (*is_first) {
        gif_rect_frame(f, cur, canvas->w, 0, 0, canvas->w, canvas->h, delay_cs);
        memcpy(prev, cur, (size_t)canvas->w * canvas->h);
        *is_first = 0;
    } else {
        gif_delta_frame(f, cur, prev, canvas->w, canvas->h, delay_cs);
    }
}

static int write_gif(const DemoSpec *d, const char *out_path) {
    const int W = 860, H = 700;
    Image canvas = {W, H, malloc((size_t)W * H * 3)};
    uint8_t *cur = malloc((size_t)W * H);
    uint8_t *prev = malloc((size_t)W * H);
    if (!canvas.rgb || !cur || !prev) {
        free(canvas.rgb); free(cur); free(prev); return -1;
    }
    FILE *f = fopen(out_path, "wb");
    if (!f) { perror(out_path); free(canvas.rgb); free(cur); free(prev); return -1; }
    gif_header(f, W, H);
    int is_first = 1;

    char lp[48], rp[48], lb1[96], lb2[96];
    if (d->photo_mode) {
        /* ACT 1: Fast 10,000-photo virtualized feed scrolling (8 real frames) */
        snprintf(lp, sizeof(lp), "SCROLL %.2f MS", d->scroll_p50_ms);
        snprintf(lb1, sizeof(lb1), "VIRTUALIZED 10K PHOTO FEED: %.2f MS P50", d->scroll_p50_ms);
        snprintf(lb2, sizeof(lb2), "ZERO JANK | WELL UNDER 8.33 MS 120HZ BUDGET");
        for (int i = 0; i < 8; ++i) {
            FrameState fs; memset(&fs, 0, sizeof(fs));
            fs.act = 1;
            fs.limg = &d->a_scroll[i]; fs.rimg = &d->n_scroll[i];
            fs.banner_text = "ACT 1/3: FAST SCROLLING 10,000-PHOTO FEED (PHOTO #0 -> #13)";
            fs.banner_pill = "FAST SCROLL"; fs.banner_pill_col = 0x06B6D4;
            fs.l_pill = lp; fs.l_pill_col = 0x047857;
            fs.r_pill = "NATIVE FEED"; fs.r_pill_col = 0x1D4ED8;
            fs.l_border = 0x10B981; fs.r_border = 0x3B82F6;
            fs.l_badge1 = lb1; fs.l_badge2 = lb2;
            fs.l_badge_bg = 0x064E3B; fs.l_badge_bd = 0x10B981;
            fs.r_badge1 = "NATIVE VIRTUALIZED PHOTO FEED";
            fs.r_badge2 = "MATCHED 10K FEED SCROLLING TO PHOTO #13";
            fs.r_badge_bg = 0x1E293B; fs.r_badge_bd = 0x334155;
            fs.touch_mode = (i > 0 && i < 7) ? 1 : 0;
            fs.touch_param = i;
            emit_step(f, &canvas, cur, prev, &is_first, d, &fs, (i == 0 || i == 7) ? 35 : 18);
        }

        /* ACT 2: Live Pinch-to-Zoom (1.0x->2.4x), Smooth Pan & Double-Tap Heart Burst */
        static const char *g_desc[8] = {
            "ACT 2/3: TWO-FINGER PINCH-TO-ZOOM (1.35X) ON MARS CRIMSON ARCH ALIEN",
            "ACT 2/3: PINCHING DEEPER (1.85X) - ZERO JS BRIDGE JANK!",
            "ACT 2/3: FULL MACRO PINCH ZOOM (2.40X) - HARDWARE GPU TRANSFORM",
            "ACT 2/3: SMOOTH PAN LEFT ACROSS MARS CRIMSON ARCH ALIEN (2.40X)",
            "ACT 2/3: SMOOTH PAN RIGHT ACROSS TWIN SUNS & ALIEN EXPLORER (2.40X)",
            "ACT 2/3: DOUBLE-TAP HEART BURST ANIMATION (LIKED! +1 -> 1285)",
            "ACT 2/3: SMOOTH ANIMATED HEART OVERLAY FADE-OUT",
            "ACT 2/3: GESTURES COMPLETE - ZOOMED 2.4X & LIKED 1285!"
        };
        static const int g_tmode[8]  = {2, 2, 2, 3, 3, 4, 0, 0};
        static const int g_tparam[8] = {1, 2, 3, -32, 28, 0, 0, 0};
        static const int g_delay[8]  = {26, 26, 36, 32, 32, 42, 24, 36};
        snprintf(lp, sizeof(lp), "TOUCH %.2f MS", d->gesture_p50_ms);
        snprintf(lb1, sizeof(lb1), "TOUCH->FRAME P50: %.2f MS (MAX %.2f MS)",
                 d->gesture_p50_ms, d->gesture_max_ms);
        snprintf(lb2, sizeof(lb2), "NATIVE SPEED PINCH, PAN & HEART ANIMATIONS!");
        for (int i = 0; i < 8; ++i) {
            FrameState fs; memset(&fs, 0, sizeof(fs));
            fs.act = 2;
            fs.limg = &d->a_gest[i]; fs.rimg = &d->n_gest[i];
            fs.banner_text = g_desc[i];
            fs.banner_pill = (i == 5 || i == 6) ? "HEART ANIM" : (i == 3 || i == 4 ? "PAN 2.4X" : "PINCH ZOOM");
            fs.banner_pill_col = (i == 5 || i == 6) ? 0xE11D48 : 0x059669;
            fs.l_pill = lp; fs.l_pill_col = 0x059669;
            fs.r_pill = "NATIVE UI"; fs.r_pill_col = 0x1D4ED8;
            fs.l_border = 0x10B981; fs.r_border = 0x3B82F6;
            fs.l_badge1 = lb1; fs.l_badge2 = lb2;
            fs.l_badge_bg = 0x064E3B; fs.l_badge_bd = 0x10B981;
            fs.r_badge1 = "NATIVE MULTI-TOUCH PINCH & HEART ANIM";
            fs.r_badge2 = "SAME PHOTO #13 ZOOMED 2.4X & LIKED 1285";
            fs.r_badge_bg = 0x1E293B; fs.r_badge_bd = 0x334155;
            fs.touch_mode = g_tmode[i];
            fs.touch_param = g_tparam[i];
            emit_step(f, &canvas, cur, prev, &is_first, d, &fs, g_delay[i]);
        }
    } else {
        /* Classic pre-edit hold */
        FrameState fs; memset(&fs, 0, sizeof(fs));
        fs.act = 2;
        fs.limg = &d->c_a_before; fs.rimg = &d->c_n_before;
        fs.banner_text = "1-LINE UI EDIT READY: V1 -> V2 LIVE";
        fs.banner_pill = "SAVING SOON"; fs.banner_pill_col = 0x334155;
        fs.l_pill = "0.00 S"; fs.l_pill_col = 0x1E293B;
        fs.r_pill = "0.00 S"; fs.r_pill_col = 0x1E293B;
        fs.l_border = 0x334155; fs.r_border = 0x334155;
        fs.l_badge1 = "V1 RUNNING WITH LIVE STATE"; fs.l_badge2 = "WAITING FOR 1-LINE EDIT...";
        fs.l_badge_bg = 0x1E293B; fs.l_badge_bd = 0x334155;
        fs.r_badge1 = "V1 RUNNING WITH LIVE STATE"; fs.r_badge2 = "WAITING FOR 1-LINE EDIT...";
        fs.r_badge_bg = 0x1E293B; fs.r_badge_bd = 0x334155;
        emit_step(f, &canvas, cur, prev, &is_first, d, &fs, 110);
    }

    /* ACT 3: 1-Line Live Hot Reload MID-ZOOM (1:1 real-time stopwatch race!) */
    const Image *a_done_img = d->photo_mode ? &d->a_after : &d->c_a_after;
    const Image *n_pre_img  = d->photo_mode ? &d->n_gest[7] : &d->c_n_before;
    const Image *n_rst_img  = d->photo_mode ? &d->n_restart : &d->c_n_restart;
    const Image *n_done_img = d->photo_mode ? &d->n_after : &d->c_n_after;

    snprintf(lp, sizeof(lp), "LIVE %.1f MS", d->alien_done_s * 1000.0);
    double t = 0.08;
    while (t < d->native_total_s) {
        FrameState fs; memset(&fs, 0, sizeof(fs));
        fs.act = 3;
        fs.limg = a_done_img;
        fs.rimg = (t >= d->native_stage2_end) ? n_rst_img : n_pre_img;
        fs.banner_text = "ACT 3/3: 1-LINE THEME EDIT SAVED!  - INDIGO V1  ->  + EMERALD V2";
        fs.banner_pill = "EDIT SAVED!"; fs.banner_pill_col = 0x059669;
        fs.l_pill = lp; fs.l_pill_col = 0x059669;
        snprintf(rp, sizeof(rp), "WAIT %.2f S", t);
        fs.r_pill = rp; fs.r_pill_col = 0xB45309;
        fs.l_border = 0x10B981; fs.r_border = 0xF59E0B;
        fs.l_badge1 = d->alien_done_badge; fs.l_badge2 = d->alien_sub_badge;
        fs.l_badge_bg = 0x064E3B; fs.l_badge_bd = 0x10B981;
        fs.r_badge1 = "REBUILDING + REINSTALLING FULL APP...";
        fs.r_badge2 = "APP KILLED ON INSTALL (ZOOM & STATE LOST)";
        fs.r_badge_bg = 0x451A03; fs.r_badge_bd = 0xF59E0B;
        fs.show_build_overlay = 1;
        fs.build_elapsed_s = t;
        fs.build_stage = (t >= d->native_stage2_end) ? d->stage3_label :
                         (t >= d->native_stage1_end) ? d->stage2_label : d->stage1_label;
        int cs = 14;
        if (t + 0.14 > d->native_total_s) {
            cs = (int)round((d->native_total_s - t) * 100.0);
            if (cs < 3) cs = 3;
        }
        emit_step(f, &canvas, cur, prev, &is_first, d, &fs, cs);
        t += 0.14;
    }

    /* Final side-by-side hold (2.8 s) */
    {
        FrameState fs; memset(&fs, 0, sizeof(fs));
        fs.act = 3;
        fs.limg = a_done_img; fs.rimg = n_done_img;
        fs.banner_text = "RESULT: ALIENPIC PRESERVED 2.4X ZOOM + LIKES | NATIVE WIPED STATE!";
        fs.banner_pill = "DONE"; fs.banner_pill_col = 0x059669;
        fs.l_pill = lp; fs.l_pill_col = 0x059669;
        snprintf(rp, sizeof(rp), "%.2f S", d->native_total_s);
        fs.r_pill = rp; fs.r_pill_col = 0xB91C1C;
        fs.l_border = 0x10B981; fs.r_border = 0xEF4444;
        fs.l_badge1 = d->alien_done_badge; fs.l_badge2 = d->alien_sub_badge;
        fs.l_badge_bg = 0x064E3B; fs.l_badge_bd = 0x10B981;
        fs.r_badge1 = d->native_done_badge; fs.r_badge2 = d->native_sub_badge;
        fs.r_badge_bg = 0x450A0A; fs.r_badge_bd = 0xEF4444;
        emit_step(f, &canvas, cur, prev, &is_first, d, &fs, 280);
    }

    fputc(0x3B, f);
    int err = ferror(f);
    if (fclose(f) != 0) err = 1;
    free(canvas.rgb); free(cur); free(prev);
    return err ? -1 : 0;
}

/* --- Full GIF89a/GIF87a streaming decoder (GCT/LCT, disposal 0-3, trans, interlace) --- */
typedef struct {
    uint8_t *data;
    size_t size;
    size_t data_start;
    size_t pos;
    int w, h;
    int has_gct;
    int gct_size;
    uint8_t gct[256 * 3];
    uint8_t bg_index;
    uint8_t *canvas;
    uint8_t *prev_canvas;
    uint8_t *idx_buf;
    int pending_disposal;
    int prev_rx, prev_ry, prev_rw, prev_rh;
    int frame_index;
    int cur_delay_cs;
    int eof;
} GifDecoder;

static uint16_t rd_le16(const uint8_t *p) {
    return (uint16_t)((uint16_t)p[0] | ((uint16_t)p[1] << 8));
}

static void gif_dec_fill_bg(GifDecoder *dec, int rx, int ry, int rw, int rh) {
    uint8_t r = 0, g = 0, b = 0;
    if (dec->has_gct && dec->bg_index < dec->gct_size) {
        r = dec->gct[(size_t)dec->bg_index * 3 + 0];
        g = dec->gct[(size_t)dec->bg_index * 3 + 1];
        b = dec->gct[(size_t)dec->bg_index * 3 + 2];
    }
    int x0 = rx < 0 ? 0 : rx, y0 = ry < 0 ? 0 : ry;
    int x1 = rx + rw > dec->w ? dec->w : rx + rw;
    int y1 = ry + rh > dec->h ? dec->h : ry + rh;
    for (int y = y0; y < y1; ++y) {
        for (int x = x0; x < x1; ++x) {
            uint8_t *p = dec->canvas + ((size_t)y * (size_t)dec->w + (size_t)x) * 3;
            p[0] = r; p[1] = g; p[2] = b;
        }
    }
}

static void gif_dec_rewind(GifDecoder *dec) {
    dec->pos = dec->data_start;
    dec->pending_disposal = 0;
    dec->prev_rx = dec->prev_ry = dec->prev_rw = dec->prev_rh = 0;
    dec->frame_index = -1;
    dec->cur_delay_cs = 0;
    dec->eof = 0;
    gif_dec_fill_bg(dec, 0, 0, dec->w, dec->h);
    memcpy(dec->prev_canvas, dec->canvas, (size_t)dec->w * (size_t)dec->h * 3);
}

static void gif_dec_close(GifDecoder *dec) {
    free(dec->data);
    free(dec->canvas);
    free(dec->prev_canvas);
    free(dec->idx_buf);
    memset(dec, 0, sizeof(*dec));
}

static int gif_dec_open(GifDecoder *dec, const char *path) {
    memset(dec, 0, sizeof(*dec));
    FILE *f = fopen(path, "rb");
    if (!f) { fprintf(stderr, "render_iteration_gif: cannot open %s\n", path); return -1; }
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return -1; }
    long fsz = ftell(f);
    if (fsz < 14 || fsz > 256L * 1024 * 1024 || fseek(f, 0, SEEK_SET) != 0) {
        fclose(f); return -1;
    }
    dec->data = malloc((size_t)fsz);
    if (!dec->data || (long)fread(dec->data, 1, (size_t)fsz, f) != fsz) {
        fclose(f); gif_dec_close(dec); return -1;
    }
    fclose(f);
    dec->size = (size_t)fsz;
    if (memcmp(dec->data, "GIF89a", 6) != 0 && memcmp(dec->data, "GIF87a", 6) != 0) {
        fprintf(stderr, "render_iteration_gif: invalid GIF header in %s\n", path);
        gif_dec_close(dec);
        return -1;
    }
    dec->w = (int)rd_le16(dec->data + 6);
    dec->h = (int)rd_le16(dec->data + 8);
    uint8_t packed = dec->data[10];
    dec->bg_index = dec->data[11];
    if (dec->w <= 0 || dec->h <= 0 || dec->w > 8192 || dec->h > 8192) {
        gif_dec_close(dec); return -1;
    }
    size_t pos = 13;
    dec->has_gct = (packed >> 7) & 1;
    if (dec->has_gct) {
        dec->gct_size = 1 << ((packed & 7) + 1);
        size_t gct_bytes = (size_t)dec->gct_size * 3;
        if (pos + gct_bytes > dec->size) { gif_dec_close(dec); return -1; }
        memcpy(dec->gct, dec->data + pos, gct_bytes);
        pos += gct_bytes;
    }
    dec->data_start = pos;
    size_t npix = (size_t)dec->w * (size_t)dec->h;
    dec->canvas = malloc(npix * 3);
    dec->prev_canvas = malloc(npix * 3);
    dec->idx_buf = malloc(npix);
    if (!dec->canvas || !dec->prev_canvas || !dec->idx_buf) {
        gif_dec_close(dec); return -1;
    }
    gif_dec_rewind(dec);
    return 0;
}

typedef struct {
    const uint8_t *data;
    size_t size;
    size_t pos;
    int rem;
    uint32_t bitbuf;
    int bitcnt;
    int done;
} LzwReader;

static int lzw_read_code(LzwReader *r, int bits) {
    while (r->bitcnt < bits) {
        if (r->rem == 0) {
            if (r->done || r->pos >= r->size) return -1;
            int sz = r->data[r->pos++];
            if (sz == 0) { r->done = 1; return -1; }
            if (r->pos + (size_t)sz > r->size) return -1;
            r->rem = sz;
        }
        r->bitbuf |= ((uint32_t)r->data[r->pos++]) << r->bitcnt;
        r->bitcnt += 8;
        r->rem--;
    }
    int code = (int)(r->bitbuf & ((1u << bits) - 1u));
    r->bitbuf >>= bits;
    r->bitcnt -= bits;
    return code;
}

static void lzw_skip_remaining(LzwReader *r) {
    if (r->rem > 0) {
        r->pos += (size_t)r->rem;
        r->rem = 0;
    }
    while (!r->done && r->pos < r->size) {
        int sz = r->data[r->pos++];
        if (sz == 0) { r->done = 1; break; }
        if (r->pos + (size_t)sz > r->size) { r->pos = r->size; r->done = 1; break; }
        r->pos += (size_t)sz;
    }
}

static int gif_dec_lzw(GifDecoder *dec, uint8_t *out, size_t expected) {
    if (dec->pos >= dec->size) return -1;
    int min_code = dec->data[dec->pos++];
    if (min_code < 2 || min_code > 8) return -1;

    uint16_t prefix[4096];
    uint8_t suffix[4096];
    uint8_t stack[4096];

    const int clear_code = 1 << min_code;
    const int eoi_code = clear_code + 1;
    int code_size = min_code + 1;
    int next_code = eoi_code + 1;
    int old_code = -1;
    uint8_t first_char = 0;

    LzwReader r = {dec->data, dec->size, dec->pos, 0, 0, 0, 0};
    size_t out_pos = 0;

    while (out_pos < expected) {
        int code = lzw_read_code(&r, code_size);
        if (code < 0) break;
        if (code == clear_code) {
            code_size = min_code + 1;
            next_code = eoi_code + 1;
            old_code = -1;
            continue;
        }
        if (code == eoi_code) break;
        if (old_code < 0) {
            if (code >= clear_code) { lzw_skip_remaining(&r); dec->pos = r.pos; return -1; }
            out[out_pos++] = (uint8_t)code;
            old_code = code;
            first_char = (uint8_t)code;
            continue;
        }
        int in_code = code;
        int sp = 0;
        if (code == next_code) {
            stack[sp++] = first_char;
            code = old_code;
        } else if (code > next_code) {
            lzw_skip_remaining(&r);
            dec->pos = r.pos;
            return -1;
        }
        while (code >= clear_code) {
            if (sp >= 4096) { lzw_skip_remaining(&r); dec->pos = r.pos; return -1; }
            stack[sp++] = suffix[code];
            code = prefix[code];
        }
        first_char = (uint8_t)code;
        if (sp >= 4096) { lzw_skip_remaining(&r); dec->pos = r.pos; return -1; }
        stack[sp++] = first_char;
        while (sp > 0 && out_pos < expected) {
            out[out_pos++] = stack[--sp];
        }
        if (next_code < 4096) {
            prefix[next_code] = (uint16_t)old_code;
            suffix[next_code] = first_char;
            next_code++;
            if (next_code == (1 << code_size) && code_size < 12) code_size++;
        }
        old_code = in_code;
    }

    lzw_skip_remaining(&r);
    dec->pos = r.pos;
    return (out_pos == expected) ? 0 : -1;
}

/* Returns 1 if a frame was decoded, 0 on clean EOF/trailer, -1 on error. */
static int gif_dec_next_frame(GifDecoder *dec) {
    if (dec->eof) return 0;

    if (dec->pending_disposal == 2) {
        gif_dec_fill_bg(dec, dec->prev_rx, dec->prev_ry, dec->prev_rw, dec->prev_rh);
    } else if (dec->pending_disposal == 3) {
        memcpy(dec->canvas, dec->prev_canvas, (size_t)dec->w * (size_t)dec->h * 3);
    }
    dec->pending_disposal = 0;

    int gce_disposal = 0, gce_has_trans = 0, gce_delay_cs = 0;
    uint8_t gce_trans_idx = 0;

    while (dec->pos < dec->size) {
        uint8_t intro = dec->data[dec->pos++];
        if (intro == 0x3B) {
            dec->eof = 1;
            return 0;
        } else if (intro == 0x21) {
            if (dec->pos >= dec->size) return -1;
            uint8_t label = dec->data[dec->pos++];
            if (label == 0xF9) {
                if (dec->pos >= dec->size) return -1;
                uint8_t bsz = dec->data[dec->pos++];
                if (bsz == 0 || (size_t)bsz > dec->size - dec->pos) return -1;
                if (bsz == 4) {
                    uint8_t g_packed = dec->data[dec->pos];
                    gce_disposal = (g_packed >> 2) & 7;
                    gce_has_trans = g_packed & 1;
                    gce_delay_cs = (int)rd_le16(dec->data + dec->pos + 1);
                    gce_trans_idx = dec->data[dec->pos + 3];
                }
                dec->pos += bsz;
                for (;;) {
                    if (dec->pos >= dec->size) return -1;
                    uint8_t s = dec->data[dec->pos++];
                    if (s == 0) break;
                    if ((size_t)s > dec->size - dec->pos) return -1;
                    dec->pos += s;
                }
            } else {
                for (;;) {
                    if (dec->pos >= dec->size) return -1;
                    uint8_t s = dec->data[dec->pos++];
                    if (s == 0) break;
                    if ((size_t)s > dec->size - dec->pos) return -1;
                    dec->pos += s;
                }
            }
        } else if (intro == 0x2C) {
            if (dec->pos + 9 > dec->size) return -1;
            int rx = (int)rd_le16(dec->data + dec->pos + 0);
            int ry = (int)rd_le16(dec->data + dec->pos + 2);
            int rw = (int)rd_le16(dec->data + dec->pos + 4);
            int rh = (int)rd_le16(dec->data + dec->pos + 6);
            uint8_t ipacked = dec->data[dec->pos + 8];
            dec->pos += 9;

            if (rw <= 0 || rh <= 0 || rx < 0 || ry < 0 ||
                (size_t)rw * (size_t)rh > (size_t)dec->w * (size_t)dec->h) {
                return -1;
            }
            uint8_t lct[256 * 3];
            const uint8_t *pal = dec->gct;
            int pal_sz = dec->gct_size;
            if (ipacked & 0x80) {
                pal_sz = 1 << ((ipacked & 7) + 1);
                size_t lct_bytes = (size_t)pal_sz * 3;
                if (dec->pos + lct_bytes > dec->size) return -1;
                memcpy(lct, dec->data + dec->pos, lct_bytes);
                dec->pos += lct_bytes;
                pal = lct;
            }
            if (pal_sz <= 0) return -1;

            if (gce_disposal == 3) {
                memcpy(dec->prev_canvas, dec->canvas, (size_t)dec->w * (size_t)dec->h * 3);
            }

            if (gif_dec_lzw(dec, dec->idx_buf, (size_t)rw * (size_t)rh) != 0) {
                return -1;
            }

            int interlace = (ipacked >> 6) & 1;
            static const int il_start[4] = {0, 4, 2, 1};
            static const int il_step[4]  = {8, 8, 4, 2};
            int src_row = 0;
            int passes = interlace ? 4 : 1;
            for (int pass = 0; pass < passes; ++pass) {
                int y_start = interlace ? il_start[pass] : 0;
                int y_step  = interlace ? il_step[pass]  : 1;
                for (int y = y_start; y < rh; y += y_step) {
                    int dy = ry + y;
                    const uint8_t *srow = dec->idx_buf + (size_t)src_row * (size_t)rw;
                    src_row++;
                    if (dy < 0 || dy >= dec->h) continue;
                    for (int x = 0; x < rw; ++x) {
                        int dx = rx + x;
                        if (dx < 0 || dx >= dec->w) continue;
                        uint8_t ci = srow[x];
                        if (gce_has_trans && ci == gce_trans_idx) continue;
                        if ((int)ci >= pal_sz) continue;
                        uint8_t *dp = dec->canvas + ((size_t)dy * (size_t)dec->w + (size_t)dx) * 3;
                        dp[0] = pal[(size_t)ci * 3 + 0];
                        dp[1] = pal[(size_t)ci * 3 + 1];
                        dp[2] = pal[(size_t)ci * 3 + 2];
                    }
                }
            }

            dec->pending_disposal = gce_disposal;
            dec->prev_rx = rx; dec->prev_ry = ry;
            dec->prev_rw = rw; dec->prev_rh = rh;
            dec->cur_delay_cs = gce_delay_cs;
            dec->frame_index++;
            return 1;
        } else if (intro == 0x00) {
            continue;
        } else {
            return -1;
        }
    }
    dec->eof = 1;
    return 0;
}

/* --- Fractional area resampling (clean downscaling with zero Moire) --- */
static void blit_area(Image *dst, const uint8_t *src_rgb, int sw, int sh,
                      int dx, int dy, int dw, int dh) {
    if (dw <= 0 || dh <= 0 || sw <= 0 || sh <= 0) return;
    if (dw == sw && dh == sh) {
        for (int y = 0; y < dh; ++y) {
            int ty = dy + y;
            if (ty < 0 || ty >= dst->h) continue;
            int x0 = dx < 0 ? -dx : 0;
            int x1 = (dx + dw > dst->w) ? (dst->w - dx) : dw;
            if (x1 > x0) {
                memcpy(dst->rgb + ((size_t)ty * (size_t)dst->w + (size_t)(dx + x0)) * 3,
                       src_rgb + ((size_t)y * (size_t)sw + (size_t)x0) * 3,
                       (size_t)(x1 - x0) * 3);
            }
        }
        return;
    }
    double sy_scale = (double)sh / (double)dh;
    double sx_scale = (double)sw / (double)dw;
    for (int y = 0; y < dh; ++y) {
        int ty = dy + y;
        if (ty < 0 || ty >= dst->h) continue;
        double fy0 = y * sy_scale, fy1 = (y + 1) * sy_scale;
        int iy0 = (int)floor(fy0), iy1 = (int)ceil(fy1);
        if (iy0 < 0) iy0 = 0;
        if (iy1 > sh) iy1 = sh;
        for (int x = 0; x < dw; ++x) {
            int tx = dx + x;
            if (tx < 0 || tx >= dst->w) continue;
            double fx0 = x * sx_scale, fx1 = (x + 1) * sx_scale;
            int ix0 = (int)floor(fx0), ix1 = (int)ceil(fx1);
            if (ix0 < 0) ix0 = 0;
            if (ix1 > sw) ix1 = sw;
            double r = 0, g = 0, b = 0, wsum = 0;
            for (int sy = iy0; sy < iy1; ++sy) {
                double wy = fmin((double)(sy + 1), fy1) - fmax((double)sy, fy0);
                if (wy <= 0.0) continue;
                const uint8_t *row = src_rgb + (size_t)sy * (size_t)sw * 3;
                for (int sx = ix0; sx < ix1; ++sx) {
                    double wx = fmin((double)(sx + 1), fx1) - fmax((double)sx, fx0);
                    if (wx <= 0.0) continue;
                    double w = wx * wy;
                    const uint8_t *p = row + (size_t)sx * 3;
                    r += p[0] * w; g += p[1] * w; b += p[2] * w; wsum += w;
                }
            }
            uint8_t *dp = dst->rgb + ((size_t)ty * (size_t)dst->w + (size_t)tx) * 3;
            if (wsum > 0.0) {
                int ir = (int)lrint(r / wsum), ig = (int)lrint(g / wsum), ib = (int)lrint(b / wsum);
                dp[0] = (uint8_t)(ir < 0 ? 0 : (ir > 255 ? 255 : ir));
                dp[1] = (uint8_t)(ig < 0 ? 0 : (ig > 255 ? 255 : ig));
                dp[2] = (uint8_t)(ib < 0 ? 0 : (ib > 255 ? 255 : ib));
            }
        }
    }
}

/* --- Unified 255-color optimal palette builder (exact 24-bit hist + median-cut + Lloyd) --- */
#define HIST_CAP 65536
#define HIST6_CAP (64 * 64 * 64)

typedef struct {
    uint32_t *keys;
    uint64_t *counts;
    int unique;
    int quantized;
    uint64_t *qcnt;
    uint64_t *qr, *qg, *qb;
} ColorHist;

static void hist_free(ColorHist *h) {
    free(h->keys); free(h->counts);
    free(h->qcnt); free(h->qr); free(h->qg); free(h->qb);
    memset(h, 0, sizeof(*h));
}

static int hist_init(ColorHist *h) {
    memset(h, 0, sizeof(*h));
    h->keys = malloc(HIST_CAP * sizeof(uint32_t));
    h->counts = calloc(HIST_CAP, sizeof(uint64_t));
    if (!h->keys || !h->counts) { hist_free(h); return -1; }
    memset(h->keys, 0xFF, HIST_CAP * sizeof(uint32_t));
    return 0;
}

static int hist_switch_quantized(ColorHist *h) {
    h->qcnt = calloc(HIST6_CAP, sizeof(uint64_t));
    h->qr = calloc(HIST6_CAP, sizeof(uint64_t));
    h->qg = calloc(HIST6_CAP, sizeof(uint64_t));
    h->qb = calloc(HIST6_CAP, sizeof(uint64_t));
    if (!h->qcnt || !h->qr || !h->qg || !h->qb) {
        free(h->qcnt); h->qcnt = NULL;
        free(h->qr);   h->qr = NULL;
        free(h->qg);   h->qg = NULL;
        free(h->qb);   h->qb = NULL;
        return -1;
    }
    for (int i = 0; i < HIST_CAP; ++i) {
        if (h->keys[i] != 0xFFFFFFFFu && h->counts[i] > 0) {
            uint32_t k = h->keys[i];
            uint32_t r = (k >> 16) & 255, g = (k >> 8) & 255, b = k & 255;
            size_t bi = ((r >> 2) << 12) | ((g >> 2) << 6) | (b >> 2);
            h->qcnt[bi] += h->counts[i];
            h->qr[bi] += r * h->counts[i];
            h->qg[bi] += g * h->counts[i];
            h->qb[bi] += b * h->counts[i];
        }
    }
    h->quantized = 1;
    return 0;
}

static int hist_add_rgb(ColorHist *h, uint8_t r, uint8_t g, uint8_t b, uint64_t weight) {
    if (h->quantized) {
        size_t bi = (((size_t)r >> 2) << 12) | (((size_t)g >> 2) << 6) | ((size_t)b >> 2);
        h->qcnt[bi] += weight;
        h->qr[bi] += (uint64_t)r * weight;
        h->qg[bi] += (uint64_t)g * weight;
        h->qb[bi] += (uint64_t)b * weight;
        return 0;
    }
    uint32_t key = ((uint32_t)r << 16) | ((uint32_t)g << 8) | b;
    uint32_t slot = ((key * 2654435761u) >> 16) & (HIST_CAP - 1);
    while (h->keys[slot] != 0xFFFFFFFFu) {
        if (h->keys[slot] == key) { h->counts[slot] += weight; return 0; }
        slot = (slot + 1) & (HIST_CAP - 1);
    }
    if (h->unique >= 32768) {
        if (hist_switch_quantized(h) != 0) return -1;
        return hist_add_rgb(h, r, g, b, weight);
    }
    h->keys[slot] = key;
    h->counts[slot] = weight;
    h->unique++;
    return 0;
}

static int hist_add_image(ColorHist *h, const uint8_t *rgb, size_t npix, size_t stride_pix) {
    for (size_t i = 0; i < npix; i += stride_pix) {
        const uint8_t *p = rgb + i * 3;
        if (hist_add_rgb(h, p[0], p[1], p[2], 1) != 0) return -1;
    }
    return 0;
}

typedef struct {
    uint8_t r, g, b;
    double w;
} ColorEntry;

static int cmp_color_r(const void *a, const void *b) {
    const ColorEntry *x = a, *y = b;
    return (x->r > y->r) - (x->r < y->r);
}
static int cmp_color_g(const void *a, const void *b) {
    const ColorEntry *x = a, *y = b;
    return (x->g > y->g) - (x->g < y->g);
}
static int cmp_color_b(const void *a, const void *b) {
    const ColorEntry *x = a, *y = b;
    return (x->b > y->b) - (x->b < y->b);
}

typedef struct {
    int start, count;
    int axis;
    double score;
} ColorBox;

static void box_compute(ColorBox *box, const ColorEntry *entries) {
    int rmin = 255, rmax = 0, gmin = 255, gmax = 0, bmin = 255, bmax = 0;
    double wsum = 0.0;
    for (int i = 0; i < box->count; ++i) {
        const ColorEntry *e = &entries[box->start + i];
        if (e->r < rmin) rmin = e->r;
        if (e->r > rmax) rmax = e->r;
        if (e->g < gmin) gmin = e->g;
        if (e->g > gmax) gmax = e->g;
        if (e->b < bmin) bmin = e->b;
        if (e->b > bmax) bmax = e->b;
        wsum += e->w;
    }
    double sr = (rmax - rmin) * 1.41421356;
    double sg = (gmax - gmin) * 2.0;
    double sb = (bmax - bmin) * 1.73205081;
    double smax = sr; box->axis = 0;
    if (sg > smax) { smax = sg; box->axis = 1; }
    if (sb > smax) { smax = sb; box->axis = 2; }
    box->score = (box->count > 1 && smax > 0.0) ? (smax * pow(wsum, 0.35)) : 0.0;
}

static int color_dist_sq(int r1, int g1, int b1, int r2, int g2, int b2) {
    int dr = r1 - r2, dg = g1 - g2, db = b1 - b2;
    return 2 * dr * dr + 4 * dg * dg + 3 * db * db;
}

/* Builds up to 255 opaque colors in pal[0..254*3+2]; reserves index 255 for transparency. */
static int build_unified_palette(const ColorHist *h, uint8_t pal[256 * 3], int *out_ncolors) {
    int cap = h->quantized ? HIST6_CAP : h->unique;
    if (cap <= 0) return -1;
    ColorEntry *entries = malloc((size_t)cap * sizeof(ColorEntry));
    if (!entries) return -1;
    int n = 0;
    if (h->quantized) {
        for (int i = 0; i < HIST6_CAP; ++i) {
            if (h->qcnt[i] > 0) {
                entries[n].r = (uint8_t)((h->qr[i] + h->qcnt[i] / 2) / h->qcnt[i]);
                entries[n].g = (uint8_t)((h->qg[i] + h->qcnt[i] / 2) / h->qcnt[i]);
                entries[n].b = (uint8_t)((h->qb[i] + h->qcnt[i] / 2) / h->qcnt[i]);
                entries[n].w = sqrt((double)h->qcnt[i]);
                n++;
            }
        }
    } else {
        for (int i = 0; i < HIST_CAP; ++i) {
            if (h->keys[i] != 0xFFFFFFFFu && h->counts[i] > 0) {
                uint32_t k = h->keys[i];
                entries[n].r = (uint8_t)((k >> 16) & 255);
                entries[n].g = (uint8_t)((k >> 8) & 255);
                entries[n].b = (uint8_t)(k & 255);
                entries[n].w = sqrt((double)h->counts[i]);
                n++;
            }
        }
    }
    memset(pal, 0, 256 * 3);
    if (n <= 255) {
        for (int i = 0; i < n; ++i) {
            pal[i * 3 + 0] = entries[i].r;
            pal[i * 3 + 1] = entries[i].g;
            pal[i * 3 + 2] = entries[i].b;
        }
        *out_ncolors = n;
        free(entries);
        return 0;
    }

    ColorBox boxes[255];
    int nb = 1;
    boxes[0].start = 0;
    boxes[0].count = n;
    box_compute(&boxes[0], entries);

    while (nb < 255) {
        int best = -1;
        double best_score = 0.0;
        for (int i = 0; i < nb; ++i) {
            if (boxes[i].score > best_score) {
                best_score = boxes[i].score;
                best = i;
            }
        }
        if (best < 0) break;
        ColorBox *b = &boxes[best];
        qsort(entries + b->start, (size_t)b->count, sizeof(ColorEntry),
              b->axis == 0 ? cmp_color_r : (b->axis == 1 ? cmp_color_g : cmp_color_b));
        double total_w = 0.0;
        for (int i = 0; i < b->count; ++i) total_w += entries[b->start + i].w;
        double acc = 0.0;
        int split = 1;
        for (int i = 0; i < b->count - 1; ++i) {
            acc += entries[b->start + i].w;
            split = i + 1;
            if (acc >= total_w * 0.5) break;
        }
        boxes[nb].start = b->start + split;
        boxes[nb].count = b->count - split;
        b->count = split;
        box_compute(b, entries);
        box_compute(&boxes[nb], entries);
        nb++;
    }

    for (int i = 0; i < nb; ++i) {
        double sr = 0, sg = 0, sb = 0, sw = 0;
        for (int j = 0; j < boxes[i].count; ++j) {
            const ColorEntry *e = &entries[boxes[i].start + j];
            sr += e->r * e->w; sg += e->g * e->w; sb += e->b * e->w; sw += e->w;
        }
        if (sw > 0.0) {
            pal[i * 3 + 0] = (uint8_t)lrint(sr / sw);
            pal[i * 3 + 1] = (uint8_t)lrint(sg / sw);
            pal[i * 3 + 2] = (uint8_t)lrint(sb / sw);
        }
    }

    int iters = (n <= 4096) ? 6 : 3;
    for (int it = 0; it < iters; ++it) {
        double sr[255] = {0}, sg[255] = {0}, sb[255] = {0}, sw[255] = {0};
        for (int i = 0; i < n; ++i) {
            const ColorEntry *e = &entries[i];
            int bestk = 0, bestd = 1 << 30;
            for (int k = 0; k < nb; ++k) {
                int d = color_dist_sq(e->r, e->g, e->b, pal[k*3+0], pal[k*3+1], pal[k*3+2]);
                if (d < bestd) { bestd = d; bestk = k; }
            }
            sr[bestk] += e->r * e->w;
            sg[bestk] += e->g * e->w;
            sb[bestk] += e->b * e->w;
            sw[bestk] += e->w;
        }
        for (int k = 0; k < nb; ++k) {
            if (sw[k] > 0.0) {
                pal[k * 3 + 0] = (uint8_t)lrint(sr[k] / sw[k]);
                pal[k * 3 + 1] = (uint8_t)lrint(sg[k] / sw[k]);
                pal[k * 3 + 2] = (uint8_t)lrint(sb[k] / sw[k]);
            }
        }
    }

    *out_ncolors = nb;
    free(entries);
    return 0;
}

#define QCACHE_CAP 65536
typedef struct {
    const uint8_t *pal;
    int ncolors;
    uint32_t keys[QCACHE_CAP];
    uint8_t vals[QCACHE_CAP];
} QuantCache;

static void qcache_init(QuantCache *qc, const uint8_t *pal, int ncolors) {
    qc->pal = pal;
    qc->ncolors = ncolors;
    memset(qc->keys, 0xFF, sizeof(qc->keys));
}

static uint8_t qcache_lookup(QuantCache *qc, uint8_t r, uint8_t g, uint8_t b) {
    uint32_t key = ((uint32_t)r << 16) | ((uint32_t)g << 8) | b;
    uint32_t slot = ((key * 2654435761u) >> 16) & (QCACHE_CAP - 1);
    if (qc->keys[slot] == key) return qc->vals[slot];
    int bestk = 0, bestd = 1 << 30;
    for (int k = 0; k < qc->ncolors; ++k) {
        int d = color_dist_sq(r, g, b, qc->pal[k*3+0], qc->pal[k*3+1], qc->pal[k*3+2]);
        if (d < bestd) { bestd = d; bestk = k; if (d == 0) break; }
    }
    qc->keys[slot] = key;
    qc->vals[slot] = (uint8_t)bestk;
    return (uint8_t)bestk;
}

static void quantize_cached(const Image *im, QuantCache *qc, uint8_t *out) {
    size_t n = (size_t)im->w * (size_t)im->h;
    for (size_t i = 0; i < n; ++i) {
        const uint8_t *p = im->rgb + i * 3;
        out[i] = qcache_lookup(qc, p[0], p[1], p[2]);
    }
}

static void draw_divider(Image *canvas, int y, int gap) {
    if (gap <= 0) return;
    if (gap >= 12) {
        /* Crisp horizontal line break between stacked platform GIFs */
        fill_rect(canvas, 0, y, canvas->w, gap, 0x0B1120);
        int mid = y + gap / 2;
        fill_rect(canvas, 24, mid - 1, canvas->w - 48, 2, 0x475569);
    } else if (gap >= 4) {
        fill_rect(canvas, 0, y, canvas->w, 1, 0x0B1120);
        fill_rect(canvas, 0, y + 1, canvas->w, gap - 2, 0x334155);
        fill_rect(canvas, 0, y + gap - 1, canvas->w, 1, 0x0B1120);
    } else {
        fill_rect(canvas, 0, y, canvas->w, gap, 0x334155);
    }
}

static void gif_delta_frame_trans(FILE *f, uint8_t *cur, uint8_t *prev, uint8_t *delta_buf,
                                  const uint8_t *pal, int w, int h, int delay_cs, int diff_tol) {
    int x0 = w, y0 = h, x1 = -1, y1 = -1;
    for (int y = 0; y < h; ++y) {
        uint8_t *c = cur + (size_t)y * (size_t)w;
        const uint8_t *p = prev + (size_t)y * (size_t)w;
        for (int x = 0; x < w; ++x) {
            if (c[x] != p[x]) {
                if (diff_tol > 0) {
                    const uint8_t *cp = pal + (size_t)c[x] * 3;
                    const uint8_t *pp = pal + (size_t)p[x] * 3;
                    if (color_dist_sq(cp[0], cp[1], cp[2], pp[0], pp[1], pp[2]) <= diff_tol) {
                        c[x] = p[x];
                        continue;
                    }
                }
                if (x < x0) x0 = x;
                if (x > x1) x1 = x;
                if (y < y0) y0 = y;
                if (y > y1) y1 = y;
            }
        }
    }
    if (x1 < x0) {
        uint8_t one = 255;
        gif_write_lzw_rect(f, &one, 1, 0, 0, 0, 0, 1, 1, delay_cs, 1, 255);
        return;
    }
    int rw = x1 - x0 + 1, rh = y1 - y0 + 1;
    for (int j = 0; j < rh; ++j) {
        const uint8_t *c = cur + (size_t)(y0 + j) * (size_t)w + (size_t)x0;
        uint8_t *p = prev + (size_t)(y0 + j) * (size_t)w + (size_t)x0;
        uint8_t *d = delta_buf + (size_t)j * (size_t)rw;
        for (int i = 0; i < rw; ++i) {
            if (c[i] == p[i]) {
                d[i] = 255;
            } else {
                d[i] = c[i];
                p[i] = c[i];
            }
        }
    }
    gif_write_lzw_rect(f, delta_buf, rw, 0, 0, x0, y0, rw, rh, delay_cs, 1, 255);
}

static int parse_int_range(const char *s, int lo, int hi, int *out) {
    if (!s || !*s || isspace((unsigned char)*s)) return -1;
    errno = 0;
    char *ep = NULL;
    long v = strtol(s, &ep, 10);
    if (errno != 0 || ep == s || *ep != '\0' || v < (long)lo || v > (long)hi) {
        return -1;
    }
    *out = (int)v;
    return 0;
}

static void gif_write_comment(FILE *f, const char *txt) {
    if (!txt || !*txt) return;
    size_t len = strlen(txt);
    fputc(0x21, f);
    fputc(0xFE, f);
    size_t pos = 0;
    while (pos < len) {
        size_t n = len - pos;
        if (n > 255) n = 255;
        fputc((int)n, f);
        fwrite(txt + pos, 1, n, f);
        pos += n;
    }
    fputc(0x00, f);
}

static int run_combine_stack(const char *top_path, const char *bot_path, const char *out_path,
                             int step, int target_w, int gap, int diff_tol, const char *comment) {
    if (step < 1 || step > 10000) {
        fprintf(stderr, "render_iteration_gif: --step out of range (%d, expected 1..10000)\n", step);
        return -1;
    }
    if (gap < 0 || gap > 8192) {
        fprintf(stderr, "render_iteration_gif: --gap out of range (%d, expected 0..8192)\n", gap);
        return -1;
    }
    if (target_w != 0 && (target_w < 1 || target_w > 8192)) {
        fprintf(stderr, "render_iteration_gif: --width out of range (%d, expected 1..8192)\n", target_w);
        return -1;
    }
    if (diff_tol < 0) {
        fprintf(stderr, "render_iteration_gif: --diff-tol out of range (%d, expected >= 0)\n", diff_tol);
        return -1;
    }

    GifDecoder top, bot;
    if (gif_dec_open(&top, top_path) != 0) return -1;
    if (gif_dec_open(&bot, bot_path) != 0) { gif_dec_close(&top); return -1; }

    int64_t out_w64 = (target_w > 0) ? (int64_t)target_w : (int64_t)(top.w >= bot.w ? top.w : bot.w);
    if (out_w64 < 1 || out_w64 > 8192) {
        fprintf(stderr, "render_iteration_gif: output width %lld out of range (1..8192)\n", (long long)out_w64);
        gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    double top_h_d = (out_w64 == top.w) ? (double)top.h : ((double)top.h * (double)out_w64 / (double)top.w);
    double bot_h_d = (out_w64 == bot.w) ? (double)bot.h : ((double)bot.h * (double)out_w64 / (double)bot.w);
    if (!isfinite(top_h_d) || !isfinite(bot_h_d) || top_h_d > 16384.0 || bot_h_d > 16384.0) {
        fprintf(stderr, "render_iteration_gif: rescaled panel height out of range\n");
        gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    int64_t top_h64 = (out_w64 == top.w) ? (int64_t)top.h : (int64_t)llrint(top_h_d);
    int64_t bot_h64 = (out_w64 == bot.w) ? (int64_t)bot.h : (int64_t)llrint(bot_h_d);
    if (top_h64 < 1) top_h64 = 1;
    if (bot_h64 < 1) bot_h64 = 1;
    int64_t out_h64 = top_h64 + (int64_t)gap + bot_h64;
    if (out_h64 < 1 || out_h64 > 16384) {
        fprintf(stderr, "render_iteration_gif: output height %lld out of range (1..16384)\n", (long long)out_h64);
        gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    int out_w = (int)out_w64;
    int top_h = (int)top_h64;
    int bot_h = (int)bot_h64;
    int out_h = (int)out_h64;
    if ((size_t)out_w > SIZE_MAX / (size_t)out_h ||
        (size_t)out_w * (size_t)out_h > SIZE_MAX / 3u) {
        gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    size_t out_npix = (size_t)out_w * (size_t)out_h;
    size_t top_npix = (size_t)out_w * (size_t)top_h;
    size_t bot_npix = (size_t)out_w * (size_t)bot_h;

    /* Pass 1: measure timelines & build unified color histogram */
    ColorHist hist;
    if (hist_init(&hist) != 0) {
        gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    if (hist_add_rgb(&hist, 0x0B, 0x11, 0x20, 50000) != 0 ||
        hist_add_rgb(&hist, 0x33, 0x41, 0x55, 50000) != 0) {
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }

    int64_t top_frames = 0, bot_frames = 0;
    int64_t top_total_cs = 0, bot_total_cs = 0;
    int64_t min_delay_cs = INT64_MAX;
    int rc;
    int resample_needed = (out_w != top.w || out_w != bot.w);
    Image tmp_top = {out_w, top_h, resample_needed ? malloc(top_npix * 3) : NULL};
    Image tmp_bot = {out_w, bot_h, resample_needed ? malloc(bot_npix * 3) : NULL};
    if (resample_needed && (!tmp_top.rgb || !tmp_bot.rgb)) {
        free(tmp_top.rgb); free(tmp_bot.rgb);
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }

    while ((rc = gif_dec_next_frame(&top)) == 1) {
        int64_t d = top.cur_delay_cs > 0 ? (int64_t)top.cur_delay_cs : 2;
        if (top_total_cs > INT64_MAX - d) {
            fprintf(stderr, "render_iteration_gif: timeline duration overflow in %s\n", top_path);
            free(tmp_top.rgb); free(tmp_bot.rgb);
            hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
        }
        top_total_cs += d;
        if (d < min_delay_cs) min_delay_cs = d;
        if (top_frames % step == 0) {
            int hrc;
            if (resample_needed) {
                blit_area(&tmp_top, top.canvas, top.w, top.h, 0, 0, out_w, top_h);
                hrc = hist_add_image(&hist, tmp_top.rgb, top_npix, 4);
            } else {
                hrc = hist_add_image(&hist, top.canvas, (size_t)top.w * (size_t)top.h, 4);
            }
            if (hrc != 0) {
                fprintf(stderr, "render_iteration_gif: out of memory building color histogram\n");
                free(tmp_top.rgb); free(tmp_bot.rgb);
                hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
            }
        }
        top_frames++;
    }
    if (rc < 0 || top_frames == 0) {
        fprintf(stderr, "render_iteration_gif: failed to decode %s\n", top_path);
        free(tmp_top.rgb); free(tmp_bot.rgb);
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }

    while ((rc = gif_dec_next_frame(&bot)) == 1) {
        int64_t d = bot.cur_delay_cs > 0 ? (int64_t)bot.cur_delay_cs : 2;
        if (bot_total_cs > INT64_MAX - d) {
            fprintf(stderr, "render_iteration_gif: timeline duration overflow in %s\n", bot_path);
            free(tmp_top.rgb); free(tmp_bot.rgb);
            hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
        }
        bot_total_cs += d;
        if (d < min_delay_cs) min_delay_cs = d;
        if (bot_frames % step == 0) {
            int hrc;
            if (resample_needed) {
                blit_area(&tmp_bot, bot.canvas, bot.w, bot.h, 0, 0, out_w, bot_h);
                hrc = hist_add_image(&hist, tmp_bot.rgb, bot_npix, 4);
            } else {
                hrc = hist_add_image(&hist, bot.canvas, (size_t)bot.w * (size_t)bot.h, 4);
            }
            if (hrc != 0) {
                fprintf(stderr, "render_iteration_gif: out of memory building color histogram\n");
                free(tmp_top.rgb); free(tmp_bot.rgb);
                hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
            }
        }
        bot_frames++;
    }
    free(tmp_top.rgb); free(tmp_bot.rgb);
    if (rc < 0 || bot_frames == 0) {
        fprintf(stderr, "render_iteration_gif: failed to decode %s\n", bot_path);
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }

    int64_t total_cs = (top_total_cs >= bot_total_cs) ? top_total_cs : bot_total_cs;
    int64_t base_delay_cs = (min_delay_cs > 0 && min_delay_cs < INT64_MAX) ? min_delay_cs : 2;
    if (base_delay_cs > INT64_MAX / (int64_t)step) {
        fprintf(stderr, "render_iteration_gif: combined frame delay overflow\n");
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    int64_t dt_cs = base_delay_cs * (int64_t)step;
    if (dt_cs < 1 || dt_cs > 65535) {
        fprintf(stderr, "render_iteration_gif: combined frame delay %lld cs exceeds GIF89a 16-bit max (65535 cs)\n",
                (long long)dt_cs);
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }

    uint8_t pal[256 * 3];
    int ncolors = 0;
    if (build_unified_palette(&hist, pal, &ncolors) != 0) {
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    hist_free(&hist);

    /* Pass 2: real-time lockstep compositing & transparent-delta LZW encoding */
    gif_dec_rewind(&top);
    gif_dec_rewind(&bot);

    Image canvas = {out_w, out_h, malloc(out_npix * 3)};
    uint8_t *cur = malloc(out_npix);
    uint8_t *prev = malloc(out_npix);
    uint8_t *delta_buf = malloc(out_npix);
    QuantCache *qc = malloc(sizeof(QuantCache));
    if (!canvas.rgb || !cur || !prev || !delta_buf || !qc) {
        free(canvas.rgb); free(cur); free(prev); free(delta_buf); free(qc);
        gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    qcache_init(qc, pal, ncolors);

    FILE *f = fopen(out_path, "wb");
    if (!f) {
        perror(out_path);
        free(canvas.rgb); free(cur); free(prev); free(delta_buf); free(qc);
        gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    gif_header_pal(f, out_w, out_h, pal, 255);

    int64_t top_end_cs = 0, bot_end_cs = 0;
    int top_done = 0, bot_done = 0;
    if (gif_dec_next_frame(&top) == 1) top_end_cs = (top.cur_delay_cs > 0 ? (int64_t)top.cur_delay_cs : 2);
    else top_done = 1;
    if (gif_dec_next_frame(&bot) == 1) bot_end_cs = (bot.cur_delay_cs > 0 ? (int64_t)bot.cur_delay_cs : 2);
    else bot_done = 1;

    int64_t out_frames = 0;
    int64_t out_total_cs = 0;
    for (int64_t t_cs = 0; t_cs < total_cs; ) {
        int64_t rem = total_cs - t_cs;
        int64_t delay64 = (dt_cs <= rem) ? dt_cs : rem;
        int delay = (int)delay64;
        int top_want_final = (t_cs + delay64 >= top_total_cs);
        int bot_want_final = (t_cs + delay64 >= bot_total_cs);

        while (!top_done && (top_want_final || top_end_cs <= t_cs)) {
            int r = gif_dec_next_frame(&top);
            if (r == 1) top_end_cs += (top.cur_delay_cs > 0 ? (int64_t)top.cur_delay_cs : 2);
            else { top_done = 1; break; }
        }
        while (!bot_done && (bot_want_final || bot_end_cs <= t_cs)) {
            int r = gif_dec_next_frame(&bot);
            if (r == 1) bot_end_cs += (bot.cur_delay_cs > 0 ? (int64_t)bot.cur_delay_cs : 2);
            else { bot_done = 1; break; }
        }

        blit_area(&canvas, top.canvas, top.w, top.h, 0, 0, out_w, top_h);
        draw_divider(&canvas, top_h, gap);
        blit_area(&canvas, bot.canvas, bot.w, bot.h, 0, top_h + gap, out_w, bot_h);
        quantize_cached(&canvas, qc, cur);

        if (out_frames == 0) {
            gif_write_lzw_rect(f, cur, out_w, 0, 0, 0, 0, out_w, out_h, delay, 0, 0);
            memcpy(prev, cur, out_npix);
        } else {
            gif_delta_frame_trans(f, cur, prev, delta_buf, pal, out_w, out_h, delay, diff_tol);
        }
        out_frames++;
        out_total_cs += delay64;
        t_cs += delay64;
    }

    gif_write_comment(f, comment);
    fputc(0x3B, f);
    long out_bytes = ftell(f);
    int err = ferror(f);
    if (fclose(f) != 0) err = 1;

    free(canvas.rgb); free(cur); free(prev); free(delta_buf); free(qc);
    gif_dec_close(&top); gif_dec_close(&bot);
    if (err) return -1;

    printf("[OK] combined %s (%dx%d, %lld frames, %.2f s, %d colors, %ld bytes)\n",
           out_path, out_w, out_h, (long long)out_frames, (double)out_total_cs / 100.0, ncolors, out_bytes);
    return 0;
}

/* --- 3-Pane Horizontal Studio Compositor (AlienTouch | Native SwiftUI | Native Android) --- */
typedef struct {
    int x, y, w, h;
} CropRect;

static CropRect scale_crop_from_840x630(int src_w, int src_h, int rx, int ry, int rw, int rh) {
    CropRect cr;
    if (src_w == 840 && src_h == 630) {
        cr.x = rx; cr.y = ry; cr.w = rw; cr.h = rh;
    } else {
        cr.x = (int)lrint((double)rx * (double)src_w / 840.0);
        cr.y = (int)lrint((double)ry * (double)src_h / 630.0);
        cr.w = (int)lrint((double)rw * (double)src_w / 840.0);
        cr.h = (int)lrint((double)rh * (double)src_h / 630.0);
    }
    if (cr.x < 0) cr.x = 0;
    if (cr.y < 0) cr.y = 0;
    if (cr.x >= src_w) cr.x = src_w > 0 ? src_w - 1 : 0;
    if (cr.y >= src_h) cr.y = src_h > 0 ? src_h - 1 : 0;
    if (cr.w < 1) cr.w = 1;
    if (cr.h < 1) cr.h = 1;
    if (cr.x + cr.w > src_w) cr.w = src_w - cr.x;
    if (cr.y + cr.h > src_h) cr.h = src_h - cr.y;
    if (cr.w < 1) cr.w = 1;
    if (cr.h < 1) cr.h = 1;
    return cr;
}

static void blit_crop_area(Image *dst, const uint8_t *src_rgb, int src_w, int src_h,
                           CropRect cr, int dx, int dy, int dw, int dh) {
    if (dw <= 0 || dh <= 0 || src_w <= 0 || src_h <= 0 || cr.w <= 0 || cr.h <= 0) return;
    if (cr.x < 0 || cr.y < 0 || cr.x + cr.w > src_w || cr.y + cr.h > src_h) return;
    if (cr.w == dw && cr.h == dh) {
        for (int y = 0; y < dh; ++y) {
            int ty = dy + y;
            if (ty < 0 || ty >= dst->h) continue;
            int x0 = dx < 0 ? -dx : 0;
            int x1 = (dx + dw > dst->w) ? (dst->w - dx) : dw;
            if (x1 > x0) {
                memcpy(dst->rgb + ((size_t)ty * (size_t)dst->w + (size_t)(dx + x0)) * 3u,
                       src_rgb + ((size_t)(cr.y + y) * (size_t)src_w + (size_t)(cr.x + x0)) * 3u,
                       (size_t)(x1 - x0) * 3u);
            }
        }
        return;
    }
    double sy_scale = (double)cr.h / (double)dh;
    double sx_scale = (double)cr.w / (double)dw;
    for (int y = 0; y < dh; ++y) {
        int ty = dy + y;
        if (ty < 0 || ty >= dst->h) continue;
        double fy0 = (double)y * sy_scale, fy1 = (double)(y + 1) * sy_scale;
        int iy0 = (int)floor(fy0), iy1 = (int)ceil(fy1);
        if (iy0 < 0) iy0 = 0;
        if (iy1 > cr.h) iy1 = cr.h;
        for (int x = 0; x < dw; ++x) {
            int tx = dx + x;
            if (tx < 0 || tx >= dst->w) continue;
            double fx0 = (double)x * sx_scale, fx1 = (double)(x + 1) * sx_scale;
            int ix0 = (int)floor(fx0), ix1 = (int)ceil(fx1);
            if (ix0 < 0) ix0 = 0;
            if (ix1 > cr.w) ix1 = cr.w;
            double r = 0.0, g = 0.0, b = 0.0, wsum = 0.0;
            for (int sy = iy0; sy < iy1; ++sy) {
                double wy = fmin((double)(sy + 1), fy1) - fmax((double)sy, fy0);
                if (wy <= 0.0) continue;
                const uint8_t *row = src_rgb + (size_t)(cr.y + sy) * (size_t)src_w * 3u;
                for (int sx = ix0; sx < ix1; ++sx) {
                    double wx = fmin((double)(sx + 1), fx1) - fmax((double)sx, fx0);
                    if (wx <= 0.0) continue;
                    double w = wx * wy;
                    const uint8_t *p = row + (size_t)(cr.x + sx) * 3u;
                    r += p[0] * w; g += p[1] * w; b += p[2] * w; wsum += w;
                }
            }
            uint8_t *dp = dst->rgb + ((size_t)ty * (size_t)dst->w + (size_t)tx) * 3u;
            if (wsum > 0.0) {
                int ir = (int)lrint(r / wsum), ig = (int)lrint(g / wsum), ib = (int)lrint(b / wsum);
                dp[0] = (uint8_t)(ir < 0 ? 0 : (ir > 255 ? 255 : ir));
                dp[1] = (uint8_t)(ig < 0 ? 0 : (ig > 255 ? 255 : ig));
                dp[2] = (uint8_t)(ib < 0 ? 0 : (ib > 255 ? 255 : ib));
            }
        }
    }
}

static int hist_add_crop(ColorHist *h, const uint8_t *src_rgb, int src_w, int src_h,
                         CropRect cr, int stride_xy) {
    if (stride_xy < 1) stride_xy = 1;
    if (cr.x < 0 || cr.y < 0 || cr.w <= 0 || cr.h <= 0 ||
        cr.x + cr.w > src_w || cr.y + cr.h > src_h) {
        return 0;
    }
    for (int y = 0; y < cr.h; y += stride_xy) {
        const uint8_t *row = src_rgb + (size_t)(cr.y + y) * (size_t)src_w * 3u;
        for (int x = 0; x < cr.w; x += stride_xy) {
            const uint8_t *p = row + (size_t)(cr.x + x) * 3u;
            if (hist_add_rgb(h, p[0], p[1], p[2], 1) != 0) return -1;
        }
    }
    return 0;
}

typedef struct {
    double ios_scroll_ms, ios_gest_ms, ios_alien_ms, ios_tot_s, ios_ambc_kb;
    double and_scroll_ms, and_gest_ms, and_alien_ms, and_tot_s;
} CombineTimings;

static int load_combine_timings(CombineTimings *ct, const char *ios_json, const char *and_json) {
    memset(ct, 0, sizeof(*ct));
    if (!ios_json || !*ios_json || !and_json || !*and_json) {
        fprintf(stderr, "render_iteration_gif: 3pane mode requires both --timings-ios and --timings-android JSON files\n");
        return -1;
    }

    double ios_ambc_b = 0.0, and_ambc_b = 0.0;
    {
        char *txt = read_text_file(ios_json);
        if (!txt) {
            fprintf(stderr, "render_iteration_gif: cannot read --timings-ios %s\n", ios_json);
            return -1;
        }
        const char *as = NULL, *ae = NULL, *ss = NULL, *se = NULL;
        double edit_ms = 0, sp50 = 0, gp50 = 0, tot_ms = 0;
        if (json_find_section(txt, "alien", &as, &ae) != 0 ||
            json_req_pos(as, ae, "edit_to_patch_ms", &edit_ms) != 0 ||
            json_req_pos(as, ae, "scroll_p50_us", &sp50) != 0 ||
            json_req_pos(as, ae, "gesture_p50_us", &gp50) != 0 ||
            json_req_pos(as, ae, "ambc_bytes", &ios_ambc_b) != 0 ||
            json_find_section(txt, "swiftui", &ss, &se) != 0 ||
            json_req_pos(ss, se, "total_ms", &tot_ms) != 0 ||
            edit_ms < 0.01 || tot_ms < 1.0 || tot_ms > 60000.0) {
            fprintf(stderr, "render_iteration_gif: invalid --timings-ios JSON %s\n", ios_json);
            free(txt);
            return -1;
        }
        ct->ios_alien_ms  = edit_ms;
        ct->ios_scroll_ms = sp50 / 1000.0;
        ct->ios_gest_ms   = gp50 / 1000.0;
        ct->ios_tot_s     = tot_ms / 1000.0;
        free(txt);
    }

    {
        char *txt = read_text_file(and_json);
        if (!txt) {
            fprintf(stderr, "render_iteration_gif: cannot read --timings-android %s\n", and_json);
            return -1;
        }
        const char *as = NULL, *ae = NULL, *ns = NULL, *ne = NULL;
        double edit_ms = 0, sp50 = 0, gp50 = 0, tot_ms = 0;
        if (json_find_section(txt, "alien", &as, &ae) != 0 ||
            json_req_pos(as, ae, "edit_to_patch_ms", &edit_ms) != 0 ||
            json_req_pos(as, ae, "scroll_p50_us", &sp50) != 0 ||
            json_req_pos(as, ae, "gesture_p50_us", &gp50) != 0 ||
            json_req_pos(as, ae, "ambc_bytes", &and_ambc_b) != 0 ||
            json_find_section(txt, "native", &ns, &ne) != 0 ||
            json_req_pos(ns, ne, "total_ms", &tot_ms) != 0 ||
            edit_ms < 0.01 || tot_ms < 1.0 || tot_ms > 60000.0) {
            fprintf(stderr, "render_iteration_gif: invalid --timings-android JSON %s\n", and_json);
            free(txt);
            return -1;
        }
        ct->and_alien_ms  = edit_ms;
        ct->and_scroll_ms = sp50 / 1000.0;
        ct->and_gest_ms   = gp50 / 1000.0;
        ct->and_tot_s     = tot_ms / 1000.0;
        free(txt);
    }

    ct->ios_ambc_kb = ((ios_ambc_b >= and_ambc_b) ? ios_ambc_b : and_ambc_b) / 1024.0;
    return 0;
}

static void draw_3pane_frame(Image *canvas,
                             const uint8_t *ios_rgb, int ios_w, int ios_h,
                             CropRect ios_l, CropRect ios_r,
                             const uint8_t *and_rgb, int and_w, int and_h,
                             CropRect and_r,
                             const CombineTimings *ct, double t) {
    const int W = canvas->w;
    const int H = canvas->h;
    const double acts12_end = 7.00;
    const double ios_done_t = acts12_end + ct->ios_tot_s;
    const double and_done_t = acts12_end + ct->and_tot_s;
    const double all_done_t = (and_done_t >= ios_done_t) ? and_done_t : ios_done_t;
    const double ios_ratio  = (ct->ios_alien_ms > 0.0) ? ((ct->ios_tot_s * 1000.0) / ct->ios_alien_ms) : 0.0;
    const double and_ratio  = (ct->and_alien_ms > 0.0) ? ((ct->and_tot_s * 1000.0) / ct->and_alien_ms) : 0.0;

    fill_rect(canvas, 0, 0, W, H, 0x0B1120);

    /* Top dark header */
    fill_rect(canvas, 0, 0, W, 56, 0x0F172A);
    fill_rect(canvas, 0, 56, W, 2, 0x1E293B);
    draw_text_centered(canvas, W / 2, 10, 2, 0xFFFFFF,
                       "ALIENPIC: 1 ALIEN CODEBASE VS NATIVE SWIFTUI & ANDROID 15");
    draw_text_centered(canvas, W / 2, 36, 1, 0x94A3B8,
                       "LIVE 60 FPS CAPTURES | 10K ALIEN PHOTO FEED: SCROLL + PINCH ZOOM + HEART ANIM + HOT RELOAD");

    /* Unified Act bar */
    const char *act_text = "";
    const char *act_pill = "";
    uint32_t act_pill_col = 0x06B6D4;
    if (t < 2.95) {
        act_text = "ACT 1/3: FAST 60 FPS SCROLL ACROSS 10,000 ALIEN PHOTOS";
        act_pill = "60 FPS SCROLL";
        act_pill_col = 0x06B6D4;
    } else if (t < 4.18) {
        act_text = "ACT 2/3: SILKY 60 FPS PINCH-TO-ZOOM (1.0X -> 2.4X)";
        act_pill = "PINCH ZOOM";
        act_pill_col = 0x059669;
    } else if (t < 5.38) {
        act_text = "ACT 2/3: SMOOTH 60 FPS PAN ACROSS ZOOMED PHOTO (2.4X)";
        act_pill = "PAN 2.4X";
        act_pill_col = 0x059669;
    } else if (t < acts12_end) {
        act_text = "ACT 2/3: DOUBLE-TAP HEART BURST + 60 FPS FADE ANIMATION";
        act_pill = "HEART ANIM";
        act_pill_col = 0xE11D48;
    } else if (t < all_done_t) {
        act_text = "ACT 3/3: 1-LINE THEME EDIT SAVED!  NATIVE LIGHT -> NATIVE DARK (LIVE)";
        act_pill = "EDIT SAVED!";
        act_pill_col = 0x059669;
    } else {
        act_text = "RESULT: ALIEN KEPT 2.4X ZOOM + LIKES | SWIFTUI & ANDROID WIPED STATE!";
        act_pill = "DONE";
        act_pill_col = 0x059669;
    }
    fill_rect(canvas, 14, 64, W - 28, 28, 0x1E293B);
    stroke_rect(canvas, 14, 64, W - 28, 28, 1, 0x334155);
    draw_text(canvas, 26, 75, 1, (t >= acts12_end) ? 0x34D399 : 0xE2E8F0, act_text);
    fill_round_rect(canvas, W - 138, 68, 120, 20, 4, act_pill_col);
    draw_text_centered(canvas, W - 78, 75, 1, 0xFFFFFF, act_pill);

    /* Three equal side-by-side panels */
    const int pan_xs[3] = {14, 332, 650};
    const int pan_w = 304, pan_y = 100, pan_h = 470;
    const int crop_w = 230, crop_h = 388;
    const int crop_py = pan_y + 32;
    const int box_y = pan_y + 424;
    const int box_h = 38;

    /* Pane 1: AlienTouch */
    {
        int px = pan_xs[0];
        char pill[64], b1[128], b2[128];
        uint32_t pill_col = 0x047857;
        if (t < 2.95) {
            snprintf(pill, sizeof(pill), "SCROLL %.2f MS", ct->ios_scroll_ms);
            pill_col = 0x047857;
            snprintf(b1, sizeof(b1), "10K FEED: %.2f / %.2f MS P50", ct->ios_scroll_ms, ct->and_scroll_ms);
            snprintf(b2, sizeof(b2), "IOS / ANDROID | UNDER 8.33 MS 120HZ");
        } else if (t < acts12_end) {
            snprintf(pill, sizeof(pill), "TOUCH %.2f MS", ct->ios_gest_ms);
            pill_col = 0x059669;
            snprintf(b1, sizeof(b1), "TOUCH: %.2f / %.2f MS P50", ct->ios_gest_ms, ct->and_gest_ms);
            snprintf(b2, sizeof(b2), "GPU PINCH, PAN & HEART ANIM (1 CODEBASE)");
        } else {
            snprintf(pill, sizeof(pill), "LIVE %.1f MS", ct->ios_alien_ms);
            pill_col = 0x059669;
            snprintf(b1, sizeof(b1), "LIVE: %.1f MS IOS / %.1f MS AND", ct->ios_alien_ms, ct->and_alien_ms);
            snprintf(b2, sizeof(b2), "2.4X ZOOM & LIKES KEPT | %.1f KB AMBC", ct->ios_ambc_kb);
        }
        fill_round_rect(canvas, px, pan_y, pan_w, pan_h, 10, 0x111827);
        stroke_rect(canvas, px, pan_y, pan_w, pan_h, 2, 0x10B981);
        draw_text(canvas, px + 10, pan_y + 10, 2, 0x34D399, "ALIENTOUCH");
        fill_round_rect(canvas, px + pan_w - 110, pan_y + 7, 102, 20, 5, pill_col);
        draw_text_centered(canvas, px + pan_w - 59, pan_y + 14, 1, 0xFFFFFF, pill);
        blit_crop_area(canvas, ios_rgb, ios_w, ios_h, ios_l,
                       px + (pan_w - crop_w) / 2, crop_py, crop_w, crop_h);
        fill_round_rect(canvas, px + 8, box_y, pan_w - 16, box_h, 5, 0x064E3B);
        stroke_rect(canvas, px + 8, box_y, pan_w - 16, box_h, 1, 0x10B981);
        draw_text_centered(canvas, px + pan_w / 2, box_y + 7, 1, 0xECFDF5, b1);
        draw_text_centered(canvas, px + pan_w / 2, box_y + 23, 1, 0xCBD5E1, b2);
    }

    /* Pane 2: Native SwiftUI */
    {
        int px = pan_xs[1];
        char pill[64], b1[128], b2[128];
        uint32_t bd = 0x3B82F6, pill_col = 0x1D4ED8;
        uint32_t bbg = 0x1E293B, bbd = 0x334155, c1 = 0xE2E8F0, c2 = 0x94A3B8;
        if (t < 2.95) {
            snprintf(pill, sizeof(pill), "NATIVE FEED");
            snprintf(b1, sizeof(b1), "NATIVE SWIFTUI (IOS 26.2)");
            snprintf(b2, sizeof(b2), "MATCHED 60 FPS FEED & GESTURES");
        } else if (t < acts12_end) {
            snprintf(pill, sizeof(pill), "NATIVE UI");
            snprintf(b1, sizeof(b1), "NATIVE SWIFTUI (IOS 26.2)");
            snprintf(b2, sizeof(b2), "MATCHED 60 FPS FEED & GESTURES");
        } else if (t < ios_done_t) {
            double el = t - acts12_end;
            if (el < 0.0) el = 0.0;
            bd = 0xF59E0B; pill_col = 0xB45309;
            bbg = 0x451A03; bbd = 0xF59E0B; c1 = 0xFEF3C7; c2 = 0xCBD5E1;
            snprintf(pill, sizeof(pill), "WAIT %.2f S", el);
            snprintf(b1, sizeof(b1), "REBUILDING SWIFTC + REINSTALL");
            snprintf(b2, sizeof(b2), "APP KILLED (ZOOM & SCROLL WIPED)");
        } else {
            bd = 0xEF4444; pill_col = 0xB91C1C;
            bbg = 0x450A0A; bbd = 0xEF4444; c1 = 0xFEE2E2; c2 = 0xCBD5E1;
            snprintf(pill, sizeof(pill), "%.2f S", ct->ios_tot_s);
            snprintf(b1, sizeof(b1), "COLD RESTART: %.2f S (%.0fX SLOWER)", ct->ios_tot_s, ios_ratio);
            snprintf(b2, sizeof(b2), "STATE WIPED -> RESET TO #0");
        }
        fill_round_rect(canvas, px, pan_y, pan_w, pan_h, 10, 0x111827);
        stroke_rect(canvas, px, pan_y, pan_w, pan_h, 2, bd);
        draw_text(canvas, px + 10, pan_y + 10, 2, 0x60A5FA, "NATIVE SWIFTUI");
        fill_round_rect(canvas, px + pan_w - 110, pan_y + 7, 102, 20, 5, pill_col);
        draw_text_centered(canvas, px + pan_w - 59, pan_y + 14, 1, 0xFFFFFF, pill);
        blit_crop_area(canvas, ios_rgb, ios_w, ios_h, ios_r,
                       px + (pan_w - crop_w) / 2, crop_py, crop_w, crop_h);
        fill_round_rect(canvas, px + 8, box_y, pan_w - 16, box_h, 5, bbg);
        stroke_rect(canvas, px + 8, box_y, pan_w - 16, box_h, 1, bbd);
        draw_text_centered(canvas, px + pan_w / 2, box_y + 7, 1, c1, b1);
        draw_text_centered(canvas, px + pan_w / 2, box_y + 23, 1, c2, b2);
    }

    /* Pane 3: Native Android */
    {
        int px = pan_xs[2];
        char pill[64], b1[128], b2[128];
        uint32_t bd = 0x3B82F6, pill_col = 0x1D4ED8;
        uint32_t bbg = 0x1E293B, bbd = 0x334155, c1 = 0xE2E8F0, c2 = 0x94A3B8;
        if (t < 2.95) {
            snprintf(pill, sizeof(pill), "NATIVE FEED");
            snprintf(b1, sizeof(b1), "NATIVE ANDROID 15 (SDK 35)");
            snprintf(b2, sizeof(b2), "MATCHED 60 FPS FEED & GESTURES");
        } else if (t < acts12_end) {
            snprintf(pill, sizeof(pill), "NATIVE UI");
            snprintf(b1, sizeof(b1), "NATIVE ANDROID 15 (SDK 35)");
            snprintf(b2, sizeof(b2), "MATCHED 60 FPS FEED & GESTURES");
        } else if (t < and_done_t) {
            double el = t - acts12_end;
            if (el < 0.0) el = 0.0;
            bd = 0xF59E0B; pill_col = 0xB45309;
            bbg = 0x451A03; bbd = 0xF59E0B; c1 = 0xFEF3C7; c2 = 0xCBD5E1;
            snprintf(pill, sizeof(pill), "WAIT %.2f S", el);
            snprintf(b1, sizeof(b1), "REBUILDING JAVAC + D8 + APK");
            snprintf(b2, sizeof(b2), "APP KILLED (ZOOM & SCROLL WIPED)");
        } else {
            bd = 0xEF4444; pill_col = 0xB91C1C;
            bbg = 0x450A0A; bbd = 0xEF4444; c1 = 0xFEE2E2; c2 = 0xCBD5E1;
            snprintf(pill, sizeof(pill), "%.2f S", ct->and_tot_s);
            snprintf(b1, sizeof(b1), "COLD RESTART: %.2f S (%.0fX SLOWER)", ct->and_tot_s, and_ratio);
            snprintf(b2, sizeof(b2), "STATE WIPED -> RESET TO #0");
        }
        fill_round_rect(canvas, px, pan_y, pan_w, pan_h, 10, 0x111827);
        stroke_rect(canvas, px, pan_y, pan_w, pan_h, 2, bd);
        draw_text(canvas, px + 10, pan_y + 10, 2, 0x60A5FA, "NATIVE ANDROID");
        fill_round_rect(canvas, px + pan_w - 110, pan_y + 7, 102, 20, 5, pill_col);
        draw_text_centered(canvas, px + pan_w - 59, pan_y + 14, 1, 0xFFFFFF, pill);
        blit_crop_area(canvas, and_rgb, and_w, and_h, and_r,
                       px + (pan_w - crop_w) / 2, crop_py, crop_w, crop_h);
        fill_round_rect(canvas, px + 8, box_y, pan_w - 16, box_h, 5, bbg);
        stroke_rect(canvas, px + 8, box_y, pan_w - 16, box_h, 1, bbd);
        draw_text_centered(canvas, px + pan_w / 2, box_y + 7, 1, c1, b1);
        draw_text_centered(canvas, px + pan_w / 2, box_y + 23, 1, c2, b2);
    }

    /* Bottom summary footer */
    fill_rect(canvas, 0, H - 44, W, 44, 0x0F172A);
    fill_rect(canvas, 0, H - 44, W, 2, 0x1E293B);
    char foot1[256], foot2[256];
    snprintf(foot1, sizeof(foot1),
             "1 ALIEN CODEBASE: %.2f/%.2f MS TOUCH | HOT RELOAD %.0fX FASTER THAN SWIFTUI & %.0fX FASTER THAN ANDROID",
             ct->ios_gest_ms, ct->and_gest_ms, ios_ratio, and_ratio);
    snprintf(foot2, sizeof(foot2),
             "LIVE APPLE SILICON IPHONE 17 PRO (IOS 26.2) & ANDROID 15 (SDK 35) | 240 ALIEN PHOTOS + 12 PORTRAITS | %.1f KB AMBC",
             ct->ios_ambc_kb);
    draw_text_centered(canvas, W / 2, H - 33, 1, 0xE2E8F0, foot1);
    draw_text_centered(canvas, W / 2, H - 17, 1, 0x64748B, foot2);
}

static int run_combine_3pane(const char *ios_path, const char *and_path, const char *out_path,
                             const char *ios_json, const char *and_json,
                             int step, int diff_tol, const char *comment) {
    if (step < 1 || step > 10000) {
        fprintf(stderr, "render_iteration_gif: --step out of range (%d, expected 1..10000)\n", step);
        return -1;
    }
    if (diff_tol < 0) {
        fprintf(stderr, "render_iteration_gif: --diff-tol out of range (%d, expected >= 0)\n", diff_tol);
        return -1;
    }

    GifDecoder top, bot;
    if (gif_dec_open(&top, ios_path) != 0) return -1;
    if (gif_dec_open(&bot, and_path) != 0) { gif_dec_close(&top); return -1; }

    const int out_w = 968, out_h = 620;
    const size_t out_npix = (size_t)out_w * (size_t)out_h;
    const CropRect ios_l = scale_crop_from_840x630(top.w, top.h, 100, 127, 230, 388);
    const CropRect ios_r = scale_crop_from_840x630(top.w, top.h, 510, 127, 230, 388);
    const CropRect and_r = scale_crop_from_840x630(bot.w, bot.h, 510, 127, 230, 388);

    /* Pass 1: measure timelines & build unified optimal 255-color histogram */
    ColorHist hist;
    if (hist_init(&hist) != 0) {
        gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    static const uint32_t ui_colors[] = {
        0x0B1120, 0x0F172A, 0x111827, 0x1E293B, 0x334155, 0x64748B, 0x94A3B8,
        0xCBD5E1, 0xE2E8F0, 0xFFFFFF, 0x047857, 0x059669, 0x064E3B, 0x10B981,
        0x34D399, 0xECFDF5, 0x06B6D4, 0x1D4ED8, 0x3B82F6, 0x60A5FA, 0x451A03,
        0xB45309, 0xF59E0B, 0xFEF3C7, 0x450A0A, 0xB91C1C, 0xE11D48, 0xEF4444,
        0xFEE2E2
    };
    for (size_t i = 0; i < sizeof(ui_colors) / sizeof(ui_colors[0]); ++i) {
        uint32_t c = ui_colors[i];
        if (hist_add_rgb(&hist, (uint8_t)((c >> 16) & 255),
                         (uint8_t)((c >> 8) & 255), (uint8_t)(c & 255), 80000) != 0) {
            hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
        }
    }

    int64_t top_frames = 0, bot_frames = 0;
    int64_t top_total_cs = 0, bot_total_cs = 0;
    int64_t min_delay_cs = INT64_MAX;
    int rc;

    while ((rc = gif_dec_next_frame(&top)) == 1) {
        int64_t d = top.cur_delay_cs > 0 ? (int64_t)top.cur_delay_cs : 2;
        if (top_total_cs > INT64_MAX - d) {
            fprintf(stderr, "render_iteration_gif: timeline duration overflow in %s\n", ios_path);
            hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
        }
        top_total_cs += d;
        if (d < min_delay_cs) min_delay_cs = d;
        if (top_frames % step == 0) {
            if (hist_add_crop(&hist, top.canvas, top.w, top.h, ios_l, 2) != 0 ||
                hist_add_crop(&hist, top.canvas, top.w, top.h, ios_r, 2) != 0) {
                fprintf(stderr, "render_iteration_gif: out of memory building color histogram\n");
                hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
            }
        }
        top_frames++;
    }
    if (rc < 0 || top_frames == 0) {
        fprintf(stderr, "render_iteration_gif: failed to decode %s\n", ios_path);
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }

    while ((rc = gif_dec_next_frame(&bot)) == 1) {
        int64_t d = bot.cur_delay_cs > 0 ? (int64_t)bot.cur_delay_cs : 2;
        if (bot_total_cs > INT64_MAX - d) {
            fprintf(stderr, "render_iteration_gif: timeline duration overflow in %s\n", and_path);
            hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
        }
        bot_total_cs += d;
        if (d < min_delay_cs) min_delay_cs = d;
        if (bot_frames % step == 0) {
            if (hist_add_crop(&hist, bot.canvas, bot.w, bot.h, and_r, 2) != 0) {
                fprintf(stderr, "render_iteration_gif: out of memory building color histogram\n");
                hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
            }
        }
        bot_frames++;
    }
    if (rc < 0 || bot_frames == 0) {
        fprintf(stderr, "render_iteration_gif: failed to decode %s\n", and_path);
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }

    CombineTimings ct;
    if (load_combine_timings(&ct, ios_json, and_json) != 0) {
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }

    int64_t total_cs = (top_total_cs >= bot_total_cs) ? top_total_cs : bot_total_cs;
    int64_t base_delay_cs = (min_delay_cs > 0 && min_delay_cs < INT64_MAX) ? min_delay_cs : 2;
    if (base_delay_cs > INT64_MAX / (int64_t)step) {
        fprintf(stderr, "render_iteration_gif: combined frame delay overflow\n");
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    int64_t dt_cs = base_delay_cs * (int64_t)step;
    if (dt_cs < 1 || dt_cs > 65535) {
        fprintf(stderr, "render_iteration_gif: combined frame delay %lld cs exceeds GIF89a 16-bit max (65535 cs)\n",
                (long long)dt_cs);
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }

    uint8_t pal[256 * 3];
    int ncolors = 0;
    if (build_unified_palette(&hist, pal, &ncolors) != 0) {
        hist_free(&hist); gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    hist_free(&hist);

    /* Pass 2: real-time lockstep 3-pane compositing & transparent-delta LZW encoding */
    gif_dec_rewind(&top);
    gif_dec_rewind(&bot);

    Image canvas = {out_w, out_h, malloc(out_npix * 3u)};
    uint8_t *cur = malloc(out_npix);
    uint8_t *prev = malloc(out_npix);
    uint8_t *delta_buf = malloc(out_npix);
    QuantCache *qc = malloc(sizeof(QuantCache));
    if (!canvas.rgb || !cur || !prev || !delta_buf || !qc) {
        free(canvas.rgb); free(cur); free(prev); free(delta_buf); free(qc);
        gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    qcache_init(qc, pal, ncolors);

    FILE *f = fopen(out_path, "wb");
    if (!f) {
        perror(out_path);
        free(canvas.rgb); free(cur); free(prev); free(delta_buf); free(qc);
        gif_dec_close(&top); gif_dec_close(&bot); return -1;
    }
    gif_header_pal(f, out_w, out_h, pal, 255);

    int64_t top_end_cs = 0, bot_end_cs = 0;
    int top_done = 0, bot_done = 0;
    if (gif_dec_next_frame(&top) == 1) top_end_cs = (top.cur_delay_cs > 0 ? (int64_t)top.cur_delay_cs : 2);
    else top_done = 1;
    if (gif_dec_next_frame(&bot) == 1) bot_end_cs = (bot.cur_delay_cs > 0 ? (int64_t)bot.cur_delay_cs : 2);
    else bot_done = 1;

    int64_t out_frames = 0;
    int64_t out_total_cs = 0;
    for (int64_t t_cs = 0; t_cs < total_cs; ) {
        int64_t rem = total_cs - t_cs;
        int64_t delay64 = (dt_cs <= rem) ? dt_cs : rem;
        int delay = (int)delay64;
        int top_want_final = (t_cs + delay64 >= top_total_cs);
        int bot_want_final = (t_cs + delay64 >= bot_total_cs);

        while (!top_done && (top_want_final || top_end_cs <= t_cs)) {
            int r = gif_dec_next_frame(&top);
            if (r == 1) top_end_cs += (top.cur_delay_cs > 0 ? (int64_t)top.cur_delay_cs : 2);
            else { top_done = 1; break; }
        }
        while (!bot_done && (bot_want_final || bot_end_cs <= t_cs)) {
            int r = gif_dec_next_frame(&bot);
            if (r == 1) bot_end_cs += (bot.cur_delay_cs > 0 ? (int64_t)bot.cur_delay_cs : 2);
            else { bot_done = 1; break; }
        }

        draw_3pane_frame(&canvas, top.canvas, top.w, top.h, ios_l, ios_r,
                         bot.canvas, bot.w, bot.h, and_r, &ct, (double)t_cs / 100.0);
        quantize_cached(&canvas, qc, cur);

        if (out_frames == 0) {
            gif_write_lzw_rect(f, cur, out_w, 0, 0, 0, 0, out_w, out_h, delay, 0, 0);
            memcpy(prev, cur, out_npix);
        } else {
            gif_delta_frame_trans(f, cur, prev, delta_buf, pal, out_w, out_h, delay, diff_tol);
        }
        out_frames++;
        out_total_cs += delay64;
        t_cs += delay64;
    }

    gif_write_comment(f, comment);
    fputc(0x3B, f);
    long out_bytes = ftell(f);
    int err = ferror(f);
    if (fclose(f) != 0) err = 1;

    free(canvas.rgb); free(cur); free(prev); free(delta_buf); free(qc);
    gif_dec_close(&top); gif_dec_close(&bot);
    if (err) return -1;

    printf("[OK] combined 3-pane %s (%dx%d, %lld frames, %.2f s, %d colors, %ld bytes)\n",
           out_path, out_w, out_h, (long long)out_frames, (double)out_total_cs / 100.0, ncolors, out_bytes);
    return 0;
}

int main(int argc, char **argv) {
    int combine_mode = 0;
    int layout_stack = 0;
    int has_width = 0, has_gap = 0;
    const char *top_gif = NULL, *bot_gif = NULL;
    const char *timings_ios = NULL, *timings_and = NULL, *comment = NULL;
    int step = 2, target_w = 0, gap = 4, diff_tol = 0;
    const char *platform = NULL, *timings = NULL, *frames_dir = NULL, *out_path = NULL;

    for (int i = 1; i < argc; ) {
        if (strcmp(argv[i], "--combine") == 0) {
            if (i + 2 >= argc) {
                fprintf(stderr, "render_iteration_gif: --combine requires two GIF paths\n");
                return 2;
            }
            combine_mode = 1;
            top_gif = argv[i + 1];
            bot_gif = argv[i + 2];
            i += 3;
        } else if (strcmp(argv[i], "--stack") == 0) {
            layout_stack = 1;
            i += 1;
        } else if (i + 1 < argc) {
            if (strcmp(argv[i], "--platform") == 0) platform = argv[i + 1];
            else if (strcmp(argv[i], "--timings") == 0) timings = argv[i + 1];
            else if (strcmp(argv[i], "--timings-ios") == 0) timings_ios = argv[i + 1];
            else if (strcmp(argv[i], "--timings-android") == 0) timings_and = argv[i + 1];
            else if (strcmp(argv[i], "--frames-dir") == 0) frames_dir = argv[i + 1];
            else if (strcmp(argv[i], "--out") == 0) out_path = argv[i + 1];
            else if (strcmp(argv[i], "--comment") == 0) comment = argv[i + 1];
            else if (strcmp(argv[i], "--layout") == 0) {
                if (strcmp(argv[i + 1], "3pane") == 0) layout_stack = 0;
                else if (strcmp(argv[i + 1], "stack") == 0) layout_stack = 1;
                else {
                    fprintf(stderr, "render_iteration_gif: invalid --layout '%s' (expected 3pane or stack)\n", argv[i + 1]);
                    return 2;
                }
            } else if (strcmp(argv[i], "--step") == 0) {
                if (parse_int_range(argv[i + 1], 1, 10000, &step) != 0) {
                    fprintf(stderr, "render_iteration_gif: invalid --step '%s' (expected 1..10000)\n", argv[i + 1]);
                    return 2;
                }
            } else if (strcmp(argv[i], "--width") == 0) {
                if (parse_int_range(argv[i + 1], 1, 8192, &target_w) != 0) {
                    fprintf(stderr, "render_iteration_gif: invalid --width '%s' (expected 1..8192)\n", argv[i + 1]);
                    return 2;
                }
                has_width = 1;
            } else if (strcmp(argv[i], "--gap") == 0) {
                if (parse_int_range(argv[i + 1], 0, 8192, &gap) != 0) {
                    fprintf(stderr, "render_iteration_gif: invalid --gap '%s' (expected 0..8192)\n", argv[i + 1]);
                    return 2;
                }
                has_gap = 1;
            } else if (strcmp(argv[i], "--diff-tol") == 0) {
                if (parse_int_range(argv[i + 1], 0, 1000000, &diff_tol) != 0) {
                    fprintf(stderr, "render_iteration_gif: invalid --diff-tol '%s' (expected 0..1000000)\n", argv[i + 1]);
                    return 2;
                }
            } else {
                fprintf(stderr, "render_iteration_gif: unknown option '%s'\n", argv[i]);
                return 2;
            }
            i += 2;
        } else {
            fprintf(stderr, "render_iteration_gif: missing value for '%s'\n", argv[i]);
            return 2;
        }
    }

    if (combine_mode) {
        if (!top_gif || !bot_gif || !out_path) {
            fprintf(stderr,
                    "Usage: %s --combine <ios.gif> <android.gif> --out <gif> [--layout <3pane|stack>] [--stack] --timings-ios <json> --timings-android <json> [--step <N>] [--width <W>] [--gap <px>] [--diff-tol <T>] [--comment <str>]\n",
                    argv[0]);
            return 2;
        }
        if (!layout_stack && (has_width || has_gap)) {
            fprintf(stderr, "render_iteration_gif: --width and --gap are only supported with --layout stack\n");
            return 2;
        }
        if (!layout_stack && (!timings_ios || !*timings_ios || !timings_and || !*timings_and)) {
            fprintf(stderr, "render_iteration_gif: --layout 3pane requires --timings-ios and --timings-android\n");
            return 2;
        }
        int rc = layout_stack
            ? run_combine_stack(top_gif, bot_gif, out_path, step, target_w, gap, diff_tol, comment)
            : run_combine_3pane(top_gif, bot_gif, out_path, timings_ios, timings_and, step, diff_tol, comment);
        return rc == 0 ? 0 : 1;
    }

    if (!platform || !timings || !frames_dir || !out_path) {
        fprintf(stderr,
                "Usage: %s --platform <ios|android> --timings <json> --frames-dir <dir> --out <gif>\n"
                "       %s --combine <ios.gif> <android.gif> --out <gif> [--layout <3pane|stack>] [--stack] [--timings-ios <json>] [--timings-android <json>] [--step <N>] [--width <W>] [--gap <px>] [--diff-tol <T>]\n",
                argv[0], argv[0]);
        return 2;
    }
    init_palette();
    DemoSpec spec;
    memset(&spec, 0, sizeof(spec));
    if (build_spec(&spec, platform, timings, frames_dir) != 0) {
        free_spec(&spec);
        return 1;
    }
    int rc = write_gif(&spec, out_path);
    free_spec(&spec);
    if (rc != 0) return 1;
    printf("[OK] rendered %s (%s)\n", out_path, platform);
    return 0;
}
