/* Real C libzstd multi-level compression and decompression benchmark worker
 * (compiled -O3, linked to system libzstd 1.5.x).
 *
 * Supports:
 *   --version
 *   compress <input_raw> <level> <iters> <warmup> [--check] [--out-zst <path>]
 *   decompress <input_zst> <iters> <warmup> <decoded_cap>
 *
 * Compression uses reusable ZSTD_CCtx:
 *   - Default (checksum off): ZSTD_compressCCtx(cctx, dst, cap, src, len, level)
 *   - With --check: ZSTD_CCtx_setParameter(cctx, ZSTD_c_compressionLevel, level)
 *                   + ZSTD_CCtx_setParameter(cctx, ZSTD_c_checksumFlag, 1)
 *                   + ZSTD_compress2(cctx, dst, cap, src, len)
 *   Verifies emitted frame Content_Checksum_flag and round-trip SHA-256 outside timing.
 *
 * Decompression uses reusable ZSTD_DCtx via ZSTD_decompressDCtx and computes
 * exact SHA-256 of decoded output outside the timed loop for cross-codec parity.
 * Both operations then hash the destination buffer the timed loop actually left
 * behind, once the last sample is recorded. That costs the samples nothing, and
 * it stops a byte flip that only the timed path produced from borrowing the
 * digest of an untimed verification call.
 * The driver passes the exact decoded size as a hard cap, so a frame that
 * declares or produces more is an error rather than a larger allocation.
 * Both operations report every timed sample and their context mode, and every
 * error path after the first allocation exits through one cleanup label.
 */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

/* Standard C ABI declarations from zstd.h (linked directly against system libzstd). */
typedef struct ZSTD_CCtx_s ZSTD_CCtx;
typedef struct ZSTD_DCtx_s ZSTD_DCtx;

enum {
  ZSTD_C_COMPRESSION_LEVEL = 100,
  ZSTD_C_CHECKSUM_FLAG = 201
};

extern const char *ZSTD_versionString(void);
extern ZSTD_CCtx *ZSTD_createCCtx(void);
extern size_t ZSTD_freeCCtx(ZSTD_CCtx *cctx);
extern size_t ZSTD_CCtx_setParameter(ZSTD_CCtx *cctx, int param, int value);
extern size_t ZSTD_compressCCtx(ZSTD_CCtx *cctx, void *dst, size_t dstCapacity,
                                const void *src, size_t srcSize, int compressionLevel);
extern size_t ZSTD_compress2(ZSTD_CCtx *cctx, void *dst, size_t dstCapacity,
                             const void *src, size_t srcSize);
extern size_t ZSTD_compressBound(size_t srcSize);
extern ZSTD_DCtx *ZSTD_createDCtx(void);
extern size_t ZSTD_freeDCtx(ZSTD_DCtx *dctx);
extern size_t ZSTD_decompressDCtx(ZSTD_DCtx *dctx, void *dst, size_t dstCapacity,
                                  const void *src, size_t srcSize);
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

static void sha256_bytes(const uint8_t *p, size_t n, char out[65]) {
  Sha256 s;
  sha256_init(&s);
  sha256_update(&s, p, n);
  sha256_hex(&s, out);
}

static uint64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

/* Reads a whole file, or returns NULL after closing anything it opened. */
static uint8_t *read_all(const char *path, size_t *out_len) {
  FILE *f = fopen(path, "rb");
  if (!f) { perror(path); return NULL; }
  uint8_t *buf = NULL;
  if (fseek(f, 0, SEEK_END) != 0) { perror("fseek"); goto done; }
  long sz = ftell(f);
  if (sz < 0) { perror("ftell"); goto done; }
  if (fseek(f, 0, SEEK_SET) != 0) { perror("fseek"); goto done; }
  buf = (uint8_t *)malloc((size_t)sz + 1);
  if (!buf) { fprintf(stderr, "oom\n"); goto done; }
  if (sz > 0 && fread(buf, 1, (size_t)sz, f) != (size_t)sz) {
    perror("fread");
    free(buf);
    buf = NULL;
    goto done;
  }
  *out_len = (size_t)sz;
done:
  fclose(f);
  return buf;
}

