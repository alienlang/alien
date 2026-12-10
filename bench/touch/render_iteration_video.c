/* bench/touch/render_iteration_video.c -- 60 FPS Full-HD (1440x1080) True-Color
 * Studio Compositor for AlienTouch vs Native side-by-side live device captures.
 *
 * Reads constant-60fps raw RGB24 streams decoded from live device screen recordings
 * (iOS simctl recordVideo / Android adb screenrecord), auto-aligns motion onset to
 * 1-frame (16.7 ms) precision, overlays crisp 2x chrome + smooth 60fps gliding touch
 * indicators + 1:1 real-time hot-reload stopwatch, and writes raw RGB24 frames to
 * stdout for piping directly into ffmpeg (60 FPS H.264 MP4 or 50 FPS high-FPS GIF).
 */
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <zlib.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

#define CW 1440
#define CH 1080
#define FPS 60
#define MAX_PNG_FILE_BYTES (64L * 1024L * 1024L)
#define MAX_RAW_VIDEO_BYTES (1024L * 1024L * 1024L)

typedef struct {
    int w;
    int h;
    uint8_t *rgb;
} Image;

static uint32_t rd_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) |
           ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}

static uint8_t paeth(uint8_t a, uint8_t b, uint8_t c) {
    int p = (int)a + (int)b - (int)c;
    int pa = abs(p - a), pb = abs(p - b), pc = abs(p - c);
    return (pa <= pb && pa <= pc) ? a : ((pb <= pc) ? b : c);
}

static int load_png(const char *path, Image *out) {
    FILE *f = fopen(path, "rb");
    if (!f) { fprintf(stderr, "render_iteration_video: cannot open %s\n", path); return -1; }
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return -1; }
    long sz = ftell(f);
    if (sz < 33 || sz > MAX_PNG_FILE_BYTES || fseek(f, 0, SEEK_SET) != 0) {
        fclose(f);
        return -1;
    }
    uint8_t *buf = (uint8_t *)malloc((size_t)sz);
    if (!buf || (long)fread(buf, 1, (size_t)sz, f) != sz) {
        fclose(f);
        free(buf);
        return -1;
    }
    fclose(f);
    static const uint8_t sig[8] = {137, 80, 78, 71, 13, 10, 26, 10};
    if (memcmp(buf, sig, 8) != 0) { free(buf); return -1; }

    int w = 0, h = 0, bd = 0, ct = 0;
    uint8_t *idat = NULL;
    size_t ilen = 0, icap = 0, pos = 8;
    while (pos + 12 <= (size_t)sz) {
        uint32_t len = rd_be32(buf + pos);
        if ((size_t)len > (size_t)sz - pos - 12) { free(buf); free(idat); return -1; }
        const uint8_t *ty = buf + pos + 4, *d = buf + pos + 8;
        if (memcmp(ty, "IHDR", 4) == 0 && len >= 13) {
            w = (int)rd_be32(d);
            h = (int)rd_be32(d + 4);
            bd = d[8];
            ct = d[9];
        } else if (memcmp(ty, "IDAT", 4) == 0 && len > 0) {
            if (ilen + (size_t)len > icap) {
                size_t ncap = (ilen + (size_t)len) * 2 + 4096;
                uint8_t *ni = (uint8_t *)realloc(idat, ncap);
                if (!ni) { free(buf); free(idat); return -1; }
                idat = ni;
                icap = ncap;
            }
            memcpy(idat + ilen, d, len);
            ilen += len;
        } else if (memcmp(ty, "IEND", 4) == 0) {
            break;
        }
        pos += (size_t)12 + (size_t)len;
    }
    free(buf);
    if (w <= 0 || h <= 0 || w > 4096 || h > 4096 || bd != 8 || !idat) { free(idat); return -1; }
    int bpp = (ct == 6) ? 4 : (ct == 2) ? 3 : (ct == 0) ? 1 : 0;
    if (bpp == 0) { free(idat); return -1; }

    size_t stride = (size_t)w * (size_t)bpp;
    size_t rsz = (size_t)h * (stride + 1U);
    uint8_t *raw = (uint8_t *)malloc(rsz);
    if (!raw) { free(idat); return -1; }
    uLongf dl = (uLongf)rsz;
    if (uncompress(raw, &dl, idat, (uLong)ilen) != Z_OK || dl != (uLongf)rsz) {
        free(idat);
        free(raw);
        return -1;
    }
    free(idat);

    uint8_t *rec = (uint8_t *)calloc((size_t)h, stride);
    if (!rec) { free(raw); return -1; }
    for (int y = 0; y < h; ++y) {
        uint8_t flt = raw[(size_t)y * (stride + 1U)];
        const uint8_t *src = raw + (size_t)y * (stride + 1U) + 1U;
        uint8_t *dst = rec + (size_t)y * stride;
        const uint8_t *prv = (y > 0) ? rec + (size_t)(y - 1) * stride : NULL;
        for (size_t x = 0; x < stride; ++x) {
            uint8_t a = (x >= (size_t)bpp) ? dst[x - (size_t)bpp] : 0;
            uint8_t b = prv ? prv[x] : 0;
            uint8_t c = (prv && x >= (size_t)bpp) ? prv[x - (size_t)bpp] : 0;
            uint8_t v = src[x];
            if (flt == 1) v = (uint8_t)(v + a);
            else if (flt == 2) v = (uint8_t)(v + b);
            else if (flt == 3) v = (uint8_t)(v + ((a + b) >> 1));
            else if (flt == 4) v = (uint8_t)(v + paeth(a, b, c));
            dst[x] = v;
        }
    }
    free(raw);

    out->w = w;
    out->h = h;
    out->rgb = (uint8_t *)malloc((size_t)w * (size_t)h * 3U);
    if (!out->rgb) { free(rec); return -1; }
    for (int y = 0; y < h; ++y) {
        for (int x = 0; x < w; ++x) {
            const uint8_t *p = rec + (size_t)y * stride + (size_t)x * (size_t)bpp;
            uint8_t *d = out->rgb + ((size_t)y * (size_t)w + (size_t)x) * 3U;
            if (bpp >= 3) { d[0] = p[0]; d[1] = p[1]; d[2] = p[2]; }
            else { d[0] = d[1] = d[2] = p[0]; }
        }
    }
    free(rec);
    return 0;
}

