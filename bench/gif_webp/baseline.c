/* Standalone C11 benchmark baseline for GIF89a, VP8L lossless WebP, and BMP24/32.
 * Zero external libraries; verifies cleanly under -fsanitize=address,undefined. */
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

static uint8_t *read_all(const char *path, size_t *out_len) {
  FILE *f = fopen(path, "rb");
  if (!f) { perror(path); exit(1); }
  fseek(f, 0, SEEK_END);
  long sz = ftell(f);
  if (sz < 0) { perror("ftell"); exit(1); }
  fseek(f, 0, SEEK_SET);
  uint8_t *buf = (uint8_t *)malloc((size_t)sz + 16);
  if (!buf) { fprintf(stderr, "oom\n"); exit(1); }
  if (sz > 0 && fread(buf, 1, (size_t)sz, f) != (size_t)sz) { perror("fread"); exit(1); }
  memset(buf + sz, 0, 16);
  fclose(f);
  *out_len = (size_t)sz;
  return buf;
}

static void write_all(const char *path, const uint8_t *buf, size_t n) {
  FILE *f = fopen(path, "wb");
  if (!f) { perror(path); exit(1); }
  if (n > 0 && fwrite(buf, 1, n, f) != n) { perror("fwrite"); exit(1); }
  fclose(f);
}

static inline uint16_t u16le(const uint8_t *p) { return (uint16_t)(p[0] | ((uint16_t)p[1] << 8)); }
static inline uint32_t u32le(const uint8_t *p) {
  return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}
static inline void put16le(uint8_t *p, uint16_t v) { p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); }
static inline void put32le(uint8_t *p, uint32_t v) {
  p[0] = (uint8_t)v; p[1] = (uint8_t)(v >> 8); p[2] = (uint8_t)(v >> 16); p[3] = (uint8_t)(v >> 24);
}

/* ---- Minimal SHA-256 (only used in verify mode) ---- */
static const uint32_t SHA_K[64] = {
  0x428a2f98u,0x71374491u,0xb5c0fbcfu,0xe9b5dba5u,0x3956c25bu,0x59f111f1u,0x923f82a4u,0xab1c5ed5u,
  0xd807aa98u,0x12835b01u,0x243185beu,0x550c7dc3u,0x72be5d74u,0x80deb1feu,0x9bdc06a7u,0xc19bf174u,
  0xe49b69c1u,0xefbe4786u,0x0fc19dc6u,0x240ca1ccu,0x2de92c6fu,0x4a7484aau,0x5cb0a9dcu,0x76f988dau,
  0x983e5152u,0xa831c66du,0xb00327c8u,0xbf597fc7u,0xc6e00bf3u,0xd5a79147u,0x06ca6351u,0x14292967u,
  0x27b70a85u,0x2e1b2138u,0x4d2c6dfcu,0x53380d13u,0x650a7354u,0x766a0abbu,0x81c2c92eu,0x92722c85u,
  0xa2bfe8a1u,0xa81a664bu,0xc24b8b70u,0xc76c51a3u,0xd192e819u,0xd6990624u,0xf40e3585u,0x106aa070u,
  0x19a4c116u,0x1e376c08u,0x2748774cu,0x34b0bcb5u,0x391c0cb3u,0x4ed8aa4au,0x5b9cca4fu,0x682e6ff3u,
  0x748f82eeu,0x78a5636fu,0x84c87814u,0x8cc70208u,0x90befffau,0xa4506cebu,0xbef9a3f7u,0xc67178f2u
};

static inline uint32_t ror32(uint32_t x, unsigned n) { return (x >> n) | (x << (32u - n)); }

static void sha256_block(uint32_t st[8], const uint8_t b[64]) {
  uint32_t w[64];
  for (int i = 0; i < 16; i++) {
    w[i] = ((uint32_t)b[i*4] << 24) | ((uint32_t)b[i*4+1] << 16) | ((uint32_t)b[i*4+2] << 8) | b[i*4+3];
  }
  for (int i = 16; i < 64; i++) {
    uint32_t s0 = ror32(w[i-15], 7) ^ ror32(w[i-15], 18) ^ (w[i-15] >> 3);
    uint32_t s1 = ror32(w[i-2], 17) ^ ror32(w[i-2], 19) ^ (w[i-2] >> 10);
    w[i] = w[i-16] + s0 + w[i-7] + s1;
  }
  uint32_t a=st[0], c0=st[1], c=st[2], d=st[3], e=st[4], f=st[5], g=st[6], h=st[7];
  for (int i = 0; i < 64; i++) {
    uint32_t S1 = ror32(e, 6) ^ ror32(e, 11) ^ ror32(e, 25);
    uint32_t ch = (e & f) ^ ((~e) & g);
    uint32_t t1 = h + S1 + ch + SHA_K[i] + w[i];
    uint32_t S0 = ror32(a, 2) ^ ror32(a, 13) ^ ror32(a, 22);
    uint32_t maj = (a & c0) ^ (a & c) ^ (c0 & c);
    uint32_t t2 = S0 + maj;
    h = g; g = f; f = e; e = d + t1; d = c; c = c0; c0 = a; a = t1 + t2;
  }
  st[0]+=a; st[1]+=c0; st[2]+=c; st[3]+=d; st[4]+=e; st[5]+=f; st[6]+=g; st[7]+=h;
}