/* Writes a whole file; returns 0 on success and -1 after closing the file. */
static int write_all(const char *path, const uint8_t *buf, size_t n) {
  FILE *f = fopen(path, "wb");
  if (!f) { perror(path); return -1; }
  int rc = 0;
  if (n > 0 && fwrite(buf, 1, n, f) != n) { perror("fwrite"); rc = -1; }
  if (fclose(f) != 0) { perror("fclose"); rc = -1; }
  return rc;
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

static int frame_has_checksum(const uint8_t *buf, size_t len) {
  return (len >= 5 && (buf[4] & 4u) != 0u) ? 1 : 0;
}

/* Prints every timed sample in measurement order, before any reordering. */
static void print_samples(const uint64_t *samples, int iters) {
  printf(" samples_ns=");
  for (int i = 0; i < iters; i++)
    printf("%s%llu", i ? "," : "", (unsigned long long)samples[i]);
}

static int run_compress(int argc, char **argv) {
  if (argc < 6) {
    fprintf(stderr, "usage: %s compress <input_raw> <level> <iters> <warmup> [--check] [--out-zst <path>]\n", argv[0]);
    return 2;
  }
  const char *in_path = argv[2];
  int level = parse_int_arg(argv[3], 1, 22, "level");
  int iters = parse_int_arg(argv[4], 1, 1000000, "iters");
  int warmup = parse_int_arg(argv[5], 0, 1000000, "warmup");
  int want_check = 0;
  const char *out_zst = NULL;
  for (int i = 6; i < argc; i++) {
    if (strcmp(argv[i], "--check") == 0) {
      want_check = 1;
    } else if (strcmp(argv[i], "--out-zst") == 0 && i + 1 < argc) {
      out_zst = argv[++i];
    } else {
      fprintf(stderr, "unknown compress flag: %s\n", argv[i]);
      return 2;
    }
  }

  int rc = 1;
  size_t raw_len = 0;
  uint8_t *raw_buf = read_all(in_path, &raw_len);
  ZSTD_CCtx *cctx = NULL;
  ZSTD_DCtx *dctx = NULL;
  uint8_t *dst = NULL;
  uint8_t *verif = NULL;
  uint64_t *samples = NULL;
  uint64_t *scratch = NULL;
  if (!raw_buf) goto cleanup;
  char raw_sha[65];
  sha256_bytes(raw_buf, raw_len, raw_sha);

  cctx = ZSTD_createCCtx();
  dctx = ZSTD_createDCtx();
  if (!cctx || !dctx) { fprintf(stderr, "zstd ctx alloc failed\n"); goto cleanup; }
  if (want_check) {
    size_t rc1 = ZSTD_CCtx_setParameter(cctx, ZSTD_C_COMPRESSION_LEVEL, level);
    size_t rc2 = ZSTD_CCtx_setParameter(cctx, ZSTD_C_CHECKSUM_FLAG, 1);
    if (ZSTD_isError(rc1) || ZSTD_isError(rc2)) {
      fprintf(stderr, "zstd setParameter failed: %s / %s\n", ZSTD_getErrorName(rc1), ZSTD_getErrorName(rc2));
      goto cleanup;
    }
  }

  size_t dst_cap = ZSTD_compressBound(raw_len);
  dst = (uint8_t *)malloc(dst_cap > 0 ? dst_cap : 1);
  verif = (uint8_t *)malloc(raw_len > 0 ? raw_len : 1);
  samples = (uint64_t *)malloc((size_t)iters * sizeof(uint64_t));
  scratch = (uint64_t *)malloc((size_t)iters * sizeof(uint64_t));
  if (!dst || !verif || !samples || !scratch) { fprintf(stderr, "oom\n"); goto cleanup; }

  /* Verify once outside timing: compress, verify frame checksum flag, round-trip SHA-256. */
  size_t comp_len = want_check
    ? ZSTD_compress2(cctx, dst, dst_cap, raw_buf, raw_len)
    : ZSTD_compressCCtx(cctx, dst, dst_cap, raw_buf, raw_len, level);
  if (ZSTD_isError(comp_len)) {
    fprintf(stderr, "zstd compress err: %s\n", ZSTD_getErrorName(comp_len));
    goto cleanup;
  }
  int actual_check = frame_has_checksum(dst, comp_len);
  if (actual_check != want_check) {
    fprintf(stderr, "checksum flag mismatch: want=%d got=%d\n", want_check, actual_check);
    goto cleanup;
  }
  size_t dec_len = ZSTD_decompressDCtx(dctx, verif, raw_len, dst, comp_len);
  if (ZSTD_isError(dec_len) || dec_len != raw_len) {
    fprintf(stderr, "zstd self-verify decompress err: %s (got=%zu want=%zu)\n",
            ZSTD_isError(dec_len) ? ZSTD_getErrorName(dec_len) : "size-mismatch", dec_len, raw_len);
    goto cleanup;
  }
  char dec_sha[65], comp_sha[65];
  sha256_bytes(verif, dec_len, dec_sha);
  if (strcmp(dec_sha, raw_sha) != 0) {
    fprintf(stderr, "zstd self-verify sha256 mismatch: got=%s want=%s\n", dec_sha, raw_sha);
    goto cleanup;
  }
  sha256_bytes(dst, comp_len, comp_sha);
  if (out_zst && strcmp(out_zst, "-") != 0 && write_all(out_zst, dst, comp_len) != 0) goto cleanup;

  /* Warmup + timed compression iterations on the reusable CCtx created above. */
  volatile size_t sink = 0;
  for (int it = -warmup; it < iters; it++) {
    uint64_t t0 = now_ns();
    size_t r = want_check
      ? ZSTD_compress2(cctx, dst, dst_cap, raw_buf, raw_len)
      : ZSTD_compressCCtx(cctx, dst, dst_cap, raw_buf, raw_len, level);
    uint64_t dt = now_ns() - t0;
    if (ZSTD_isError(r) || r != comp_len) {
      fprintf(stderr, "zstd timed compress err or size drift: r=%zu want=%zu\n", r, comp_len);
      goto cleanup;
    }
    sink += r;
    if (it >= 0) samples[it] = dt;
  }
  (void)sink;

  /* Timing is over: hash the frame still sitting in the timed destination. */
  char timed_sha[65];
  sha256_bytes(dst, comp_len, timed_sha);
  if (strcmp(timed_sha, comp_sha) != 0) {
    fprintf(stderr, "zstd timed compress sha256 mismatch: got=%s want=%s\n", timed_sha, comp_sha);
    goto cleanup;
  }

  uint64_t mn = samples[0], mx = samples[0];
  for (int i = 1; i < iters; i++) {
    if (samples[i] < mn) mn = samples[i];
    if (samples[i] > mx) mx = samples[i];
  }
  /* Median selection runs on a copy, so samples stay in measurement order. */
  memcpy(scratch, samples, (size_t)iters * sizeof(uint64_t));
  uint64_t med = select_kth_u64(scratch, (size_t)iters, (size_t)(iters / 2));
  double mb_s = (med > 0) ? (((double)raw_len * 1000.0) / (double)med) : 0.0;
  double ratio = (comp_len > 0) ? ((double)raw_len / (double)comp_len) : 0.0;

  printf("RESULT op=compress impl=libzstd level=%d context=reusable-cctx check=%d actual_check=%d raw_bytes=%zu comp_bytes=%zu ratio=%.4f median_ns=%llu min_ns=%llu max_ns=%llu",
         level, want_check, actual_check, raw_len, comp_len, ratio,
         (unsigned long long)med, (unsigned long long)mn, (unsigned long long)mx);
  print_samples(samples, iters);
  printf(" mb_s=%.2f sha256=%s comp_sha256=%s timed_sha256=%s\n", mb_s, raw_sha, comp_sha, timed_sha);
  rc = 0;

cleanup:
  free(scratch);
  free(samples);
  free(verif);
  free(dst);
  ZSTD_freeDCtx(dctx);
  ZSTD_freeCCtx(cctx);
  free(raw_buf);
  return rc;
}

static int run_decompress(int argc, char **argv) {
  if (argc != 6) {
    fprintf(stderr, "usage: %s decompress <input_zst> <iters> <warmup> <decoded_cap>\n", argv[0]);
    return 2;
  }
  const char *in_path = argv[2];
  int iters = parse_int_arg(argv[3], 1, 1000000, "iters");
  int warmup = parse_int_arg(argv[4], 0, 1000000, "warmup");
  /* The driver passes the exact raw size it expects. A frame declaring or
   * producing more than this cap is an error, never a bigger allocation. */
  size_t decoded_cap = (size_t)parse_int_arg(argv[5], 1, 1073741824, "decoded_cap");

  int rc = 1;
  size_t comp_len = 0;
  uint8_t *comp_buf = read_all(in_path, &comp_len);
  ZSTD_DCtx *dctx = NULL;
  uint8_t *dst = NULL;
  uint64_t *samples = NULL;
  uint64_t *scratch = NULL;
  if (!comp_buf) goto cleanup;
  unsigned long long fcs = ZSTD_getFrameContentSize(comp_buf, comp_len);
  if (fcs != (unsigned long long)-1 && fcs != (unsigned long long)-2 &&
      fcs > (unsigned long long)decoded_cap) {
    fprintf(stderr, "zstd frame content size %llu exceeds decoded_cap %zu\n", fcs, decoded_cap);
    goto cleanup;
  }

  dctx = ZSTD_createDCtx();
  dst = (uint8_t *)malloc(decoded_cap);
  samples = (uint64_t *)malloc((size_t)iters * sizeof(uint64_t));
  scratch = (uint64_t *)malloc((size_t)iters * sizeof(uint64_t));
  if (!dctx || !dst || !samples || !scratch) { fprintf(stderr, "oom\n"); goto cleanup; }

  size_t raw_len = ZSTD_decompressDCtx(dctx, dst, decoded_cap, comp_buf, comp_len);
  if (ZSTD_isError(raw_len)) {
    fprintf(stderr, "zstd decompress err: %s\n", ZSTD_getErrorName(raw_len));
    goto cleanup;
  }
  char digest[65], comp_sha[65];
  sha256_bytes(dst, raw_len, digest);
  sha256_bytes(comp_buf, comp_len, comp_sha);
  int actual_check = frame_has_checksum(comp_buf, comp_len);

  volatile size_t sink = 0;
  for (int it = -warmup; it < iters; it++) {
    uint64_t t0 = now_ns();
    size_t r = ZSTD_decompressDCtx(dctx, dst, decoded_cap, comp_buf, comp_len);
    uint64_t dt = now_ns() - t0;
    if (ZSTD_isError(r) || r != raw_len) {
      fprintf(stderr, "zstd timed decompress err: %s\n",
              ZSTD_isError(r) ? ZSTD_getErrorName(r) : "size-mismatch");
      goto cleanup;
    }
    sink += r;
    if (it >= 0) samples[it] = dt;
  }
  (void)sink;

  /* Timing is over: hash the bytes still sitting in the timed destination. */
  char timed_sha[65];
  sha256_bytes(dst, raw_len, timed_sha);
  if (strcmp(timed_sha, digest) != 0) {
    fprintf(stderr, "zstd timed decompress sha256 mismatch: got=%s want=%s\n", timed_sha, digest);
    goto cleanup;
  }

  uint64_t mn = samples[0], mx = samples[0];
  for (int i = 1; i < iters; i++) {
    if (samples[i] < mn) mn = samples[i];
    if (samples[i] > mx) mx = samples[i];
  }
  memcpy(scratch, samples, (size_t)iters * sizeof(uint64_t));
  uint64_t med = select_kth_u64(scratch, (size_t)iters, (size_t)(iters / 2));
  double mb_s = (med > 0) ? (((double)raw_len * 1000.0) / (double)med) : 0.0;
  double ratio = (comp_len > 0) ? ((double)raw_len / (double)comp_len) : 0.0;

  printf("RESULT op=decompress impl=libzstd context=reusable-dctx actual_check=%d raw_bytes=%zu comp_bytes=%zu decoded_cap=%zu ratio=%.4f median_ns=%llu min_ns=%llu max_ns=%llu",
         actual_check, raw_len, comp_len, decoded_cap, ratio,
         (unsigned long long)med, (unsigned long long)mn, (unsigned long long)mx);
  print_samples(samples, iters);
  printf(" mb_s=%.2f sha256=%s comp_sha256=%s timed_sha256=%s\n", mb_s, digest, comp_sha, timed_sha);
  rc = 0;

cleanup:
  free(scratch);
  free(samples);
  free(dst);
  ZSTD_freeDCtx(dctx);
  free(comp_buf);
  return rc;
}

int main(int argc, char **argv) {
  if (argc == 2 && strcmp(argv[1], "--version") == 0) {
    printf("%s\n", ZSTD_versionString());
    return 0;
  }
  if (argc < 2) {
    fprintf(stderr, "usage: %s <compress|decompress|--version> ...\n", argv[0]);
    return 2;
  }
  if (strcmp(argv[1], "compress") == 0) return run_compress(argc, argv);
  if (strcmp(argv[1], "decompress") == 0) return run_decompress(argc, argv);
  fprintf(stderr, "unknown subcommand: %s\n", argv[1]);
  return 2;
}