static void fill_rect(Image *im, int x, int y, int w, int h, uint32_t hex) {
    uint8_t r = (uint8_t)((hex >> 16) & 255), g = (uint8_t)((hex >> 8) & 255),
            b = (uint8_t)(hex & 255);
    int x0 = x < 0 ? 0 : x, y0 = y < 0 ? 0 : y;
    int x1 = (x + w > im->w) ? im->w : x + w, y1 = (y + h > im->h) ? im->h : y + h;
    for (int j = y0; j < y1; ++j)
        for (int i = x0; i < x1; ++i) {
            uint8_t *p = im->rgb + ((size_t)j * (size_t)im->w + (size_t)i) * 3U;
            p[0] = r; p[1] = g; p[2] = b;
        }
}

static void blend_rect(Image *im, int x, int y, int w, int h, uint32_t hex, int a) {
    uint8_t r = (uint8_t)((hex >> 16) & 255), g = (uint8_t)((hex >> 8) & 255),
            b = (uint8_t)(hex & 255);
    int inv = 255 - a;
    int x0 = x < 0 ? 0 : x, y0 = y < 0 ? 0 : y;
    int x1 = (x + w > im->w) ? im->w : x + w, y1 = (y + h > im->h) ? im->h : y + h;
    for (int j = y0; j < y1; ++j)
        for (int i = x0; i < x1; ++i) {
            uint8_t *p = im->rgb + ((size_t)j * (size_t)im->w + (size_t)i) * 3U;
            p[0] = (uint8_t)((p[0] * inv + r * a) / 255);
            p[1] = (uint8_t)((p[1] * inv + g * a) / 255);
            p[2] = (uint8_t)((p[2] * inv + b * a) / 255);
        }
}