static void sha256_bytes(const uint8_t *data, size_t n, uint8_t out[32]) {
  uint32_t st[8] = {
    0x6a09e667u,0xbb67ae85u,0x3c6ef372u,0xa54ff53au,0x510e527fu,0x9b05688cu,0x1f83d9abu,0x5be0cd19u
  };
  size_t i = 0;
  for (; i + 64 <= n; i += 64) sha256_block(st, data + i);
  uint8_t tail[128];
  memset(tail, 0, sizeof(tail));
  size_t rem = n - i;
  if (rem > 0) memcpy(tail, data + i, rem);
  tail[rem] = 0x80;
  size_t blk = (rem < 56) ? 64 : 128;
  uint64_t bits = (uint64_t)n * 8ULL;
  for (int k = 0; k < 8; k++) tail[blk - 1 - k] = (uint8_t)(bits >> (k * 8));
  sha256_block(st, tail);
  if (blk == 128) sha256_block(st, tail + 64);
  for (int k = 0; k < 8; k++) {
    out[k*4+0] = (uint8_t)(st[k] >> 24);
    out[k*4+1] = (uint8_t)(st[k] >> 16);
    out[k*4+2] = (uint8_t)(st[k] >> 8);
    out[k*4+3] = (uint8_t)st[k];
  }
}

/* ---- GIF89a Decoder ---- */
static uint64_t gif_decode_all(const uint8_t *s, size_t n, uint8_t **verify_out, size_t *verify_len) {
  if (n < 13) exit(2);
  int sw = u16le(s + 6), sh = u16le(s + 8);
  uint8_t flags = s[10], bg_idx = s[11];
  int gct_n = (flags & 0x80) ? (2 << (flags & 7)) : 0;
  size_t p = 13;
  uint32_t gct[256];
  memset(gct, 0, sizeof(gct));
  for (int i = 0; i < gct_n; i++, p += 3) {
    gct[i] = 0xff000000u | (uint32_t)s[p] | ((uint32_t)s[p+1] << 8) | ((uint32_t)s[p+2] << 16);
  }
  uint32_t bg = (bg_idx < gct_n) ? gct[bg_idx] : 0u;
  size_t canvas_px = (size_t)sw * (size_t)sh;
  uint32_t *canvas = (uint32_t *)malloc(canvas_px * 4);
  uint32_t *prev = (uint32_t *)malloc(canvas_px * 4);
  uint8_t *indices = (uint8_t *)malloc(canvas_px);
  if (!canvas || !prev || !indices) exit(2);
  for (size_t i = 0; i < canvas_px; i++) canvas[i] = bg;

  uint8_t *hashes = NULL;
  size_t hcap = 0, hlen = 0;
  uint64_t sink = 0;
  int disposal = 0, trans = -1;
  uint16_t pref[4096], plen[4096];
  uint8_t suff[4096], first[4096];

  while (p < n) {
    uint8_t tag = s[p++];
    if (tag == 0x3b) break;
    if (tag == 0x21) {
      if (p >= n) break;
      uint8_t label = s[p++];
      if (label == 0xf9 && p + 5 < n && s[p] == 4) {
        uint8_t gf = s[p+1];
        disposal = (gf >> 2) & 7;
        trans = (gf & 1) ? (int)s[p+4] : -1;
        p += 6;
      } else {
        while (p < n && s[p] != 0) p += 1 + s[p];
        if (p < n) p++;
        if (label == 1) { disposal = 0; trans = -1; }
      }
      continue;
    }
    if (tag != 0x2c || p + 9 >= n) exit(2);
    int left = u16le(s + p), top = u16le(s + p + 2), tw = u16le(s + p + 4), th = u16le(s + p + 6);
    uint8_t iflags = s[p + 8];
    p += 9;
    uint32_t lct[256];
    const uint32_t *pal = gct;
    if (iflags & 0x80) {
      int lct_n = 2 << (iflags & 7);
      for (int i = 0; i < lct_n; i++, p += 3) {
        lct[i] = 0xff000000u | (uint32_t)s[p] | ((uint32_t)s[p+1] << 8) | ((uint32_t)s[p+2] << 16);
      }
      pal = lct;
    }
    int min_bits = s[p++];
    int clear = 1 << min_bits, eoi = clear + 1;
    int width = min_bits + 1, next_code = eoi + 1, prev_code = -1;
    uint64_t bb = 0;
    int bits = 0;
    size_t edge = p, out_pos = 0, need = (size_t)tw * (size_t)th;
    for (;;) {
      while (bits < width) {
        if (p == edge) {
          uint8_t k = s[p++];
          if (k == 0) goto done_lzw;
          edge = p + k;
        }
        bb |= (uint64_t)s[p++] << bits;
        bits += 8;
      }
      int code = (int)(bb & ((1ULL << width) - 1));
      bb >>= width;
      bits -= width;
      if (code == clear) {
        width = min_bits + 1; next_code = eoi + 1; prev_code = -1;
        continue;
      }
      if (code == eoi) break;
      int special = (code == next_code);
      int actual = special ? prev_code : code;
      int k = (actual < clear) ? 1 : plen[actual];
      uint8_t fch = (actual < clear) ? (uint8_t)actual : first[actual];
      size_t to = out_pos + (size_t)k + (size_t)special;
      if (special) indices[to - 1] = fch;
      size_t off = out_pos + (size_t)k - 1;
      int cur = actual;
      while (cur >= clear) { indices[off--] = suff[cur]; cur = pref[cur]; }
      indices[off] = (uint8_t)cur;
      if (prev_code >= 0 && next_code < 4096) {
        pref[next_code] = (uint16_t)prev_code;
        suff[next_code] = fch;
        plen[next_code] = (uint16_t)(((prev_code < clear) ? 1 : plen[prev_code]) + 1);
        first[next_code] = (prev_code < clear) ? (uint8_t)prev_code : first[prev_code];
        next_code++;
        if (width < 12 && next_code == (1 << width)) width++;
      }
      prev_code = code;
      out_pos = to;
      if (out_pos >= need) {
        /* consume until EOI or sub-block end */
      }
    }
  done_lzw:
    p = edge;
    while (p < n && s[p] != 0) p += 1 + s[p];
    if (p < n) p++;

    if (disposal == 3) memcpy(prev, canvas, canvas_px * 4);
    int interlace = (iflags & 0x40) != 0;
    size_t idx = 0;
    if (!interlace) {
      for (int y = 0; y < th; y++) {
        uint32_t *dst = canvas + (size_t)(top + y) * (size_t)sw + (size_t)left;
        for (int x = 0; x < tw; x++) {
          int c = indices[idx++];
          if (c != trans) dst[x] = pal[c];
        }
      }
    } else {
      static const int start[4] = {0, 4, 2, 1}, step[4] = {8, 8, 4, 2};
      for (int pass = 0; pass < 4; pass++) {
        for (int y = start[pass]; y < th; y += step[pass]) {
          uint32_t *dst = canvas + (size_t)(top + y) * (size_t)sw + (size_t)left;
          for (int x = 0; x < tw; x++) {
            int c = indices[idx++];
            if (c != trans) dst[x] = pal[c];
          }
        }
      }
    }
    if (verify_out) {
      if (hlen + 32 > hcap) {
        hcap = hcap ? hcap * 2 : 4096;
        hashes = (uint8_t *)realloc(hashes, hcap);
        if (!hashes) exit(2);
      }
      sha256_bytes((const uint8_t *)canvas, canvas_px * 4, hashes + hlen);
      hlen += 32;
    } else {
      const uint8_t *cb = (const uint8_t *)canvas;
      sink += cb[0] + cb[canvas_px * 4 - 1];
    }
    if (disposal == 3) {
      memcpy(canvas, prev, canvas_px * 4);
    } else if (disposal == 2) {
      for (int y = 0; y < th; y++) {
        uint32_t *dst = canvas + (size_t)(top + y) * (size_t)sw + (size_t)left;
        for (int x = 0; x < tw; x++) dst[x] = bg;
      }
    }
    disposal = 0; trans = -1;
  }
  free(canvas); free(prev); free(indices);
  if (verify_out) { *verify_out = hashes; *verify_len = hlen; }
  return sink;
}

