/* Real C libzstd head-to-head benchmark worker (compiled -O3, linked to system libzstd).
 * Measures both reusable-buffer ZSTD_decompressDCtx ("dctx") and fresh-allocation
 * malloc+ZSTD_decompressDCtx+free ("alloc"), plus ZSTD_decompress_usingDDict for dictionaries.
 * Computes exact SHA-256 of decoded output outside the timed loop for byte-exact parity.
 */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

/* Standard C ABI declarations from zstd.h (linked directly against system libzstd). */
typedef struct ZSTD_DCtx_s ZSTD_DCtx;
typedef struct ZSTD_DDict_s ZSTD_DDict;
extern const char *ZSTD_versionString(void);
extern ZSTD_DCtx *ZSTD_createDCtx(void);
extern size_t ZSTD_freeDCtx(ZSTD_DCtx *dctx);
extern ZSTD_DDict *ZSTD_createDDict(const void *dictBuffer, size_t dictSize);
extern size_t ZSTD_freeDDict(ZSTD_DDict *ddict);
extern size_t ZSTD_decompressDCtx(ZSTD_DCtx *dctx, void *dst, size_t dstCapacity,
                                  const void *src, size_t srcSize);
extern size_t ZSTD_decompress_usingDDict(ZSTD_DCtx *dctx, void *dst, size_t dstCapacity,
                                         const void *src, size_t srcSize, const ZSTD_DDict *ddict);
extern unsigned long long ZSTD_getFrameContentSize(const void *src, size_t srcSize);
extern unsigned ZSTD_isError(size_t code);
extern const char *ZSTD_getErrorName(size_t code);

/* Minimal self-contained SHA-256 (FIPS 180-4) for oracle digest verification outside timing. */
typedef struct {
  uint32_t h[8];
  uint64_t bits;
  uint8_t buf[64];
  size_t len;
} Sha256;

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

static inline uint32_t rotr32(uint32_t x, unsigned n) { return (x >> n) | (x << (32u - n)); }

static void sha256_block(Sha256 *s, const uint8_t b[64]) {
  uint32_t w[64];
  for (int i = 0; i < 16; i++)
    w[i] = ((uint32_t)b[4*i]<<24) | ((uint32_t)b[4*i+1]<<16) | ((uint32_t)b[4*i+2]<<8) | b[4*i+3];
  for (int i = 16; i < 64; i++) {
    uint32_t s0 = rotr32(w[i-15], 7) ^ rotr32(w[i-15], 18) ^ (w[i-15] >> 3);
    uint32_t s1 = rotr32(w[i-2], 17) ^ rotr32(w[i-2], 19) ^ (w[i-2] >> 10);
    w[i] = w[i-16] + s0 + w[i-7] + s1;
  }
  uint32_t a=s->h[0], b0=s->h[1], c=s->h[2], d=s->h[3], e=s->h[4], f=s->h[5], g=s->h[6], h=s->h[7];
  for (int i = 0; i < 64; i++) {
    uint32_t S1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
    uint32_t ch = (e & f) ^ ((~e) & g);
    uint32_t t1 = h + S1 + ch + SHA_K[i] + w[i];
    uint32_t S0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
    uint32_t maj = (a & b0) ^ (a & c) ^ (b0 & c);
    uint32_t t2 = S0 + maj;
    h=g; g=f; f=e; e=d+t1; d=c; c=b0; b0=a; a=t1+t2;
  }
  s->h[0]+=a; s->h[1]+=b0; s->h[2]+=c; s->h[3]+=d;
  s->h[4]+=e; s->h[5]+=f; s->h[6]+=g; s->h[7]+=h;
}

static void sha256_init(Sha256 *s) {
  static const uint32_t iv[8] = {
    0x6a09e667u,0xbb67ae85u,0x3c6ef372u,0xa54ff53au,
    0x510e527fu,0x9b05688cu,0x1f83d9abu,0x5be0cd19u
  };
  memcpy(s->h, iv, sizeof(iv));
  s->bits = 0;
  s->len = 0;
}

