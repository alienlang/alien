/* bench/mobile/render_iteration_gif.c
 * Zero-dependency (C11 + zlib + libm) side-by-side 1:1 real-time iteration GIF
 * renderer for Alien-Mobile vs Native Android 15 / Native SwiftUI (iOS).
 *
 * Reads verified JSON timings + real device PNG screenshots via CLI flags,
 * composites a synchronized dark-mode side-by-side comparison frame-by-frame,
 * and encodes a compact dirty-rect delta GIF89a animation.
 *
 * Usage:
 *   render_iteration_gif --platform <ios|android> \
 *     --timings <timings.json> --frames-dir <dir> --out <output.gif>
 */
#include <ctype.h>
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

/* --- Minimal robust PNG decoder (8-bit RGB/RGBA/Gray, non-interlaced) --- */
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

static int load_png(const char *path, Image *out) {
    FILE *f = fopen(path, "rb");
    if (!f) { fprintf(stderr, "render_iteration_gif: cannot open %s\n", path); return -1; }
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return -1; }
    long fsz = ftell(f);
    if (fsz < 33 || fseek(f, 0, SEEK_SET) != 0) { fclose(f); return -1; }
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
        pos += 12 + len;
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

/* --- Strict flat/nested JSON numeric field extractor --- */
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
    for (const char *p = start; p + plen < end; ++p) {
        if (memcmp(p, pat, plen) == 0) {
            const char *q = p + plen;
            while (q < end && isspace((unsigned char)*q)) q++;
            if (q >= end || *q != ':') continue;
            q++;
            while (q < end && isspace((unsigned char)*q)) q++;
            char *ep = NULL;
            double v = strtod(q, &ep);
            if (ep && ep > q && isfinite(v)) { *out = v; return 0; }
        }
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

/* --- 256-color palette + 32^3 quantization LUT --- */
static uint8_t g_pal[256 * 3];
static uint8_t g_lut[32768];
static const uint32_t g_brand[40] = {
    0x0B1120, 0x0F172A, 0x1E293B, 0x334155, 0x475569, 0x64748B, 0x94A3B8, 0xCBD5E1,
    0xE2E8F0, 0xF1F5F9, 0xF8FAFC, 0xFFFFFF, 0x000000, 0x111827, 0x1F2937, 0x374151,
    0x1D4ED8, 0x2563EB, 0x3B82F6, 0x60A5FA, 0xDBEAFE, 0xEFF6FF,
    0x047857, 0x059669, 0x10B981, 0x34D399, 0x6EE7B7, 0xD1FAE5, 0xECFDF5,
    0xB45309, 0xD97706, 0xF59E0B, 0xFBBF24, 0xFEF3C7,
    0xB91C1C, 0xDC2626, 0xEF4444, 0xF87171, 0xFEE2E2, 0x064E3B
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
    if (g->bitcnt > 0) { g->sub[g->sub_len++] = (uint8_t)(g->bitbuf & 0xFF); }
    gb_flush(g);
    fputc(0, g->f);
}

static void u16le(FILE *f, uint16_t v) { fputc(v & 0xFF, f); fputc((v >> 8) & 0xFF, f); }

static void gif_header(FILE *f, int w, int h) {
    fwrite("GIF89a", 1, 6, f);
    u16le(f, (uint16_t)w); u16le(f, (uint16_t)h);
    fputc(0xF7, f); fputc(0, f); fputc(0, f);
    fwrite(g_pal, 1, 768, f);
    static const uint8_t netscape[19] = {
        0x21,0xFF,0x0B,'N','E','T','S','C','A','P','E','2','.','0',0x03,0x01,0x00,0x00,0x00
    };
    fwrite(netscape, 1, 19, f);
}

#define HT_SIZE 16384
static uint32_t ht_key[HT_SIZE];
static uint16_t ht_val[HT_SIZE];

static void gif_rect_frame(FILE *f, const uint8_t *full, int fw, int rx, int ry, int rw, int rh, int delay_cs) {
    /* Disposal=1 (do not dispose), no transparency */
    uint8_t gce[8] = {0x21, 0xF9, 0x04, 0x04, (uint8_t)(delay_cs & 0xFF),
                      (uint8_t)((delay_cs >> 8) & 0xFF), 0x00, 0x00};
    fwrite(gce, 1, 8, f);
    fputc(0x2C, f);
    u16le(f, (uint16_t)rx); u16le(f, (uint16_t)ry);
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
        const uint8_t *row = full + (size_t)(ry + j) * fw + rx;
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

/* --- Demo specification & frame composition --- */
typedef struct {
    char title[128], subtitle[160];
    char left_label[48], right_label[48];
    char alien_done_badge[96], alien_sub_badge[96];
    char native_done_badge[96], native_sub_badge[96];
    char footer_line1[160], footer_line2[160];
    char stage1_label[64], stage2_label[64], stage3_label[64];
    double alien_done_s, alien_tap6_s;
    double native_stage1_end, native_stage2_end, native_total_s;
    Image a_before, a_after, a_tap6;
    Image n_before, n_restart, n_after;
} DemoSpec;

static void render_frame(Image *canvas, const DemoSpec *d, double t_s) {
    const int W = canvas->w, H = canvas->h;
    fill_rect(canvas, 0, 0, W, H, 0x0B1120);

    fill_rect(canvas, 0, 0, W, 64, 0x0F172A);
    fill_rect(canvas, 0, 64, W, 2, 0x1E293B);
    draw_text_centered(canvas, W / 2, 14, 2, 0xFFFFFF, d->title);
    draw_text_centered(canvas, W / 2, 40, 1, 0x94A3B8, d->subtitle);

    fill_rect(canvas, 20, 74, W - 40, 28, 0x1E293B);
    stroke_rect(canvas, 20, 74, W - 40, 28, 1, 0x334155);
    if (t_s < 0.0) {
        draw_text(canvas, 34, 84, 1, 0x94A3B8, "1-LINE UI EDIT READY:  BLUE V1 (#1D4ED8)  ->  EMERALD V2 (#059669)");
        fill_round_rect(canvas, W - 156, 78, 128, 20, 4, 0x334155);
        draw_text_centered(canvas, W - 92, 84, 1, 0xF8FAFC, "SAVING SOON...");
    } else {
        draw_text(canvas, 34, 84, 1, 0xF87171, "- V1 (BLUE) #1D4ED8");
        draw_text(canvas, 224, 84, 1, 0x94A3B8, "->");
        draw_text(canvas, 252, 84, 1, 0x34D399, "+ V2 (LIVE) #059669");
        fill_round_rect(canvas, W - 156, 78, 128, 20, 4, 0x059669);
        draw_text_centered(canvas, W - 92, 84, 1, 0xFFFFFF, "EDIT SAVED!");
    }

    int pan_w = 404, pan_y = 112, pan_h = 524;
    int lx = 20, rx = W - 20 - pan_w;
    fill_round_rect(canvas, lx, pan_y, pan_w, pan_h, 12, 0x111827);
    fill_round_rect(canvas, rx, pan_y, pan_w, pan_h, 12, 0x111827);

    int alien_done = (t_s >= d->alien_done_s);
    int native_done = (t_s >= d->native_total_s);

    stroke_rect(canvas, lx, pan_y, pan_w, pan_h, 2, alien_done ? 0x10B981 : 0x334155);
    stroke_rect(canvas, rx, pan_y, pan_w, pan_h, 2,
                native_done ? 0xEF4444 : (t_s >= 0.0 ? 0xF59E0B : 0x334155));

    draw_text(canvas, lx + 14, pan_y + 12, 2, 0x34D399, d->left_label);
    draw_text(canvas, rx + 14, pan_y + 12, 2, 0x60A5FA, d->right_label);

    char tbuf[64];
    double lt = (t_s < 0.0) ? 0.0 : (alien_done ? d->alien_done_s : t_s);
    if (alien_done) snprintf(tbuf, sizeof(tbuf), "%.1f MS", d->alien_done_s * 1000.0);
    else snprintf(tbuf, sizeof(tbuf), "%.2f S", lt);
    fill_round_rect(canvas, lx + pan_w - 118, pan_y + 8, 106, 24, 6, alien_done ? 0x059669 : 0x1E293B);
    draw_text_centered(canvas, lx + pan_w - 65, pan_y + 13, 2, 0xFFFFFF, tbuf);

    double rt = (t_s < 0.0) ? 0.0 : (native_done ? d->native_total_s : t_s);
    snprintf(tbuf, sizeof(tbuf), "%.2f S", rt);
    fill_round_rect(canvas, rx + pan_w - 118, pan_y + 8, 106, 24, 6,
                    native_done ? 0xB91C1C : (t_s >= 0.0 ? 0xB45309 : 0x1E293B));
    draw_text_centered(canvas, rx + pan_w - 65, pan_y + 13, 2, 0xFFFFFF, tbuf);

    int box_h = 416;
    int phone_w = (int)round((double)box_h * d->a_before.w / d->a_before.h);
    if (phone_w > 340) {
        phone_w = 340;
        box_h = (int)round((double)phone_w * d->a_before.h / d->a_before.w);
    }
    int py = pan_y + 42 + (416 - box_h) / 2;
    int lpx = lx + (pan_w - phone_w) / 2;
    int rpx = rx + (pan_w - phone_w) / 2;

    fill_round_rect(canvas, lpx - 6, py - 6, phone_w + 12, box_h + 12, 12, 0x1F2937);
    fill_round_rect(canvas, rpx - 6, py - 6, phone_w + 12, box_h + 12, 12, 0x1F2937);

    const Image *limg = (t_s >= d->alien_tap6_s) ? &d->a_tap6 : (alien_done ? &d->a_after : &d->a_before);
    const Image *rimg = native_done ? &d->n_after : (t_s >= d->native_stage2_end ? &d->n_restart : &d->n_before);
    blit_resized(canvas, limg, lpx, py, phone_w, box_h);
    blit_resized(canvas, rimg, rpx, py, phone_w, box_h);

    if (t_s >= 0.0 && !native_done) {
        blend_rect(canvas, rpx, py, phone_w, box_h, 0x0F172A, 175);
        int ow = phone_w - 24, oh = 96;
        int ox = rpx + 12, oy = py + (box_h - oh) / 2;
        fill_round_rect(canvas, ox, oy, ow, oh, 8, 0x1E293B);
        stroke_rect(canvas, ox, oy, ow, oh, 2, 0xF59E0B);
        const char *st = (t_s >= d->native_stage2_end) ? d->stage3_label :
                         (t_s >= d->native_stage1_end) ? d->stage2_label : d->stage1_label;
        draw_text_centered(canvas, rpx + phone_w / 2, oy + 14, 1, 0xFBBF24, st);
        snprintf(tbuf, sizeof(tbuf), "ELAPSED: %.2f S", t_s);
        draw_text_centered(canvas, rpx + phone_w / 2, oy + 32, 2, 0xFFFFFF, tbuf);
        int pbw = ow - 28, pbx = ox + 14, pby = oy + 62;
        fill_rect(canvas, pbx, pby, pbw, 12, 0x0F172A);
        double frac = t_s / d->native_total_s;
        if (frac > 1.0) frac = 1.0;
        fill_rect(canvas, pbx, pby, (int)(pbw * frac), 12, 0xF59E0B);
    }

    int by = pan_y + pan_h - 54;
    if (t_s < 0.0) {
        fill_round_rect(canvas, lx + 14, by, pan_w - 28, 42, 6, 0x1E293B);
        draw_text_centered(canvas, lx + pan_w / 2, by + 9, 1, 0xCBD5E1, "V1 RUNNING: LIKES=5, SCROLLED TO PULSE #8");
        draw_text_centered(canvas, lx + pan_w / 2, by + 24, 1, 0x94A3B8, "WAITING FOR 1-LINE EDIT...");
        fill_round_rect(canvas, rx + 14, by, pan_w - 28, 42, 6, 0x1E293B);
        draw_text_centered(canvas, rx + pan_w / 2, by + 9, 1, 0xCBD5E1, "V1 RUNNING: LIKES=5, SCROLLED TO PULSE #8");
        draw_text_centered(canvas, rx + pan_w / 2, by + 24, 1, 0x94A3B8, "WAITING FOR 1-LINE EDIT...");
    } else {
        fill_round_rect(canvas, lx + 14, by, pan_w - 28, 42, 6, 0x064E3B);
        stroke_rect(canvas, lx + 14, by, pan_w - 28, 42, 1, 0x10B981);
        draw_text_centered(canvas, lx + pan_w / 2, by + 8, 1, 0x6EE7B7,
            (t_s >= d->alien_tap6_s) ? "LIVE & INTERACTIVE: TAPPED +1 -> LIKES: 6!" : d->alien_done_badge);
        draw_text_centered(canvas, lx + pan_w / 2, by + 24, 1, 0xECFDF5,
            (t_s >= d->alien_tap6_s) ? "SCROLL AT PULSE #8 KEPT | LIVE STATE INTACT" : d->alien_sub_badge);

        if (!native_done) {
            fill_round_rect(canvas, rx + 14, by, pan_w - 28, 42, 6, 0x451A03);
            stroke_rect(canvas, rx + 14, by, pan_w - 28, 42, 1, 0xF59E0B);
            draw_text_centered(canvas, rx + pan_w / 2, by + 8, 1, 0xFBBF24, "REBUILDING + REINSTALLING FULL APP...");
            draw_text_centered(canvas, rx + pan_w / 2, by + 24, 1, 0xFEF3C7, "APP KILLED ON INSTALL (STATE WILL RESET)");
        } else {
            fill_round_rect(canvas, rx + 14, by, pan_w - 28, 42, 6, 0x450A0A);
            stroke_rect(canvas, rx + 14, by, pan_w - 28, 42, 1, 0xEF4444);
            draw_text_centered(canvas, rx + pan_w / 2, by + 8, 1, 0xF87171, d->native_done_badge);
            draw_text_centered(canvas, rx + pan_w / 2, by + 24, 1, 0xFEE2E2, d->native_sub_badge);
        }
    }

    fill_rect(canvas, 0, H - 52, W, 52, 0x0F172A);
    fill_rect(canvas, 0, H - 52, W, 2, 0x1E293B);
    draw_text_centered(canvas, W / 2, H - 40, 1, 0xE2E8F0, d->footer_line1);
    draw_text_centered(canvas, W / 2, H - 22, 1, 0x94A3B8, d->footer_line2);
}

static int load_frame_set(DemoSpec *d, const char *dir, const char *p1, const char *p2,
                          const char *p3, const char *p4, const char *p5, const char *p6) {
    char path[1024];
    const char *names[6] = {p1, p2, p3, p4, p5, p6};
    Image *imgs[6] = {&d->a_before, &d->a_after, &d->a_tap6, &d->n_before, &d->n_restart, &d->n_after};
    for (int i = 0; i < 6; ++i) {
        int n = snprintf(path, sizeof(path), "%s/%s", dir, names[i]);
        if (n < 0 || n >= (int)sizeof(path) || load_png(path, imgs[i]) != 0) {
            for (int j = 0; j < i; ++j) free_image(imgs[j]);
            return -1;
        }
    }
    return 0;
}

static int build_spec_from_json(DemoSpec *d, const char *platform, const char *json_path, const char *dir) {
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
    d->alien_done_s = edit_ms / 1000.0;
    snprintf(d->left_label, sizeof(d->left_label), "ALIEN HOT RELOAD");
    snprintf(d->alien_done_badge, sizeof(d->alien_done_badge),
             "HOT-RELOADED IN %.1f MS (STATE PRESERVED!)", edit_ms);
    snprintf(d->alien_sub_badge, sizeof(d->alien_sub_badge),
             "LIKES: 5 & PULSE #8 KEPT | %.0f B .AMBC", ambc_b);

    int rc = -1;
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
            snprintf(d->title, sizeof(d->title), "ALIEN-MOBILE VS NATIVE ANDROID 15");
            snprintf(d->subtitle, sizeof(d->subtitle),
                     "LIVE 1-LINE EDIT ON ANDROID 15 CUTTLEFISH (SDK 35) | 1:1 REAL-TIME PLAYBACK");
            snprintf(d->right_label, sizeof(d->right_label), "NATIVE ANDROID");
            snprintf(d->native_done_badge, sizeof(d->native_done_badge),
                     "COLD RESTARTED AT %.2f S (%.0fX SLOWER!)", tot / 1000.0, ratio);
            snprintf(d->native_sub_badge, sizeof(d->native_sub_badge),
                     "STATE WIPED: LIKES RESET TO 0, SCROLL TO #0");
            snprintf(d->footer_line1, sizeof(d->footer_line1),
                     "ALIEN: %.1f MS COMPILE + %.1f MS LIVE APPLY = %.1f MS (%.0f MS OVER ADB)",
                     compile_ms, apply_ms, edit_ms, adb_tot);
            snprintf(d->footer_line2, sizeof(d->footer_line2),
                     "NATIVE DIRECT SDK (NO GRADLE!): JAVAC %.2fS + D8 %.2fS + SIGN %.2fS + LAUNCH %.2fS = %.2fS",
                     javac / 1000.0, d8 / 1000.0, sign / 1000.0, (inst + launch) / 1000.0, tot / 1000.0);
            snprintf(d->stage1_label, sizeof(d->stage1_label), "1/3 COMPILING JAVAC...");
            snprintf(d->stage2_label, sizeof(d->stage2_label), "2/3 DEXING D8 + SIGNING APK...");
            snprintf(d->stage3_label, sizeof(d->stage3_label), "3/3 ADB INSTALL + COLD LAUNCH...");
            d->native_stage1_end = javac / 1000.0;
            d->native_stage2_end = build_only / 1000.0;
            d->native_total_s = tot / 1000.0;
            d->alien_tap6_s = fmin(1.80, d->native_total_s * 0.40);
            rc = load_frame_set(d, dir, "alien_before.png", "alien_after.png", "alien_after_tap.png",
                                "native_before.png", "native_restarting.png", "native_after.png");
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
            snprintf(d->title, sizeof(d->title), "ALIEN-MOBILE VS NATIVE SWIFTUI (IOS 26.2)");
            snprintf(d->subtitle, sizeof(d->subtitle),
                     "LIVE 1-LINE EDIT ON IPHONE 17 PRO M1 SIMULATOR | 1:1 REAL-TIME PLAYBACK");
            snprintf(d->right_label, sizeof(d->right_label), "NATIVE SWIFTUI");
            snprintf(d->native_done_badge, sizeof(d->native_done_badge),
                     "COLD RESTARTED AT %.2f S (%.0fX SLOWER!)", tot / 1000.0, ratio);
            snprintf(d->native_sub_badge, sizeof(d->native_sub_badge),
                     "STATE WIPED: LIKES RESET TO 0, SCROLL TO #0");
            snprintf(d->footer_line1, sizeof(d->footer_line1),
                     "ALIEN: %.1f MS COMPILE + %.1f MS LIVE UIKIT APPLY = %.1f MS (%.0f MS FILE WATCH)",
                     compile_ms, apply_ms, edit_ms, poll_ms);
            snprintf(d->footer_line2, sizeof(d->footer_line2),
                     "SWIFTUI DIRECT SWIFTC (WARM CACHE, NO XCODE!): %.2fS COMPILE + %.2fS INSTALL + %.2fS LAUNCH = %.2fS",
                     swiftc / 1000.0, inst / 1000.0, launch / 1000.0, tot / 1000.0);
            snprintf(d->stage1_label, sizeof(d->stage1_label), "1/3 COMPILING SWIFTC (WARM)...");
            snprintf(d->stage2_label, sizeof(d->stage2_label), "2/3 SIMCTL INSTALL APP...");
            snprintf(d->stage3_label, sizeof(d->stage3_label), "3/3 COLD LAUNCHING SWIFTUI...");
            d->native_stage1_end = swiftc / 1000.0;
            d->native_stage2_end = (swiftc + inst) / 1000.0;
            d->native_total_s = tot / 1000.0;
            d->alien_tap6_s = fmin(1.00, d->native_total_s * 0.45);
            rc = load_frame_set(d, dir, "ios_alien_before.png", "ios_alien_after.png", "ios_alien_after_tap.png",
                                "ios_swiftui_before.png", "ios_swiftui_restarting.png", "ios_swiftui_after.png");
        }
    } else {
        fprintf(stderr, "render_iteration_gif: unknown platform '%s' (expected ios or android)\n", platform);
    }
    free(json);
    return rc;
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

    /* Frame 0: full canvas pre-edit hold (1.2 s) */
    render_frame(&canvas, d, -0.5);
    quantize(&canvas, cur);
    gif_rect_frame(f, cur, W, 0, 0, W, H, 120);
    memcpy(prev, cur, (size_t)W * H);

    /* Real-time 1:1 playback at 10 fps using dirty-rect deltas */
    double t = 0.05;
    while (t < d->native_total_s) {
        render_frame(&canvas, d, t);
        quantize(&canvas, cur);
        int cs = 10;
        if (t + 0.10 > d->native_total_s) {
            cs = (int)round((d->native_total_s - t) * 100.0);
            if (cs < 2) cs = 2;
        }
        gif_delta_frame(f, cur, prev, W, H, cs);
        t += 0.10;
    }

    /* Final comparison hold (3.0 s) */
    render_frame(&canvas, d, d->native_total_s + 0.5);
    quantize(&canvas, cur);
    gif_delta_frame(f, cur, prev, W, H, 300);

    fputc(0x3B, f);
    int err = ferror(f);
    fclose(f);
    free(canvas.rgb); free(cur); free(prev);
    return err ? -1 : 0;
}