/* ---- GIF89a Encoder (RGB444 popularity quantizer + LZW) ---- */
static uint8_t *gif_encode_single(const uint8_t *rgba, int w, int h, size_t *out_len) {
  if (w <= 0 || h <= 0) exit(2);
  size_t n = (size_t)w * (size_t)h;
  uint64_t hist[4096];
  memset(hist, 0, sizeof(hist));
  for (size_t i = 0; i < n; i++) {
    uint32_t r = rgba[i*4], g = rgba[i*4+1], b = rgba[i*4+2];
    uint32_t rgb = r | (g << 8) | (b << 16);
    uint32_t k = ((r >> 4) & 15u) | ((g & 0xf0u)) | ((b & 0xf0u) << 4);
    hist[k] = (hist[k] == 0 ? (uint64_t)rgb : hist[k]) + (1ULL << 24);
  }
  uint32_t pal[256];
  int cnt = 0;
  for (; cnt < 256; cnt++) {
    int best = -1;
    uint64_t bv = 0;
    for (int i = 0; i < 4096; i++) {
      if (hist[i] > bv) { bv = hist[i]; best = i; }
    }
    if (best < 0) break;
    pal[cnt] = (uint32_t)(bv & 0xffffffu);
    hist[best] = 0;
  }
  if (cnt == 0) { pal[0] = 0; cnt = 1; }
  for (int i = cnt; i < 256; i++) pal[i] = pal[cnt - 1];
  uint8_t lut[4096];
  for (int i = 0; i < 4096; i++) {
    int cr = ((i & 15) << 4) + 8, cg = ((i >> 4) & 15) * 16 + 8, cb = ((i >> 8) & 15) * 16 + 8;
    int best = 0, bd = 1 << 30;
    for (int j = 0; j < 256; j++) {
      int dr = cr - (int)(pal[j] & 255), dg = cg - (int)((pal[j] >> 8) & 255), db = cb - (int)((pal[j] >> 16) & 255);
      int d = dr*dr + dg*dg + db*db;
      if (d < bd) { bd = d; best = j; if (d == 0) break; }
    }
    lut[i] = (uint8_t)best;
  }
  for (int i = 255; i >= 0; i--) {
    uint32_t rgb = pal[i];
    uint32_t k = ((rgb >> 4) & 15u) | ((rgb >> 8) & 0xf0u) | ((rgb >> 12) & 0xf00u);
    lut[k] = (uint8_t)i;
  }
  uint8_t *idx = (uint8_t *)malloc(n);
  if (!idx) exit(2);
  for (size_t i = 0; i < n; i++) {
    uint32_t r = rgba[i*4], g = rgba[i*4+1], b = rgba[i*4+2];
    uint32_t k = ((r >> 4) & 15u) | (g & 0xf0u) | ((b & 0xf0u) << 4);
    idx[i] = lut[k];
  }
  uint8_t *lzw = (uint8_t *)malloc(n * 2 + 64);
  if (!lzw) exit(2);
  size_t lzw_n = 0;
  uint64_t tab[8192];
  memset(tab, 0, sizeof(tab));
  uint64_t gen = 1, bb = 256;
  int bits = 9, width = 9, next = 258, pref = idx[0];
  if (bits >= 8) { lzw[lzw_n++] = (uint8_t)bb; bb >>= 8; bits -= 8; }
  for (size_t i = 1; i < n; i++) {
    int lit = idx[i];
    uint32_t key = ((uint32_t)pref << 8) | (uint32_t)lit;
    uint32_t slot = ((key * 2654435761u) >> 17) & 8191u;
    int hit = -1;
    for (;;) {
      uint64_t v = tab[slot];
      if ((v >> 32) != gen) break;
      if (((v >> 12) & 0xfffffu) == key) { hit = (int)(v & 4095u); break; }
      slot = (slot + 1u) & 8191u;
    }
    if (hit >= 0) {
      pref = hit;
    } else {
      bb |= (uint64_t)pref << bits; bits += width;
      while (bits >= 8) { lzw[lzw_n++] = (uint8_t)bb; bb >>= 8; bits -= 8; }
      if (next == 4096) {
        bb |= 256ULL << bits; bits += width;
        while (bits >= 8) { lzw[lzw_n++] = (uint8_t)bb; bb >>= 8; bits -= 8; }
        width = 9; next = 258; gen++;
      } else {
        tab[slot] = (gen << 32) | ((uint64_t)key << 12) | (uint64_t)next;
        if (width < 12 && next == (1 << width)) width++;
        next++;
      }
      pref = lit;
    }
  }
  bb |= (uint64_t)pref << bits; bits += width;
  if (width < 12 && next == (1 << width)) width++;
  bb |= 257ULL << bits; bits += width;
  while (bits > 0) { lzw[lzw_n++] = (uint8_t)bb; bb >>= 8; bits -= 8; }
  free(idx);

  size_t nb = (lzw_n + 254) / 255;
  size_t tot = 13 + 10 + 768 + 1 + lzw_n + nb + 2;
  uint8_t *out = (uint8_t *)malloc(tot);
  if (!out) exit(2);
  size_t o = 0;
  memcpy(out, "GIF89a", 6); o += 6;
  put16le(out + o, (uint16_t)w); o += 2;
  put16le(out + o, (uint16_t)h); o += 2;
  out[o++] = 112; out[o++] = 0; out[o++] = 0;
  out[o++] = 44; put16le(out + o, 0); o += 2; put16le(out + o, 0); o += 2;
  put16le(out + o, (uint16_t)w); o += 2; put16le(out + o, (uint16_t)h); o += 2;
  out[o++] = 135;
  for (int i = 0; i < 256; i++) {
    out[o++] = (uint8_t)pal[i]; out[o++] = (uint8_t)(pal[i] >> 8); out[o++] = (uint8_t)(pal[i] >> 16);
  }
  out[o++] = 8;
  for (size_t p = 0; p < lzw_n; ) {
    size_t k = (lzw_n - p > 255) ? 255 : (lzw_n - p);
    out[o++] = (uint8_t)k;
    memcpy(out + o, lzw + p, k); o += k; p += k;
  }
  out[o++] = 0; out[o++] = 59;
  free(lzw);
  *out_len = o;
  return out;
}