static void sha256_update(Sha256 *s, const uint8_t *p, size_t n) {
  s->bits += (uint64_t)n * 8u;
  if (s->len) {
    size_t take = 64 - s->len;
    if (take > n) take = n;
    memcpy(s->buf + s->len, p, take);
    s->len += take; p += take; n -= take;
    if (s->len == 64) { sha256_block(s, s->buf); s->len = 0; }
  }
  while (n >= 64) { sha256_block(s, p); p += 64; n -= 64; }
  if (n) { memcpy(s->buf, p, n); s->len = n; }
}

static void sha256_hex(Sha256 *s, char out[65]) {
  uint8_t pad[72];
  size_t pad_len = (s->len < 56) ? (56 - s->len) : (120 - s->len);
  memset(pad, 0, pad_len);
  pad[0] = 0x80;
  uint64_t bits = s->bits;
  sha256_update(s, pad, pad_len);
  uint8_t len_be[8];
  for (int i = 0; i < 8; i++) len_be[i] = (uint8_t)(bits >> (56 - 8 * i));
  sha256_update(s, len_be, 8);
  static const char hx[] = "0123456789abcdef";
  for (int i = 0; i < 8; i++) {
    for (int j = 0; j < 8; j++) out[i * 8 + j] = hx[(s->h[i] >> (28 - 4 * j)) & 15u];
  }
  out[64] = '\0';
}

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
  uint8_t *buf = (uint8_t *)malloc((size_t)sz + 1);
  if (!buf) { fprintf(stderr, "oom\n"); exit(1); }
  if (sz > 0 && fread(buf, 1, (size_t)sz, f) != (size_t)sz) { perror("fread"); exit(1); }
  fclose(f);
  *out_len = (size_t)sz;
  return buf;
}

