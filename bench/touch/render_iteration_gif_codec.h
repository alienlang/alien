/* bench/touch/render_iteration_gif_codec.h -- GIF89a streaming decoder,
 * fractional area resampler, and unified 255-color median-cut + Lloyd
 * quantizer split out from render_iteration_gif.c (<=2,000 LOC cap). */
#ifndef ALIEN_RENDER_ITERATION_GIF_CODEC_H
#define ALIEN_RENDER_ITERATION_GIF_CODEC_H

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
    memset(prefix, 0, sizeof(prefix));
    memset(suffix, 0, sizeof(suffix));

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
                if (bsz != 4 || (size_t)bsz > dec->size - dec->pos) return -1;
                {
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
    if (n <= 0) {
        free(entries);
        return -1;
    }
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
        if (canvas->w > 48) fill_rect(canvas, 24, mid - 1, canvas->w - 48, 2, 0x475569);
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
    int err_dec = 0;
    for (int64_t t_cs = 0; t_cs < total_cs; ) {
        int64_t rem = total_cs - t_cs;
        int64_t delay64 = (dt_cs <= rem) ? dt_cs : rem;
        int delay = (int)delay64;
        int top_want_final = (t_cs + delay64 >= top_total_cs);
        int bot_want_final = (t_cs + delay64 >= bot_total_cs);

        while (!top_done && (top_want_final || top_end_cs <= t_cs)) {
            int r = gif_dec_next_frame(&top);
            if (r == 1) top_end_cs += (top.cur_delay_cs > 0 ? (int64_t)top.cur_delay_cs : 2);
            else if (r < 0) { err_dec = 1; top_done = 1; break; }
            else { top_done = 1; break; }
        }
        while (!bot_done && (bot_want_final || bot_end_cs <= t_cs)) {
            int r = gif_dec_next_frame(&bot);
            if (r == 1) bot_end_cs += (bot.cur_delay_cs > 0 ? (int64_t)bot.cur_delay_cs : 2);
            else if (r < 0) { err_dec = 1; bot_done = 1; break; }
            else { bot_done = 1; break; }
        }
        if (err_dec) break;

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
    int err = ferror(f) || err_dec;
    if (fclose(f) != 0) err = 1;

    free(canvas.rgb); free(cur); free(prev); free(delta_buf); free(qc);
    gif_dec_close(&top); gif_dec_close(&bot);
    if (err) return -1;

    printf("[OK] combined %s (%dx%d, %lld frames, %.2f s, %d colors, %ld bytes)\n",
           out_path, out_w, out_h, (long long)out_frames, (double)out_total_cs / 100.0, ncolors, out_bytes);
    return 0;
}


#endif /* ALIEN_RENDER_ITERATION_GIF_CODEC_H */