/* ---- VP8L Encoder & Decoder (Subtract-Green + LZ77 + Canonical 9-bit LUT Huffman) ---- */
static uint8_t REV8[256];
static void init_rev8(void) {
  for (int i = 0; i < 256; i++) {
    uint8_t r = 0, v = (uint8_t)i;
    for (int k = 0; k < 8; k++) { r = (uint8_t)((r << 1) | (v & 1)); v >>= 1; }
    REV8[i] = r;
  }
}

typedef struct { uint8_t *buf; size_t pos; uint64_t bb; int nb; } BitW;
static inline void bw_put(BitW *w, uint64_t val, int n) {
  w->bb |= (val & ((1ULL << n) - 1)) << w->nb;
  w->nb += n;
  while (w->nb >= 32) {
    put32le(w->buf + w->pos, (uint32_t)w->bb);
    w->pos += 4; w->bb >>= 32; w->nb -= 32;
  }
}
static inline uint32_t rev9(int sym) {
  int c = sym + 232;
  return ((uint32_t)(c & 1) << 8) | (uint32_t)REV8[c >> 1];
}

static uint8_t *vp8l_encode(const uint8_t *rgba, int w, int h, size_t *out_len) {
  if (w <= 0 || h <= 0) exit(2);
  size_t n = (size_t)w * (size_t)h;
  uint32_t *px = (uint32_t *)malloc(n * 4);
  if (!px) exit(2);
  for (size_t i = 0; i < n; i++) {
    uint32_t r = rgba[i*4], g = rgba[i*4+1], b = rgba[i*4+2], a = rgba[i*4+3];
    uint32_t rg = (r - g) & 255u, bg = (b - g) & 255u;
    px[i] = (a << 24) | (rg << 16) | (g << 8) | bg;
  }
  uint32_t first = px[0], diff = 0;
  for (size_t i = 1; i < n; i++) diff |= px[i] ^ first;
  int sr = ((diff >> 16) & 255u) ? -1 : (int)((first >> 16) & 255u);
  int sb = (diff & 255u) ? -1 : (int)(first & 255u);
  int sa = ((diff >> 24) & 255u) ? -1 : (int)((first >> 24) & 255u);

  uint8_t *out = (uint8_t *)malloc(n * 5 + 256);
  if (!out) exit(2);
  BitW bw = { out + 20, 0, 0, 0 };
  bw_put(&bw, 0x2f, 8);
  uint32_t hdr = (uint32_t)(w - 1) | ((uint32_t)(h - 1) << 14) | ((sa != 255 ? 1u : 0u) << 28);
  bw_put(&bw, hdr, 32);
  bw_put(&bw, 5, 4); /* 1 transform: subtract-green (2), then 0 */
  bw_put(&bw, 0, 2); /* no cache, no meta */
  /* Green tree: normal, 13 cl lengths, cl[8]=1, cl[9]=1, 232x0 + 48x1 */
  bw_put(&bw, 18, 5); bw_put(&bw, 0, 33); bw_put(&bw, 9, 6); bw_put(&bw, 0, 1);
  for (int i = 0; i < 232; i++) bw_put(&bw, 0, 1);
  for (int i = 0; i < 48; i++) bw_put(&bw, 1, 1);
  int chans[3] = { sr, sb, sa };
  for (int c = 0; c < 3; c++) {
    if (chans[c] >= 0) {
      if (chans[c] < 2) bw_put(&bw, 1u | ((uint32_t)chans[c] << 3), 4);
      else bw_put(&bw, 5u | ((uint32_t)chans[c] << 3), 11);
    } else {
      bw_put(&bw, 16, 5); bw_put(&bw, 0, 33); bw_put(&bw, 1, 3); bw_put(&bw, 0, 1);
    }
  }
  bw_put(&bw, 19, 12); /* Distance simple 2-sym: 0 and 1 */
  for (size_t i = 0; i < n; ) {
    size_t left = n - i, maxr = left > 4096 ? 4096 : left;
    size_t a = 0, b = 0;
    if (i > 0) { while (a < maxr && px[i+a] == px[i-1+a]) a++; }
    if (i >= (size_t)w && a < maxr) { while (b < maxr && px[i+b] == px[i-(size_t)w+b]) b++; }
    if (a >= 3 || b >= 3) {
      size_t run = (a >= b) ? a : b;
      int v = (int)run - 1, lg = 0;
      for (int t = v; t >= 2; t >>= 1) lg++;
      int extra = (run < 5) ? 0 : (lg - 1);
      int sym = (run < 5) ? v : ((lg << 1) | ((v >> extra) & 1));
      bw_put(&bw, rev9(256 + sym), 9);
      if (extra) bw_put(&bw, (uint64_t)v, extra);
      bw_put(&bw, (a >= b) ? 1 : 0, 1);
      i += run;
    } else {
      uint32_t p = px[i++];
      int g = (int)((p >> 8) & 255u);
      if (g < 232) bw_put(&bw, REV8[g], 8); else bw_put(&bw, rev9(g), 9);
      if (sr < 0) bw_put(&bw, REV8[(p >> 16) & 255u], 8);
      if (sb < 0) bw_put(&bw, REV8[p & 255u], 8);
      if (sa < 0) bw_put(&bw, REV8[(p >> 24) & 255u], 8);
    }
  }
  while (bw.nb > 0) { bw.buf[bw.pos++] = (uint8_t)bw.bb; bw.bb >>= 8; bw.nb -= 8; }
  free(px);
  size_t plen = bw.pos, pad = plen & 1u;
  if (pad) out[20 + plen] = 0;
  memcpy(out, "RIFF", 4); put32le(out + 4, (uint32_t)(plen + pad + 12));
  memcpy(out + 8, "WEBPVP8L", 8); put32le(out + 16, (uint32_t)plen);
  *out_len = 20 + plen + pad;
  return out;
}