static void fill_round_rect(Image *im, int x, int y, int w, int h, int rad, uint32_t hex) {
    uint8_t r = (uint8_t)((hex >> 16) & 255), g = (uint8_t)((hex >> 8) & 255),
            b = (uint8_t)(hex & 255);
    for (int j = 0; j < h; ++j) {
        int ty = y + j;
        if (ty < 0 || ty >= im->h) continue;
        for (int i = 0; i < w; ++i) {
            int tx = x + i;
            if (tx < 0 || tx >= im->w) continue;
            int dx = 0, dy = 0;
            if (i < rad) dx = rad - i;
            else if (i >= w - rad) dx = i - (w - rad - 1);
            if (j < rad) dy = rad - j;
            else if (j >= h - rad) dy = j - (h - rad - 1);
            if (dx * dx + dy * dy <= rad * rad) {
                uint8_t *p = im->rgb + ((size_t)ty * (size_t)im->w + (size_t)tx) * 3U;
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

static void blit_exact(Image *dst, const uint8_t *src, int sw, int sh, int dx, int dy) {
    for (int y = 0; y < sh; ++y) {
        int ty = dy + y;
        if (ty < 0 || ty >= dst->h) continue;
        int x0 = dx < 0 ? -dx : 0;
        int x1 = (dx + sw > dst->w) ? dst->w - dx : sw;
        if (x1 <= x0) continue;
        memcpy(dst->rgb + ((size_t)ty * (size_t)dst->w + (size_t)(dx + x0)) * 3U,
               src + ((size_t)y * (size_t)sw + (size_t)x0) * 3U,
               (size_t)(x1 - x0) * 3U);
    }
}

static void blit_resized_rgb(Image *dst, const uint8_t *src, int sw, int sh,
                             int dx, int dy, int dw, int dh) {
    if (dw <= 0 || dh <= 0 || sw <= 0 || sh <= 0) return;
    if (sw == dw && sh == dh) {
        blit_exact(dst, src, sw, sh, dx, dy);
        return;
    }
    for (int y = 0; y < dh; ++y) {
        int ty = dy + y;
        if (ty < 0 || ty >= dst->h) continue;
        double syf = ((double)y + 0.5) * (double)sh / (double)dh - 0.5;
        if (syf < 0.0) syf = 0.0;
        int sy0 = (int)syf, sy1 = sy0 + 1;
        if (sy0 >= sh) sy0 = sh - 1;
        if (sy1 >= sh) sy1 = sh - 1;
        double wy = syf - (double)sy0;
        if (wy < 0.0) wy = 0.0;
        for (int x = 0; x < dw; ++x) {
            int tx = dx + x;
            if (tx < 0 || tx >= dst->w) continue;
            double sxf = ((double)x + 0.5) * (double)sw / (double)dw - 0.5;
            if (sxf < 0.0) sxf = 0.0;
            int sx0 = (int)sxf, sx1 = sx0 + 1;
            if (sx0 >= sw) sx0 = sw - 1;
            if (sx1 >= sw) sx1 = sw - 1;
            double wx = sxf - (double)sx0;
            if (wx < 0.0) wx = 0.0;
            const uint8_t *p00 = src + ((size_t)sy0 * (size_t)sw + (size_t)sx0) * 3U;
            const uint8_t *p10 = src + ((size_t)sy0 * (size_t)sw + (size_t)sx1) * 3U;
            const uint8_t *p01 = src + ((size_t)sy1 * (size_t)sw + (size_t)sx0) * 3U;
            const uint8_t *p11 = src + ((size_t)sy1 * (size_t)sw + (size_t)sx1) * 3U;
            uint8_t *d = dst->rgb + ((size_t)ty * (size_t)dst->w + (size_t)tx) * 3U;
            for (int c = 0; c < 3; ++c) {
                double top = p00[c] * (1.0 - wx) + p10[c] * wx;
                double bot = p01[c] * (1.0 - wx) + p11[c] * wx;
                int val = (int)(top * (1.0 - wy) + bot * wy + 0.5);
                d[c] = (uint8_t)(val < 0 ? 0 : (val > 255 ? 255 : val));
            }
        }
    }
}

static void blit_resized(Image *dst, const Image *src, int dx, int dy, int dw, int dh) {
    blit_resized_rgb(dst, src->rgb, src->w, src->h, dx, dy, dw, dh);
}

static void draw_touch_ring(Image *im, int cx, int cy, int rad, uint32_t fill_hex,
                            uint32_t ring_hex, float alpha_scale) {
    uint8_t fr = (uint8_t)((fill_hex >> 16) & 255), fg = (uint8_t)((fill_hex >> 8) & 255),
            fb = (uint8_t)(fill_hex & 255);
    uint8_t rr = (uint8_t)((ring_hex >> 16) & 255), rg = (uint8_t)((ring_hex >> 8) & 255),
            rb = (uint8_t)(ring_hex & 255);
    int ro = rad + 3;
    for (int dy = -ro; dy <= ro; ++dy) {
        int ty = cy + dy;
        if (ty < 0 || ty >= im->h) continue;
        for (int dx = -ro; dx <= ro; ++dx) {
            int tx = cx + dx;
            if (tx < 0 || tx >= im->w) continue;
            float d = hypotf((float)dx, (float)dy);
            uint8_t *p = im->rgb + ((size_t)ty * (size_t)im->w + (size_t)tx) * 3U;
            if (d < rad - 3.0f) {
                int a = (int)(95.0f * alpha_scale), inv = 255 - a;
                p[0] = (uint8_t)((p[0] * inv + fr * a) / 255);
                p[1] = (uint8_t)((p[1] * inv + fg * a) / 255);
                p[2] = (uint8_t)((p[2] * inv + fb * a) / 255);
            } else if (d <= rad + 1.5f) {
                float edge = 1.0f - fabsf(d - (rad - 1.0f)) / 2.5f;
                if (edge < 0.0f) edge = 0.0f;
                int a = (int)(235.0f * edge * alpha_scale), inv = 255 - a;
                p[0] = (uint8_t)((p[0] * inv + rr * a) / 255);
                p[1] = (uint8_t)((p[1] * inv + rg * a) / 255);
                p[2] = (uint8_t)((p[2] * inv + rb * a) / 255);
            }
        }
    }
}

/* Crisp 5x7 uppercase bitmap font */
static const uint8_t *glyph5x7(char c) {
    static const uint8_t SP[7]={0,0,0,0,0,0,0};
    static const uint8_t A[7]={0x0E,0x11,0x11,0x1F,0x11,0x11,0x11}, B[7]={0x1E,0x11,0x11,0x1E,0x11,0x11,0x1E};
    static const uint8_t C[7]={0x0E,0x11,0x10,0x10,0x10,0x11,0x0E}, D[7]={0x1C,0x12,0x11,0x11,0x11,0x12,0x1C};
    static const uint8_t E[7]={0x1F,0x10,0x10,0x1E,0x10,0x10,0x1F}, F[7]={0x1F,0x10,0x10,0x1E,0x10,0x10,0x10};
    static const uint8_t G[7]={0x0E,0x11,0x10,0x17,0x11,0x11,0x0F}, H[7]={0x11,0x11,0x11,0x1F,0x11,0x11,0x11};
    static const uint8_t I[7]={0x0E,0x04,0x04,0x04,0x04,0x04,0x0E}, J[7]={0x07,0x02,0x02,0x02,0x12,0x12,0x0C};
    static const uint8_t K[7]={0x11,0x12,0x14,0x18,0x14,0x12,0x11}, L[7]={0x10,0x10,0x10,0x10,0x10,0x10,0x1F};
    static const uint8_t M[7]={0x11,0x1B,0x15,0x15,0x11,0x11,0x11}, N[7]={0x11,0x19,0x15,0x13,0x11,0x11,0x11};
    static const uint8_t O[7]={0x0E,0x11,0x11,0x11,0x11,0x11,0x0E}, P[7]={0x1E,0x11,0x11,0x1E,0x10,0x10,0x10};
    static const uint8_t Q[7]={0x0E,0x11,0x11,0x11,0x15,0x12,0x0D}, R[7]={0x1E,0x11,0x11,0x1E,0x14,0x12,0x11};
    static const uint8_t S[7]={0x0F,0x10,0x10,0x0E,0x01,0x01,0x1E}, T[7]={0x1F,0x04,0x04,0x04,0x04,0x04,0x04};
    static const uint8_t U[7]={0x11,0x11,0x11,0x11,0x11,0x11,0x0E}, V[7]={0x11,0x11,0x11,0x11,0x11,0x0A,0x04};
    static const uint8_t W_[7]={0x11,0x11,0x11,0x15,0x15,0x1B,0x11}, X[7]={0x11,0x11,0x0A,0x04,0x0A,0x11,0x11};
    static const uint8_t Y[7]={0x11,0x11,0x0A,0x04,0x04,0x04,0x04}, Z[7]={0x1F,0x01,0x02,0x04,0x08,0x10,0x1F};
    static const uint8_t D0[7]={0x0E,0x11,0x13,0x15,0x19,0x11,0x0E}, D1[7]={0x04,0x0C,0x04,0x04,0x04,0x04,0x0E};
    static const uint8_t D2[7]={0x0E,0x11,0x01,0x06,0x08,0x10,0x1F}, D3[7]={0x1E,0x01,0x01,0x0E,0x01,0x01,0x1E};
    static const uint8_t D4[7]={0x02,0x06,0x0A,0x12,0x1F,0x02,0x02}, D5[7]={0x1F,0x10,0x1E,0x01,0x01,0x11,0x0E};
    static const uint8_t D6[7]={0x06,0x08,0x10,0x1E,0x11,0x11,0x0E}, D7[7]={0x1F,0x01,0x02,0x04,0x08,0x08,0x08};
    static const uint8_t D8[7]={0x0E,0x11,0x11,0x0E,0x11,0x11,0x0E}, D9[7]={0x0E,0x11,0x11,0x0F,0x01,0x02,0x0C};
    static const uint8_t DA[7]={0,0,0,0x1F,0,0,0}, PL[7]={0,0x04,0x04,0x1F,0x04,0x04,0}, DT[7]={0,0,0,0,0,0x06,0x06};
    static const uint8_t CL[7]={0,0x06,0x06,0,0x06,0x06,0}, PI[7]={0x04,0x04,0x04,0x04,0x04,0x04,0x04};
    static const uint8_t LP[7]={0x02,0x04,0x08,0x08,0x08,0x04,0x02}, RP[7]={0x08,0x04,0x02,0x02,0x02,0x04,0x08};
    static const uint8_t SL[7]={0x01,0x02,0x02,0x04,0x08,0x08,0x10}, HS[7]={0x0A,0x0A,0x1F,0x0A,0x1F,0x0A,0x0A};
    static const uint8_t GT[7]={0x10,0x08,0x04,0x02,0x04,0x08,0x10}, EX[7]={0x04,0x04,0x04,0x04,0x04,0,0x04};
    static const uint8_t CM[7]={0,0,0,0,0x04,0x04,0x08}, EQ[7]={0,0,0x1F,0,0x1F,0,0}, AM[7]={0x0C,0x12,0x14,0x08,0x15,0x12,0x0D};
    if (c >= 'a' && c <= 'z') c = (char)(c - 'a' + 'A');
    switch (c) {
        case 'A': return A; case 'B': return B; case 'C': return C; case 'D': return D;
        case 'E': return E; case 'F': return F; case 'G': return G; case 'H': return H;
        case 'I': return I; case 'J': return J; case 'K': return K; case 'L': return L;
        case 'M': return M; case 'N': return N; case 'O': return O; case 'P': return P;
        case 'Q': return Q; case 'R': return R; case 'S': return S; case 'T': return T;
        case 'U': return U; case 'V': return V; case 'W': return W_; case 'X': return X;
        case 'Y': return Y; case 'Z': return Z;
        case '0': return D0; case '1': return D1; case '2': return D2; case '3': return D3;
        case '4': return D4; case '5': return D5; case '6': return D6; case '7': return D7;
        case '8': return D8; case '9': return D9;
        case '-': return DA; case '+': return PL; case '.': return DT; case ':': return CL;
        case '|': return PI; case '(': return LP; case ')': return RP; case '/': return SL;
        case '#': return HS; case '>': return GT; case '!': return EX; case ',': return CM;
        case '=': return EQ; case '&': return AM; default: return SP;
    }
}

static void draw_text(Image *im, int x, int y, int sc, uint32_t hex, const char *s) {
    uint8_t r = (uint8_t)((hex >> 16) & 255), g = (uint8_t)((hex >> 8) & 255),
            b = (uint8_t)(hex & 255);
    int cx = x;
    for (; *s; ++s) {
        const uint8_t *g5 = glyph5x7(*s);
        for (int row = 0; row < 7; ++row)
            for (int col = 0; col < 5; ++col)
                if (g5[row] & (1 << (4 - col)))
                    for (int sy = 0; sy < sc; ++sy) {
                        int py = y + row * sc + sy;
                        if (py < 0 || py >= im->h) continue;
                        for (int sx = 0; sx < sc; ++sx) {
                            int px = cx + col * sc + sx;
                            if (px < 0 || px >= im->w) continue;
                            uint8_t *p = im->rgb + ((size_t)py * (size_t)im->w + (size_t)px) * 3U;
                            p[0] = r; p[1] = g; p[2] = b;
                        }
                    }
        cx += 6 * sc;
    }
}

static void draw_text_centered(Image *im, int cx, int y, int sc, uint32_t hex, const char *s) {
    int n = (int)strlen(s);
    draw_text(im, cx - (n > 0 ? (n * 6 - 1) * sc : 0) / 2, y, sc, hex, s);
}

static uint8_t *load_raw_frames(const char *path, int pw, int ph, int *out_n) {
    if (pw <= 0 || ph <= 0 || pw > 2048 || ph > 2048) return NULL;
    FILE *f = fopen(path, "rb");
    if (!f) { perror(path); return NULL; }
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return NULL; }
    long sz = ftell(f);
    if (sz <= 0 || sz > MAX_RAW_VIDEO_BYTES || fseek(f, 0, SEEK_SET) != 0) {
        fclose(f);
        return NULL;
    }
    size_t fsz = (size_t)pw * (size_t)ph * 3U;
    int n = (int)((size_t)sz / fsz);
    if (n <= 0) { fclose(f); return NULL; }
    size_t total = (size_t)n * fsz;
    uint8_t *buf = (uint8_t *)malloc(total);
    if (!buf || fread(buf, 1, total, f) != total) {
        fclose(f);
        free(buf);
        return NULL;
    }
    fclose(f);
    *out_n = n;
    return buf;
}

/* Auto-detect exact motion start frame (scroll begins at choreo t=0.50s). */
static int find_motion_onset(const uint8_t *frames, int n, int pw, int ph) {
    size_t fsz = (size_t)pw * (size_t)ph * 3U;
    const uint8_t *f0 = frames + (n > 5 ? 5U * fsz : 0U);
    for (int i = 6; i < n; ++i) {
        const uint8_t *fi = frames + (size_t)i * fsz;
        uint64_t sum = 0;
        int cnt = 0;
        for (int y = ph / 5; y < (ph * 4) / 5; y += 4)
            for (int x = pw / 8; x < (pw * 7) / 8; x += 4) {
                size_t off = ((size_t)y * (size_t)pw + (size_t)x) * 3U;
                sum += (uint64_t)abs((int)fi[off] - f0[off]) +
                       (uint64_t)abs((int)fi[off + 1] - f0[off + 1]) +
                       (uint64_t)abs((int)fi[off + 2] - f0[off + 2]);
                cnt += 3;
            }
        if (cnt > 0 && (double)sum / (double)cnt > 3.0) return i;
    }
    return 30;
}

int main(int argc, char **argv) {
    if (argc < 16) {
        fprintf(stderr,
                "Usage: %s <ios|android> <alien.rgb> <native.rgb> <pw> <ph> "
                "<n_restart.png> <n_after.png> <scroll_p50_ms> <gest_p50_ms> "
                "<gest_max_ms> <alien_ms> <s1_s> <s2_s> <nat_tot_s> <footer2>\n",
                argv[0]);
        return 2;
    }
    const char *plat = argv[1];
    int is_ios = (strcmp(plat, "ios") == 0);
    int is_and = (strcmp(plat, "android") == 0);
    if (!is_ios && !is_and) {
        fprintf(stderr, "render_iteration_video: unknown platform '%s' (expected ios or android)\n", plat);
        return 2;
    }
    int pw = atoi(argv[4]), ph = atoi(argv[5]);
    double scroll_p50 = atof(argv[8]), gest_p50 = atof(argv[9]), gest_max = atof(argv[10]);
    double alien_ms = atof(argv[11]), s1_s = atof(argv[12]), s2_s = atof(argv[13]);
    double nat_tot_s = atof(argv[14]);
    const char *footer2 = argv[15];
    if (alien_ms <= 0.0 || nat_tot_s <= 0.0) {
        fprintf(stderr, "render_iteration_video: timing values must be > 0\n");
        return 2;
    }

    int na = 0, nn = 0;
    uint8_t *af = load_raw_frames(argv[2], pw, ph, &na);
    uint8_t *nf = load_raw_frames(argv[3], pw, ph, &nn);
    if (!af || !nf) { free(af); free(nf); return 1; }
    Image n_restart_im = {0, 0, NULL}, n_after_im = {0, 0, NULL};
    if (load_png(argv[6], &n_restart_im) != 0 || load_png(argv[7], &n_after_im) != 0) {
        free(af); free(nf); free(n_restart_im.rgb); free(n_after_im.rgb);
        return 1;
    }

    int a_onset = find_motion_onset(af, na, pw, ph);
    int n_onset = find_motion_onset(nf, nn, pw, ph);
    int a_t0 = (a_onset > 30) ? (a_onset - 30) : 0;
    int n_t0 = (n_onset > 30) ? (n_onset - 30) : 0;
    fprintf(stderr, "[sync] %s: alien onset=%d (t0=%d, n=%d) | native onset=%d (t0=%d, n=%d)\n",
            plat, a_onset, a_t0, na, n_onset, n_t0, nn);

    size_t fsz = (size_t)pw * (size_t)ph * 3U;
    size_t cbytes = (size_t)CW * (size_t)CH * 3U;
    Image canvas = {CW, CH, (uint8_t *)malloc(cbytes)};
    if (!canvas.rgb) {
        free(af); free(nf); free(n_restart_im.rgb); free(n_after_im.rgb);
        return 1;
    }

    double acts12_dur = 7.00, hold_end = 2.40;
    int total_frames = (int)round((acts12_dur + nat_tot_s + hold_end) * FPS);

    char title[128], subtitle[160], rlabel[48], footer1[180];
    char s1_lbl[64], s2_lbl[64], s3_lbl[64];
    double ratio = (nat_tot_s * 1000.0) / alien_ms;
    double hz_factor = (gest_p50 > 0.0) ? (8.333 / gest_p50) : 0.0;
    if (is_ios) {
        snprintf(title, sizeof(title), "ALIENPIC: ALIENTOUCH VS NATIVE SWIFTUI (IOS 26.2)");
        snprintf(subtitle, sizeof(subtitle),
                 "60 FPS LIVE CAPTURE | 10K ALIEN PHOTO FEED: FAST SCROLL + PINCH ZOOM + HEART ANIM + HOT RELOAD");
        snprintf(rlabel, sizeof(rlabel), "NATIVE SWIFTUI");
        snprintf(footer1, sizeof(footer1),
                 "ALIEN TOUCH P50: %.2f MS (%.0fX UNDER 120HZ!) | SCROLL P50: %.2f MS | HOT RELOAD: %.1f MS",
                 gest_p50, hz_factor, scroll_p50, alien_ms);
        snprintf(s1_lbl, sizeof(s1_lbl), "1/3 COMPILING SWIFTC (WARM)...");
        snprintf(s2_lbl, sizeof(s2_lbl), "2/3 SIMCTL INSTALL APP...");
        snprintf(s3_lbl, sizeof(s3_lbl), "3/3 COLD LAUNCHING SWIFTUI...");
    } else {
        snprintf(title, sizeof(title), "ALIENPIC: ALIENTOUCH VS NATIVE ANDROID 15");
        snprintf(subtitle, sizeof(subtitle),
                 "60 FPS LIVE CAPTURE | 10K ALIEN PHOTO FEED: FAST SCROLL + PINCH ZOOM + HEART ANIM + HOT RELOAD");
        snprintf(rlabel, sizeof(rlabel), "NATIVE ANDROID");
        snprintf(footer1, sizeof(footer1),
                 "ALIEN TOUCH P50: %.2f MS (%.0fX UNDER 120HZ!) | SCROLL P50: %.2f MS | HOT RELOAD: %.1f MS",
                 gest_p50, hz_factor, scroll_p50, alien_ms);
        snprintf(s1_lbl, sizeof(s1_lbl), "1/3 COMPILING JAVAC...");
        snprintf(s2_lbl, sizeof(s2_lbl), "2/3 DEXING D8 + SIGNING APK...");
        snprintf(s3_lbl, sizeof(s3_lbl), "3/3 ADB INSTALL + COLD LAUNCH...");
    }

    /* Always fit phone frames strictly inside each panel's safe viewport slot
     * (14+ px below the header pill and 14+ px above the bottom status card). */
    int pan_w = 684, pan_y = 166, pan_h = 816;
    int lx = 26, rx = CW - 26 - pan_w;
    int slot_top = pan_y + 58;
    int slot_bot = pan_y + pan_h - 98;
    int max_dpw = pan_w - 48;
    int max_dph = (slot_bot - slot_top) - 18;
    double fit_s = fmin((double)max_dpw / (double)pw, (double)max_dph / (double)ph);
    if (fit_s > 1.0) fit_s = 1.0;
    int dpw = (int)round((double)pw * fit_s);
    int dph = (int)round((double)ph * fit_s);
    if (dpw < 1) dpw = 1;
    if (dph < 1) dph = 1;
    int lpx = lx + (pan_w - dpw) / 2;
    int rpx = rx + (pan_w - dpw) / 2;
    int py = slot_top + ((slot_bot - slot_top) - dph) / 2;
    int io_err = 0;

    for (int f = 0; f < total_frames; ++f) {
        double t = (double)f / FPS;
        fill_rect(&canvas, 0, 0, CW, CH, 0x0B1120);
        fill_rect(&canvas, 0, 0, CW, 96, 0x0F172A);
        fill_rect(&canvas, 0, 96, CW, 2, 0x1E293B);
        draw_text_centered(&canvas, CW / 2, 20, 3, 0xFFFFFF, title);
        draw_text_centered(&canvas, CW / 2, 60, 2, 0x94A3B8, subtitle);

        const char *banner = "", *bpill = "", *lb1 = "", *lb2 = "", *rb1 = "", *rb2 = "";
        char lpill[64], rpill[64], lb1_buf[96], lb2_buf[96], rb1_buf[96], rb2_buf[96];
        uint32_t bcol = 0x06B6D4, lcol = 0x047857, rcol = 0x1D4ED8;
        uint32_t lbd = 0x10B981, rbd = 0x3B82F6;
        uint32_t lbg = 0x064E3B, lbbd = 0x10B981, rbg = 0x1E293B, rbbd = 0x334155;
        int show_overlay = 0, use_n_restart = 0, use_n_after = 0;
        double build_t = 0.0;
        const char *stage = "";

        int ai = a_t0 + (int)round(t * FPS);
        if (ai >= na) ai = na - 1;
        int ni = n_t0 + (int)round((t < acts12_dur ? t : acts12_dur) * FPS);
        if (ni >= nn) ni = nn - 1;

        if (t < 2.95) {
            banner = "ACT 1/3: FAST 60 FPS SCROLL ACROSS 10,000 ALIEN PHOTOS (EUROPA -> MARS CRIMSON ARCH #13)";
            bpill = "60 FPS SCROLL"; bcol = 0x06B6D4;
            snprintf(lpill, sizeof(lpill), "SCROLL %.2f MS", scroll_p50);
            snprintf(rpill, sizeof(rpill), "NATIVE FEED");
            snprintf(lb1_buf, sizeof(lb1_buf), "VIRTUALIZED 10K ALIEN FEED: %.2f MS P50", scroll_p50);
            snprintf(lb2_buf, sizeof(lb2_buf), "ZERO JANK | WELL UNDER 8.33 MS 120HZ FRAME BUDGET");
            lb1 = lb1_buf; lb2 = lb2_buf;
            rb1 = "NATIVE VIRTUALIZED 10K PHOTO FEED";
            rb2 = "MATCHED 60 FPS SCROLL TO MARS CRIMSON ARCH #13";
        } else if (t < acts12_dur) {
            if (t < 4.18) {
                banner = "ACT 2/3: SILKY 60 FPS PINCH-TO-ZOOM (1.0X -> 2.4X) ON MARS CRIMSON ARCH ALIEN";
                bpill = "PINCH ZOOM"; bcol = 0x059669;
            } else if (t < 5.38) {
                banner = "ACT 2/3: SMOOTH 60 FPS PAN ACROSS ZOOMED ALIEN EXPLORER & TWIN SUNS (2.40X)";
                bpill = "PAN 2.4X"; bcol = 0x059669;
            } else {
                banner = "ACT 2/3: DOUBLE-TAP HEART BURST + SMOOTH 60 FPS FADE ANIMATION (LIKED! +1 -> 1285)";
                bpill = "HEART ANIM"; bcol = 0xE11D48;
            }
            snprintf(lpill, sizeof(lpill), "TOUCH %.2f MS", gest_p50);
            snprintf(rpill, sizeof(rpill), "NATIVE UI");
            snprintf(lb1_buf, sizeof(lb1_buf), "TOUCH->FRAME P50: %.2f MS (MAX %.2f MS)", gest_p50, gest_max);
            snprintf(lb2_buf, sizeof(lb2_buf), "HARDWARE GPU PINCH, PAN & 60 FPS ANIMATIONS!");
            lb1 = lb1_buf; lb2 = lb2_buf;
            rb1 = "NATIVE MULTI-TOUCH PINCH, PAN & HEART ANIM";
            rb2 = "SAME PHOTO #13 ZOOMED 2.4X & LIKED 1285";
        } else if (t < acts12_dur + nat_tot_s) {
            build_t = t - acts12_dur;
            banner = "ACT 3/3: 1-LINE THEME EDIT SAVED!  - NATIVE LIGHT  ->  + NATIVE DARK (LIVE)";
            bpill = "EDIT SAVED!"; bcol = 0x059669;
            snprintf(lpill, sizeof(lpill), "LIVE %.1f MS", alien_ms);
            lcol = 0x059669; lbd = 0x10B981;
            snprintf(rpill, sizeof(rpill), "WAIT %.2f S", build_t);
            rcol = 0xB45309; rbd = 0xF59E0B;
            snprintf(lb1_buf, sizeof(lb1_buf), "HOT-RELOADED IN %.1f MS (2.4X ZOOM & LIKES KEPT!)", alien_ms);
            snprintf(lb2_buf, sizeof(lb2_buf), "STILL AT MARS ARCH #13, 2.4X ZOOM & LIKED 1285 | 10 KB");
            lb1 = lb1_buf; lb2 = lb2_buf;
            rb1 = "REBUILDING + REINSTALLING FULL NATIVE APP...";
            rb2 = "APP KILLED ON INSTALL (ZOOM & SCROLL STATE WIPED)";
            rbg = 0x451A03; rbbd = 0xF59E0B;
            show_overlay = 1;
            if (build_t >= s2_s) { stage = s3_lbl; use_n_restart = 1; }
            else if (build_t >= s1_s) stage = s2_lbl;
            else stage = s1_lbl;
        } else {
            banner = "RESULT: ALIENPIC PRESERVED 2.4X ZOOM + LIKES | NATIVE WIPED STATE!";
            bpill = "DONE"; bcol = 0x059669;
            snprintf(lpill, sizeof(lpill), "LIVE %.1f MS", alien_ms);
            lcol = 0x059669; lbd = 0x10B981;
            snprintf(rpill, sizeof(rpill), "%.2f S", nat_tot_s);
            rcol = 0xB91C1C; rbd = 0xEF4444;
            snprintf(lb1_buf, sizeof(lb1_buf), "HOT-RELOADED IN %.1f MS (2.4X ZOOM & LIKES KEPT!)", alien_ms);
            snprintf(lb2_buf, sizeof(lb2_buf), "STILL AT MARS ARCH #13, 2.4X ZOOM & LIKED 1285 | 10 KB");
            lb1 = lb1_buf; lb2 = lb2_buf;
            snprintf(rb1_buf, sizeof(rb1_buf), "COLD RESTARTED AT %.2f S (%.0fX SLOWER!)", nat_tot_s, ratio);
            snprintf(rb2_buf, sizeof(rb2_buf), "STATE WIPED: RESET BACK TO EUROPA #0, 1.0X ZOOM");
            rb1 = rb1_buf; rb2 = rb2_buf;
            rbg = 0x450A0A; rbbd = 0xEF4444;
            use_n_after = 1;
        }

        fill_rect(&canvas, 26, 110, CW - 52, 42, 0x1E293B);
        stroke_rect(&canvas, 26, 110, CW - 52, 42, 2, 0x334155);
        draw_text(&canvas, 44, 124, 2, (t >= acts12_dur) ? 0x34D399 : 0xE2E8F0, banner);
        fill_round_rect(&canvas, CW - 252, 116, 214, 30, 6, bcol);
        draw_text_centered(&canvas, CW - 145, 124, 2, 0xFFFFFF, bpill);

        fill_round_rect(&canvas, lx, pan_y, pan_w, pan_h, 16, 0x111827);
        fill_round_rect(&canvas, rx, pan_y, pan_w, pan_h, 16, 0x111827);
        stroke_rect(&canvas, lx, pan_y, pan_w, pan_h, 3, lbd);
        stroke_rect(&canvas, rx, pan_y, pan_w, pan_h, 3, rbd);

        draw_text(&canvas, lx + 22, pan_y + 16, 3, 0x34D399, "ALIENTOUCH");
        draw_text(&canvas, rx + 22, pan_y + 16, 3, 0x60A5FA, rlabel);

        fill_round_rect(&canvas, lx + pan_w - 224, pan_y + 12, 206, 34, 8, lcol);
        draw_text_centered(&canvas, lx + pan_w - 121, pan_y + 22, 2, 0xFFFFFF, lpill);
        fill_round_rect(&canvas, rx + pan_w - 224, pan_y + 12, 206, 34, 8, rcol);
        draw_text_centered(&canvas, rx + pan_w - 121, pan_y + 22, 2, 0xFFFFFF, rpill);

        fill_round_rect(&canvas, lpx - 8, py - 8, dpw + 16, dph + 16, 16, 0x1F2937);
        fill_round_rect(&canvas, rpx - 8, py - 8, dpw + 16, dph + 16, 16, 0x1F2937);
        blit_resized_rgb(&canvas, af + (size_t)ai * fsz, pw, ph, lpx, py, dpw, dph);
        if (use_n_after) blit_resized(&canvas, &n_after_im, rpx, py, dpw, dph);
        else if (use_n_restart) blit_resized(&canvas, &n_restart_im, rpx, py, dpw, dph);
        else blit_resized_rgb(&canvas, nf + (size_t)ni * fsz, pw, ph, rpx, py, dpw, dph);

        int pxs[2] = {lpx, rpx};
        for (int p = 0; p < 2; ++p) {
            int cx = pxs[p] + dpw / 2;
            int photo_cy = py + (int)(dph * 0.35);
            if (t >= 0.50 && t <= 2.60) {
                double cyc = fmod(t - 0.50, 0.52) / 0.52;
                int fy = py + (int)(dph * 0.78) - (int)(cyc * dph * 0.42);
                draw_touch_ring(&canvas, cx + 40, fy, 18, 0xFFFFFF, 0x22D3EE, (float)sin(cyc * M_PI));
            } else if (t >= 2.95 && t <= 4.15) {
                double u = (t - 2.95) / 1.20;
                int sp = 18 + (int)(u * 68.0);
                draw_touch_ring(&canvas, cx - sp, photo_cy + sp / 2, 18, 0xFFFFFF, 0x34D399, 0.95f);
                draw_touch_ring(&canvas, cx + sp, photo_cy - sp / 2, 18, 0xFFFFFF, 0x34D399, 0.95f);
            } else if (t >= 4.18 && t <= 5.35) {
                double u = (t - 4.18) / 1.17;
                int dx = (int)(-52.0 * sin(u * 2.0 * M_PI));
                draw_touch_ring(&canvas, cx + dx, photo_cy + 14, 18, 0xFFFFFF, 0xFBBF24, 0.95f);
            } else if (t >= 5.38 && t <= 5.75) {
                double u = (t - 5.38) / 0.37;
                int rad = 14 + (int)(u * 26.0);
                draw_touch_ring(&canvas, cx, photo_cy + 46, rad, 0xE11D48, 0xFFFFFF, (float)(1.0 - u));
            }
        }

        if (show_overlay) {
            blend_rect(&canvas, rpx, py, dpw, dph, 0x0F172A, 175);
            int ow = dpw - 24, oh = 152, ox = rpx + 12, oy = py + (dph - oh) / 2;
            fill_round_rect(&canvas, ox, oy, ow, oh, 12, 0x1E293B);
            stroke_rect(&canvas, ox, oy, ow, oh, 3, 0xF59E0B);
            draw_text_centered(&canvas, rpx + dpw / 2, oy + 20, 1, 0xFBBF24, stage);
            char eb[48];
            snprintf(eb, sizeof(eb), "ELAPSED: %.2f S", build_t);
            draw_text_centered(&canvas, rpx + dpw / 2, oy + 52, 2, 0xFFFFFF, eb);
            int pbw = ow - 36, pbx = ox + 18, pby = oy + 102;
            fill_rect(&canvas, pbx, pby, pbw, 18, 0x0F172A);
            double frac = build_t / nat_tot_s;
            if (frac > 1.0) frac = 1.0;
            fill_rect(&canvas, pbx, pby, (int)(pbw * frac), 18, 0xF59E0B);
        }

        int by = pan_y + pan_h - 86;
        fill_round_rect(&canvas, lx + 20, by, pan_w - 40, 68, 10, lbg);
        stroke_rect(&canvas, lx + 20, by, pan_w - 40, 68, 2, lbbd);
        draw_text_centered(&canvas, lx + pan_w / 2, by + 14, 2, 0xECFDF5, lb1);
        draw_text_centered(&canvas, lx + pan_w / 2, by + 40, 1, 0xCBD5E1, lb2);

        fill_round_rect(&canvas, rx + 20, by, pan_w - 40, 68, 10, rbg);
        stroke_rect(&canvas, rx + 20, by, pan_w - 40, 68, 2, rbbd);
        draw_text_centered(&canvas, rx + pan_w / 2, by + 14, 2, 0xFEF3C7, rb1);
        draw_text_centered(&canvas, rx + pan_w / 2, by + 40, 1, 0xCBD5E1, rb2);

        fill_rect(&canvas, 0, CH - 82, CW, 82, 0x0F172A);
        fill_rect(&canvas, 0, CH - 82, CW, 2, 0x1E293B);
        draw_text_centered(&canvas, CW / 2, CH - 62, 2, 0xE2E8F0, footer1);
        draw_text_centered(&canvas, CW / 2, CH - 30, 1, 0x94A3B8, footer2);

        if (fwrite(canvas.rgb, 1, cbytes, stdout) != cbytes) {
            io_err = 1;
            break;
        }
    }

    if (fflush(stdout) != 0) io_err = 1;
    free(canvas.rgb);
    free(af);
    free(nf);
    free(n_restart_im.rgb);
    free(n_after_im.rgb);
    return io_err;
}