int main(int argc, char **argv) {
    const char *platform = NULL, *timings = NULL, *frames_dir = NULL, *out_path = NULL;
    for (int i = 1; i + 1 < argc; i += 2) {
        if (strcmp(argv[i], "--platform") == 0) platform = argv[i + 1];
        else if (strcmp(argv[i], "--timings") == 0) timings = argv[i + 1];
        else if (strcmp(argv[i], "--frames-dir") == 0) frames_dir = argv[i + 1];
        else if (strcmp(argv[i], "--out") == 0) out_path = argv[i + 1];
    }
    if (!platform || !timings || !frames_dir || !out_path) {
        fprintf(stderr, "Usage: %s --platform <ios|android> --timings <json> --frames-dir <dir> --out <gif>\n",
                argv[0]);
        return 2;
    }
    init_palette();
    DemoSpec spec;
    memset(&spec, 0, sizeof(spec));
    if (build_spec_from_json(&spec, platform, timings, frames_dir) != 0) return 1;
    int rc = write_gif(&spec, out_path);
    free_image(&spec.a_before); free_image(&spec.a_after); free_image(&spec.a_tap6);
    free_image(&spec.n_before); free_image(&spec.n_restart); free_image(&spec.n_after);
    if (rc != 0) return 1;
    printf("[OK] rendered %s (%s)\n", out_path, platform);
    return 0;
}