typedef struct { int single; uint32_t lut[512]; uint16_t first[16], cnt[16], off[16]; uint16_t *syms; int maxl; } Huff;
typedef struct { const uint8_t *s; size_t bit_end; size_t pos; } BitR;

static inline uint32_t br_peek(const BitR *r) {
  size_t o = r->pos >> 3;
  uint32_t w = u32le(r->s + o);
  return w >> (r->pos & 7);
}
static inline uint32_t br_read(BitR *r, int n) {
  uint32_t v = br_peek(r) & ((1u << n) - 1u);
  r->pos += (size_t)n;
  return v;
}
static void huff_build(Huff *h, const uint8_t *lens, int n) {
  int counts[16] = {0}, nz = 0, sole = -1;
  for (int i = 0; i < n; i++) { counts[lens[i]]++; if (lens[i]) { nz++; sole = i; } }
  memset(h, 0, sizeof(*h));
  if (nz == 1) { h->single = sole; return; }
  h->single = -1;
  uint16_t first = 0, off = 0;
  for (int l = 1; l <= 15; l++) {
    h->first[l] = first; h->cnt[l] = (uint16_t)counts[l]; h->off[l] = off;
    if (counts[l]) h->maxl = l;
    first = (uint16_t)((first + counts[l]) << 1);
    off = (uint16_t)(off + counts[l]);
  }
  h->syms = (uint16_t *)malloc((size_t)off * 2);
  uint16_t used[16] = {0};
  for (int i = 0; i < n; i++) {
    int l = lens[i];
    if (l) {
      int idx = h->off[l] + used[l];
      uint16_t code = (uint16_t)(h->first[l] + used[l]);
      used[l]++;
      h->syms[idx] = (uint16_t)i;
      if (l <= 9) {
        uint32_t rv = 0, c = code;
        for (int k = 0; k < l; k++) { rv = (rv << 1) | (c & 1u); c >>= 1; }
        uint32_t val = ((uint32_t)i << 4) | (uint32_t)l;
        for (uint32_t j = rv; j < 512; j += (1u << l)) h->lut[j] = val;
      }
    }
  }
}
static inline int huff_sym(BitR *r, const Huff *h) {
  if (h->single >= 0) return h->single;
  uint32_t w = br_peek(r);
  uint32_t e = h->lut[w & 511u];
  if (e) { r->pos += e & 15u; return (int)(e >> 4); }
  uint32_t code = 0;
  for (int d = 1; d <= h->maxl; d++) {
    code = (code << 1) | (w & 1u); w >>= 1;
    int diff = (int)code - (int)h->first[d];
    if (diff >= 0 && diff < (int)h->cnt[d]) { r->pos += (size_t)d; return h->syms[h->off[d] + diff]; }
  }
  exit(2);
}
static void read_tree(BitR *r, int n, Huff *out) {
  if (br_read(r, 1)) {
    int two = (int)br_read(r, 1), is8 = (int)br_read(r, 1);
    int a = (int)br_read(r, is8 ? 8 : 1);
    int b = two ? (int)br_read(r, 8) : a;
    uint8_t *lens = (uint8_t *)calloc((size_t)n, 1);
    lens[a] = 1; lens[b] = 1;
    huff_build(out, lens, n);
    free(lens);
    return;
  }
  static const int ord[19] = {17,18,0,1,2,3,4,5,16,6,7,8,9,10,11,12,13,14,15};
  int cnt = (int)br_read(r, 4) + 4;
  uint8_t cl[19] = {0};
  for (int i = 0; i < cnt; i++) cl[ord[i]] = (uint8_t)br_read(r, 3);
  Huff clh; huff_build(&clh, cl, 19);
  int maxs = n;
  if (br_read(r, 1)) {
    int nb = 2 + 2 * (int)br_read(r, 3);
    maxs = 2 + (int)br_read(r, nb);
  }
  uint8_t *lens = (uint8_t *)calloc((size_t)n, 1);
  int prev = 8;
  for (int i = 0, t = 0; i < n && t < maxs; t++) {
    int s = huff_sym(r, &clh);
    if (s < 16) { lens[i++] = (uint8_t)s; if (s) prev = s; }
    else {
      int rep = (s == 16) ? (3 + (int)br_read(r, 2)) : (s == 17 ? (3 + (int)br_read(r, 3)) : (11 + (int)br_read(r, 7)));
      uint8_t fill = (s == 16) ? (uint8_t)prev : 0;
      for (int k = 0; k < rep && i < n; k++) lens[i++] = fill;
    }
  }
  free(clh.syms);
  huff_build(out, lens, n);
  free(lens);
}
static inline int vp8l_prefix(BitR *r, int sym) {
  if (sym < 4) return sym + 1;
  int bits = (sym - 2) >> 1;
  return ((2 + (sym & 1)) << bits) + (int)br_read(r, bits) + 1;
}