static uint32_t rd_u32(const uint8_t *p) {
  return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

static void sort_small_u64(uint64_t *a, size_t n) {
  for (size_t i = 1; i < n; i++) {
    uint64_t v = a[i];
    size_t j = i;
    while (j > 0 && a[j - 1] > v) { a[j] = a[j - 1]; j--; }
    a[j] = v;
  }
}

/* Deterministic worst-case O(n) in-place BFPRT median-of-medians k-th selection (0-indexed). */
static uint64_t select_kth_u64(uint64_t *a, size_t n, size_t k) {
  for (;;) {
    if (n <= 5) {
      sort_small_u64(a, n);
      return a[k];
    }
    size_t nm = 0;
    for (size_t i = 0; i < n; i += 5) {
      size_t g = (n - i < 5) ? (n - i) : 5;
      sort_small_u64(a + i, g);
      uint64_t tmp = a[nm];
      a[nm] = a[i + g / 2];
      a[i + g / 2] = tmp;
      nm++;
    }
    uint64_t piv = select_kth_u64(a, nm, nm / 2);
    size_t lt = 0, i = 0, gt = n;
    while (i < gt) {
      if (a[i] < piv) {
        uint64_t tmp = a[lt]; a[lt] = a[i]; a[i] = tmp;
        lt++; i++;
      } else if (a[i] > piv) {
        gt--;
        uint64_t tmp = a[i]; a[i] = a[gt]; a[gt] = tmp;
      } else {
        i++;
      }
    }
    if (k < lt) {
      n = lt;
    } else if (k < gt) {
      return piv;
    } else {
      a += gt;
      n -= gt;
      k -= gt;
    }
  }
}

typedef struct {
  const uint8_t *ptr;
  size_t len;
  size_t raw_cap;
} Chunk;

static size_t frame_cap(const uint8_t *src, size_t len) {
  unsigned long long fcs = ZSTD_getFrameContentSize(src, len);
  if (fcs == (unsigned long long)-1 || fcs == (unsigned long long)-2) return 64ULL * 1024 * 1024;
  return (size_t)fcs;
}

static int parse_int_arg(const char *s, int min_v, int max_v, const char *name) {
  if (!s || *s == '\0') { fprintf(stderr, "invalid %s: empty\n", name); exit(2); }
  char *end = NULL;
  errno = 0;
  long v = strtol(s, &end, 10);
  if (errno == ERANGE || end == s || *end != '\0' || v < (long)min_v || v > (long)max_v) {
    fprintf(stderr, "invalid %s (%s): require integer in [%d, %d]\n", name, s, min_v, max_v);
    exit(2);
  }
  return (int)v;
}

int main(int argc, char **argv) {
  if (argc == 2 && strcmp(argv[1], "--version") == 0) {
    printf("%s\n", ZSTD_versionString());
    return 0;
  }
  if (argc < 7) {
    fprintf(stderr, "usage: %s <impl:dctx|alloc> <mode:single|chunked|dict> <input> <iters> <warmup> <dict|->\n", argv[0]);
    return 2;
  }
  const char *impl = argv[1];
  const char *mode = argv[2];
  const char *in_path = argv[3];
  int iters = parse_int_arg(argv[4], 1, 1000000, "iters");
  int warmup = parse_int_arg(argv[5], 0, 1000000, "warmup");
  const char *dict_path = argv[6];
  int use_alloc = (strcmp(impl, "alloc") == 0);
  int use_dict = (strcmp(mode, "dict") == 0);
  int is_single = (strcmp(mode, "single") == 0);
  if (!use_alloc && strcmp(impl, "dctx") != 0) { fprintf(stderr, "unknown impl: %s\n", impl); return 2; }
  if (!is_single && !use_dict && strcmp(mode, "chunked") != 0) { fprintf(stderr, "unknown mode: %s\n", mode); return 2; }

  size_t in_len = 0, dict_len = 0;
  uint8_t *in_buf = read_all(in_path, &in_len);
  uint8_t *dict_buf = (strcmp(dict_path, "-") != 0) ? read_all(dict_path, &dict_len) : NULL;

  ZSTD_DCtx *dctx = ZSTD_createDCtx();
  ZSTD_DDict *ddict = (use_dict && dict_buf) ? ZSTD_createDDict(dict_buf, dict_len) : NULL;
  if (!dctx || (use_dict && !ddict)) { fprintf(stderr, "zstd ctx/ddict failed\n"); return 1; }

  size_t nchunks = 1;
  Chunk *chunks = NULL;
  size_t max_chunk_cap = 0;
  if (is_single) {
    chunks = (Chunk *)malloc(sizeof(Chunk));
    if (!chunks) { fprintf(stderr, "oom chunks\n"); return 1; }
    chunks[0].ptr = in_buf;
    chunks[0].len = in_len;
    chunks[0].raw_cap = frame_cap(in_buf, in_len);
    max_chunk_cap = chunks[0].raw_cap;
  } else {
    if (in_len < 4) { fprintf(stderr, "truncated chunk header\n"); return 1; }
    nchunks = rd_u32(in_buf);
    if (nchunks == 0 || nchunks > (in_len - 4) / 4) { fprintf(stderr, "invalid chunk count %zu\n", nchunks); return 1; }
    chunks = (Chunk *)malloc(nchunks * sizeof(Chunk));
    if (!chunks) { fprintf(stderr, "oom chunks\n"); return 1; }
    size_t pos = 4;
    for (size_t i = 0; i < nchunks; i++) {
      if (pos + 4 > in_len) { fprintf(stderr, "truncated chunk len %zu\n", i); return 1; }
      uint32_t clen = rd_u32(in_buf + pos);
      pos += 4;
      if ((size_t)clen > in_len - pos) { fprintf(stderr, "truncated chunk payload %zu\n", i); return 1; }
      chunks[i].ptr = in_buf + pos;
      chunks[i].len = clen;
      chunks[i].raw_cap = frame_cap(chunks[i].ptr, clen);
      if (chunks[i].raw_cap > max_chunk_cap) max_chunk_cap = chunks[i].raw_cap;
      pos += clen;
    }
    if (pos != in_len) {
      fprintf(stderr, "trailing bytes after declared chunks (%zu != %zu)\n", pos, in_len);
      return 1;
    }
  }

  /* Verify once and compute SHA-256 outside timing. */
  uint8_t *reuse = (uint8_t *)malloc(max_chunk_cap > 0 ? max_chunk_cap : 1);
  if (!reuse) { fprintf(stderr, "oom reuse\n"); return 1; }
  Sha256 sha;
  sha256_init(&sha);
  size_t raw_total = 0;
  for (size_t i = 0; i < nchunks; i++) {
    size_t r = use_dict
      ? ZSTD_decompress_usingDDict(dctx, reuse, chunks[i].raw_cap, chunks[i].ptr, chunks[i].len, ddict)
      : ZSTD_decompressDCtx(dctx, reuse, chunks[i].raw_cap, chunks[i].ptr, chunks[i].len);
    if (ZSTD_isError(r)) { fprintf(stderr, "zstd err: %s\n", ZSTD_getErrorName(r)); return 1; }
    sha256_update(&sha, reuse, r);
    raw_total += r;
  }
  char digest[65];
  sha256_hex(&sha, digest);

  /* Warmup + timed iterations. */
  uint64_t *samples = (uint64_t *)malloc((size_t)iters * sizeof(uint64_t));
  if (!samples) { fprintf(stderr, "oom samples\n"); return 1; }
  volatile size_t sink = 0;
  for (int it = -warmup; it < iters; it++) {
    uint64_t t0 = now_ns();
    size_t got = 0;
    for (size_t i = 0; i < nchunks; i++) {
      uint8_t *dst = use_alloc ? (uint8_t *)malloc(chunks[i].raw_cap > 0 ? chunks[i].raw_cap : 1) : reuse;
      if (!dst) { fprintf(stderr, "oom dst\n"); return 1; }
      size_t r = use_dict
        ? ZSTD_decompress_usingDDict(dctx, dst, chunks[i].raw_cap, chunks[i].ptr, chunks[i].len, ddict)
        : ZSTD_decompressDCtx(dctx, dst, chunks[i].raw_cap, chunks[i].ptr, chunks[i].len);
      if (ZSTD_isError(r)) { fprintf(stderr, "zstd err: %s\n", ZSTD_getErrorName(r)); return 1; }
      got += r;
      if (use_alloc) free(dst);
    }
    uint64_t dt = now_ns() - t0;
    if (got != raw_total) { fprintf(stderr, "size mismatch\n"); return 1; }
    sink += got;
    if (it >= 0) samples[it] = dt;
  }
  (void)sink;

  uint64_t mn = samples[0], mx = samples[0];
  for (int i = 1; i < iters; i++) {
    if (samples[i] < mn) mn = samples[i];
    if (samples[i] > mx) mx = samples[i];
  }
  uint64_t med = select_kth_u64(samples, (size_t)iters, (size_t)(iters / 2));
  double mb_s = ((double)raw_total * 1000.0) / (double)med;

  printf("RESULT impl=libzstd-%s mode=%s raw_bytes=%zu comp_bytes=%zu median_ns=%llu min_ns=%llu max_ns=%llu mb_s=%.2f sha256=%s\n",
         impl, mode, raw_total, in_len,
         (unsigned long long)med, (unsigned long long)mn, (unsigned long long)mx, mb_s, digest);

  free(samples);
  free(reuse);
  free(chunks);
  if (ddict) ZSTD_freeDDict(ddict);
  ZSTD_freeDCtx(dctx);
  free(dict_buf);
  free(in_buf);
  return 0;
}