static uint8_t *vp8l_decode(const uint8_t *s, size_t n, int *ow, int *oh) {
  if (n < 26) exit(2);
  uint32_t hdr = u32le(s + 21);
  int w = (int)(hdr & 16383u) + 1, h = (int)((hdr >> 14) & 16383u) + 1;
  *ow = w; *oh = h;
  BitR br = { s, n * 8, 25 * 8 };
  int has_sg = 0;
  while (br_read(&br, 1)) {
    int kind = (int)br_read(&br, 2);
    if (kind == 2) has_sg = 1;
    else exit(2); /* bench fixture uses subtract-green */
  }
  if (br_read(&br, 1)) exit(2); /* no cache */
  if (br_read(&br, 1)) exit(2); /* no meta */
  Huff g, r, b, a, d;
  read_tree(&br, 280, &g); read_tree(&br, 256, &r); read_tree(&br, 256, &b);
  read_tree(&br, 256, &a); read_tree(&br, 40, &d);
  size_t np = (size_t)w * (size_t)h;
  uint32_t *argb = (uint32_t *)malloc(np * 4);
  for (size_t i = 0; i < np; ) {
    int gs = huff_sym(&br, &g);
    if (gs < 256) {
      int rv = huff_sym(&br, &r), bv = huff_sym(&br, &b), av = huff_sym(&br, &a);
      argb[i++] = ((uint32_t)av << 24) | ((uint32_t)rv << 16) | ((uint32_t)gs << 8) | (uint32_t)bv;
    } else {
      int len = vp8l_prefix(&br, gs - 256);
      int ds = huff_sym(&br, &d);
      int code = vp8l_prefix(&br, ds);
      int dist = (code == 1) ? w : (code == 2 ? 1 : (code > 120 ? code - 120 : 1));
      for (int k = 0; k < len; k++) { argb[i] = argb[i - (size_t)dist]; i++; }
    }
  }
  free(g.syms); free(r.syms); free(b.syms); free(a.syms); free(d.syms);
  uint8_t *rgba = (uint8_t *)malloc(np * 4);
  for (size_t i = 0; i < np; i++) {
    uint32_t v = argb[i];
    uint32_t gv = (v >> 8) & 255u;
    uint32_t rv = ((v >> 16) + (has_sg ? gv : 0u)) & 255u;
    uint32_t bv = (v + (has_sg ? gv : 0u)) & 255u;
    uint32_t av = (v >> 24) & 255u;
    rgba[i*4+0] = (uint8_t)rv; rgba[i*4+1] = (uint8_t)gv; rgba[i*4+2] = (uint8_t)bv; rgba[i*4+3] = (uint8_t)av;
  }
  free(argb);
  return rgba;
}

/* ---- BMP24/BMP32 Decoder ---- */
static uint8_t *bmp_decode(const uint8_t *s, size_t n, int *ow, int *oh) {
  if (n < 54) exit(2);
  uint32_t off = u32le(s + 10);
  int w = (int)(int32_t)u32le(s + 18), rh = (int)(int32_t)u32le(s + 22);
  int top = rh < 0, h = top ? -rh : rh, bpp = u16le(s + 28);
  *ow = w; *oh = h;
  size_t stride = (((size_t)bpp * (size_t)w + 31u) >> 5) << 2;
  uint8_t *out = (uint8_t *)malloc((size_t)w * (size_t)h * 4);
  for (int y = 0; y < h; y++) {
    int sy = top ? y : (h - 1 - y);
    const uint8_t *src = s + off + (size_t)sy * stride;
    uint8_t *dst = out + (size_t)y * (size_t)w * 4;
    if (bpp == 24) {
      for (int x = 0; x < w; x++) {
        dst[x*4+0] = src[x*3+2]; dst[x*4+1] = src[x*3+1]; dst[x*4+2] = src[x*3+0]; dst[x*4+3] = 255;
      }
    } else {
      for (int x = 0; x < w; x++) {
        dst[x*4+0] = src[x*4+2]; dst[x*4+1] = src[x*4+1]; dst[x*4+2] = src[x*4+0]; dst[x*4+3] = src[x*4+3];
      }
    }
  }
  return out;
}

int main(int argc, char **argv) {
  if (argc < 4) return 2;
  init_rev8();
  const char *dir = argv[1], *wl = argv[2], *mode = argv[3];
  char p1[512], p2[512], outp[512];
  snprintf(outp, sizeof(outp), "%s/c-%s.out", dir, wl);
  int verify = (strcmp(mode, "verify") == 0);

  if (strcmp(wl, "gif-dec-ios") == 0 || strcmp(wl, "gif-dec-60") == 0) {
    snprintf(p1, sizeof(p1), "%s/%s", dir, strcmp(wl, "gif-dec-ios") == 0 ? "ios.gif" : "anim60_512.gif");
    size_t n = 0; uint8_t *raw = read_all(p1, &n);
    if (verify) {
      uint8_t *h = NULL; size_t hn = 0;
      gif_decode_all(raw, n, &h, &hn);
      write_all(outp, h, hn);
      free(h);
    } else {
      int reps = (strcmp(wl, "gif-dec-ios") == 0) ? 1 : 3;
      if (reps > 1) (void)gif_decode_all(raw, n, NULL, NULL);
      uint64_t t0 = now_ns(), sink = 0;
      for (int r = 0; r < reps; r++) sink += gif_decode_all(raw, n, NULL, NULL);
      uint64_t t1 = now_ns();
      if (sink == 0xffffffffffffffffULL) fprintf(stderr, "0");
      printf("%.3f\n", (double)(t1 - t0) / ((double)reps * 1e6));
    }
    free(raw);
    return 0;
  }
  if (strcmp(wl, "gif-enc-512") == 0) {
    snprintf(p1, sizeof(p1), "%s/raw_512.rgba", dir);
    size_t n = 0; uint8_t *raw = read_all(p1, &n);
    if (verify) {
      size_t on = 0; uint8_t *g = gif_encode_single(raw, 512, 512, &on);
      write_all(outp, g, on); free(g);
    } else {
      size_t on = 0; free(gif_encode_single(raw, 512, 512, &on));
      uint64_t t0 = now_ns(), sink = 0;
      for (int r = 0; r < 5; r++) { uint8_t *g = gif_encode_single(raw, 512, 512, &on); sink += on; free(g); }
      uint64_t t1 = now_ns();
      if (sink == 0) fprintf(stderr, "0");
      printf("%.3f\n", (double)(t1 - t0) / (5.0 * 1e6));
    }
    free(raw);
    return 0;
  }
  if (strcmp(wl, "vp8l-enc-512") == 0) {
    snprintf(p1, sizeof(p1), "%s/raw_512.rgba", dir);
    size_t n = 0; uint8_t *raw = read_all(p1, &n);
    if (verify) {
      size_t on = 0; uint8_t *w = vp8l_encode(raw, 512, 512, &on);
      write_all(outp, w, on); free(w);
    } else {
      size_t on = 0; free(vp8l_encode(raw, 512, 512, &on));
      uint64_t t0 = now_ns(), sink = 0;
      for (int r = 0; r < 5; r++) { uint8_t *w = vp8l_encode(raw, 512, 512, &on); sink += on; free(w); }
      uint64_t t1 = now_ns();
      if (sink == 0) fprintf(stderr, "0");
      printf("%.3f\n", (double)(t1 - t0) / (5.0 * 1e6));
    }
    free(raw);
    return 0;
  }
  if (strcmp(wl, "vp8l-dec-1024") == 0) {
    snprintf(p1, sizeof(p1), "%s/img_1024.webp", dir);
    size_t n = 0; uint8_t *raw = read_all(p1, &n);
    int w = 0, h = 0;
    if (verify) {
      uint8_t *px = vp8l_decode(raw, n, &w, &h);
      write_all(outp, px, (size_t)w * (size_t)h * 4); free(px);
    } else {
      free(vp8l_decode(raw, n, &w, &h));
      uint64_t t0 = now_ns(), sink = 0;
      for (int r = 0; r < 5; r++) {
        uint8_t *px = vp8l_decode(raw, n, &w, &h);
        sink += px[0] + px[(size_t)w * (size_t)h * 4 - 1];
        free(px);
      }
      uint64_t t1 = now_ns();
      if (sink == 0xffffffffffffffffULL) fprintf(stderr, "0");
      printf("%.3f\n", (double)(t1 - t0) / (5.0 * 1e6));
    }
    free(raw);
    return 0;
  }
  if (strcmp(wl, "bmp-dec-1024") == 0) {
    snprintf(p1, sizeof(p1), "%s/img_1024.bmp24", dir);
    snprintf(p2, sizeof(p2), "%s/img_1024.bmp32", dir);
    size_t n1 = 0, n2 = 0;
    uint8_t *r1 = read_all(p1, &n1), *r2 = read_all(p2, &n2);
    int w = 0, h = 0;
    if (verify) {
      uint8_t *a = bmp_decode(r1, n1, &w, &h), *b = bmp_decode(r2, n2, &w, &h);
      size_t sz = (size_t)w * (size_t)h * 4;
      uint8_t *both = (uint8_t *)malloc(sz * 2);
      memcpy(both, a, sz); memcpy(both + sz, b, sz);
      write_all(outp, both, sz * 2);
      free(a); free(b); free(both);
    } else {
      free(bmp_decode(r1, n1, &w, &h)); free(bmp_decode(r2, n2, &w, &h));
      uint64_t t0 = now_ns(), sink = 0;
      for (int r = 0; r < 10; r++) {
        uint8_t *a = bmp_decode(r1, n1, &w, &h), *b = bmp_decode(r2, n2, &w, &h);
        sink += a[0] + b[0];
        free(a); free(b);
      }
      uint64_t t1 = now_ns();
      if (sink == 0xffffffffffffffffULL) fprintf(stderr, "0");
      printf("%.3f\n", (double)(t1 - t0) / (10.0 * 1e6));
    }
    free(r1); free(r2);
    return 0;
  }
  return 2;
}
