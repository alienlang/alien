/*
 * ag_arena_manifest.h -- Canonical Static VRAM Arena Manifest, SHA-256,
 * Built-in Pinned Whisper-large-v3 Digests, Checked Views, and Disjointness.
 *
 * Pure C11 header (shared identically between C11 tests and CUDA engine).
 * Matches ext/ml/audio_gpu/audio_planner.aln byte-for-byte on all 32 words.
 */
#ifndef AG_ARENA_MANIFEST_H
#define AG_ARENA_MANIFEST_H

#include "alien_audio_gpu_cuda.h"
#include <limits.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
#include <sys/types.h>

#define AG_HOST_STAGE_BYTES (67108864ULL)  /* 64 MiB */
#define AG_PERSIST_BYTES (16777216ULL)     /* 16 MiB */
#define AG_CUBLAS_WS_BYTES (33554432ULL)   /* 32 MiB */
#define AG_WEIGHTS_FP16_BYTES (3087488000ULL)
#define AG_WEIGHTS_FP8_BYTES (1471610880ULL)
#define AG_KV_CROSS_PER_ITEM_BYTES (245760000ULL)
#define AG_KV_SELF_PER_LANE_BYTES (73400320ULL)
#define AG_MAX_PLAN_BATCH 32u
#define AG_MAX_PLAN_BEAMS 8u
#define AG_MAX_PLAN_ROWS 160u

/* Pinned openai/whisper-large-v3 model.safetensors SHA-256 */
static const uint8_t AG_PINNED_MODEL_SHA256[32] = {
    0xa8, 0xe9, 0x4b, 0x85, 0x97, 0x6e, 0x58, 0x64,
    0xba, 0x3e, 0x95, 0x25, 0xc7, 0xe6, 0xc8, 0x3b,
    0x2a, 0x1e, 0xca, 0x42, 0xd4, 0xb7, 0x97, 0xa0,
    0xc7, 0xc2, 0x4d, 0x77, 0x8e, 0x40, 0xfd, 0x95
};

/* Pinned official HF openai/whisper-large-v3 88 suppress_tokens IDs */
static const int32_t AG_PINNED_SUPPRESS_TOKENS[AG_WHISPER_NUM_SUPPRESS_TOKENS] = {
    1, 2, 7, 8, 9, 10, 14, 25, 26, 27, 28, 29, 31, 58, 59, 60, 61, 62, 63,
    90, 91, 92, 93, 359, 503, 522, 542, 873, 893, 902, 918, 922, 931, 1350,
    1853, 1982, 2460, 2627, 3246, 3253, 3268, 3536, 3846, 3961, 4183, 4667,
    6585, 6647, 7273, 9061, 9383, 10428, 10929, 11938, 12033, 12331, 12562,
    13793, 14157, 14635, 15265, 15618, 16553, 16604, 18362, 18956, 20075,
    21675, 22520, 26130, 26161, 26435, 28279, 29464, 31650, 32302, 32470,
    36865, 42863, 47425, 49870, 50254, 50258, 50359, 50360, 50361, 50362, 50363
};

static inline uint64_t ag_align256(uint64_t n) {
  return (n + 255ULL) & ~255ULL;
}

static inline uint64_t ag_max_u64(uint64_t a, uint64_t b) {
  return a > b ? a : b;
}

static inline uint64_t ag_min_u64(uint64_t a, uint64_t b) {
  return a < b ? a : b;
}

/* Checked integer narrowing helpers */
static inline bool ag_narrow_u32(uint64_t v, uint32_t* out) {
  if (v > (uint64_t)UINT32_MAX) return false;
  *out = (uint32_t)v;
  return true;
}

static inline bool ag_narrow_i32(int64_t v, int32_t* out) {
  if (v < (int64_t)INT32_MIN || v > (int64_t)INT32_MAX) return false;
  *out = (int32_t)v;
  return true;
}

static inline bool ag_narrow_i64(uint64_t v, int64_t* out) {
  if (v > (uint64_t)INT64_MAX) return false;
  *out = (int64_t)v;
  return true;
}

static inline bool ag_narrow_size(uint64_t v, size_t* out) {
  if (v > (uint64_t)SIZE_MAX) return false;
  *out = (size_t)v;
  return true;
}

static inline bool ag_narrow_off_t(uint64_t v, off_t* out) {
  if (v > (uint64_t)INT64_MAX) return false;
  *out = (off_t)v;
  return true;
}

/* Overflow-safe address range validation & pairwise disjointness */
typedef struct AgByteRange {
  uintptr_t start;
  uintptr_t end;
} AgByteRange;

static inline bool ag_range_make(const void* ptr, uint64_t bytes,
                                 AgByteRange* out) {
  if (bytes == 0ULL) {
    if (ptr != NULL) return false;
    out->start = 0;
    out->end = 0;
    return true;
  }
  if (ptr == NULL) return false;
  if (bytes > (uint64_t)UINTPTR_MAX) return false;
  uintptr_t base = (uintptr_t)ptr;
  uintptr_t len = (uintptr_t)bytes;
  if (base > UINTPTR_MAX - len) return false;
  out->start = base;
  out->end = base + len;
  return true;
}

static inline bool ag_ranges_disjoint(AgByteRange a, AgByteRange b) {
  if (a.start == a.end || b.start == b.end) return true;
  return (a.end <= b.start) || (b.end <= a.start);
}

/* Checked slab view & 16B vectorized footprint helper */
typedef struct AgView {
  uintptr_t base;
  uint64_t byte_len;
} AgView;

static inline bool ag_view_slice(AgView parent, uint64_t off, uint64_t len,
                                 uint64_t align, AgView* out) {
  if (align == 0ULL || (align & (align - 1ULL)) != 0ULL) return false;
  if ((uint64_t)parent.base > UINT64_MAX - parent.byte_len) return false;
  if (off > parent.byte_len || len > parent.byte_len - off) return false;
  uint64_t addr = (uint64_t)parent.base + off;
  if ((addr & (align - 1ULL)) != 0ULL) return false;
  out->base = (uintptr_t)addr;
  out->byte_len = len;
  return true;
}

static inline bool ag_view_vec16_ptr(AgView v, uint64_t elem_off, void** out) {
  if ((uint64_t)v.base > UINT64_MAX - v.byte_len) return false;
  if (elem_off > v.byte_len || 16ULL > v.byte_len - elem_off) return false;
  uint64_t addr = (uint64_t)v.base + elem_off;
  if ((addr & 15ULL) != 0ULL) return false;
  *out = (void*)(uintptr_t)addr;
  return true;
}

/* Self-contained Pure-C11 SHA-256 */
typedef struct AgSha256Ctx {
  uint32_t h[8];
  uint64_t total_bytes;
  uint8_t buf[64];
  uint32_t buf_len;
} AgSha256Ctx;

static inline uint32_t ag_rotr32(uint32_t x, uint32_t n) {
  return (x >> n) | (x << (32u - n));
}

static inline void ag_sha256_compress(uint32_t h[8], const uint8_t blk[64]) {
  static const uint32_t k[64] = {
      0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu,
      0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u, 0xd807aa98u, 0x12835b01u,
      0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u,
      0xc19bf174u, 0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu,
      0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau, 0x983e5152u,
      0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u,
      0x06ca6351u, 0x14292967u, 0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu,
      0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
      0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u,
      0xd6990624u, 0xf40e3585u, 0x106aa070u, 0x19a4c116u, 0x1e376c08u,
      0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu,
      0x682e6ff3u, 0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u,
      0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u};
  uint32_t w[64];
  for (int i = 0; i < 16; ++i) {
    w[i] = ((uint32_t)blk[4 * i] << 24) | ((uint32_t)blk[4 * i + 1] << 16) |
           ((uint32_t)blk[4 * i + 2] << 8) | (uint32_t)blk[4 * i + 3];
  }
  for (int i = 16; i < 64; ++i) {
    uint32_t s0 = ag_rotr32(w[i - 15], 7) ^ ag_rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
    uint32_t s1 = ag_rotr32(w[i - 2], 17) ^ ag_rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
    w[i] = w[i - 16] + s0 + w[i - 7] + s1;
  }
  uint32_t a = h[0], b = h[1], c = h[2], d = h[3];
  uint32_t e = h[4], f = h[5], g = h[6], hh = h[7];
  for (int i = 0; i < 64; ++i) {
    uint32_t S1 = ag_rotr32(e, 6) ^ ag_rotr32(e, 11) ^ ag_rotr32(e, 25);
    uint32_t ch = (e & f) ^ ((~e) & g);
    uint32_t t1 = hh + S1 + ch + k[i] + w[i];
    uint32_t S0 = ag_rotr32(a, 2) ^ ag_rotr32(a, 13) ^ ag_rotr32(a, 22);
    uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
    uint32_t t2 = S0 + maj;
    hh = g; g = f; f = e; e = d + t1;
    d = c; c = b; b = a; a = t1 + t2;
  }
  h[0] += a; h[1] += b; h[2] += c; h[3] += d;
  h[4] += e; h[5] += f; h[6] += g; h[7] += hh;
}

static inline void ag_sha256_init(AgSha256Ctx* c) {
  c->h[0] = 0x6a09e667u; c->h[1] = 0xbb67ae85u;
  c->h[2] = 0x3c6ef372u; c->h[3] = 0xa54ff53au;
  c->h[4] = 0x510e527fu; c->h[5] = 0x9b05688cu;
  c->h[6] = 0x1f83d9abu; c->h[7] = 0x5be0cd19u;
  c->total_bytes = 0ULL;
  c->buf_len = 0u;
}

static inline void ag_sha256_update(AgSha256Ctx* c, const uint8_t* data,
                                    size_t len) {
  c->total_bytes += (uint64_t)len;
  size_t i = 0;
  if (c->buf_len > 0u) {
    while (i < len && c->buf_len < 64u) c->buf[c->buf_len++] = data[i++];
    if (c->buf_len == 64u) {
      ag_sha256_compress(c->h, c->buf);
      c->buf_len = 0u;
    }
  }
  while (i + 64u <= len) {
    ag_sha256_compress(c->h, data + i);
    i += 64u;
  }
  while (i < len) c->buf[c->buf_len++] = data[i++];
}

static inline void ag_sha256_final(AgSha256Ctx* c, uint8_t out[32]) {
  uint64_t bits = c->total_bytes * 8ULL;
  uint8_t pad = 0x80u;
  c->buf[c->buf_len++] = pad;
  if (c->buf_len > 56u) {
    while (c->buf_len < 64u) c->buf[c->buf_len++] = 0u;
    ag_sha256_compress(c->h, c->buf);
    c->buf_len = 0u;
  }
  while (c->buf_len < 56u) c->buf[c->buf_len++] = 0u;
  for (int i = 0; i < 8; ++i) {
    c->buf[56 + i] = (uint8_t)(bits >> (56 - 8 * i));
  }
  ag_sha256_compress(c->h, c->buf);
  for (int i = 0; i < 8; ++i) {
    out[4 * i] = (uint8_t)(c->h[i] >> 24);
    out[4 * i + 1] = (uint8_t)(c->h[i] >> 16);
    out[4 * i + 2] = (uint8_t)(c->h[i] >> 8);
    out[4 * i + 3] = (uint8_t)(c->h[i]);
  }
}

/* Exact AgConfig validation */
static inline bool ag_burst_k_valid(uint32_t k) {
  return k == 0u || k == 1u || k == 2u || k == 4u || k == 8u;
}

static inline uint32_t ag_effective_burst_k(uint32_t k) {
  return k == 0u ? 4u : k;
}

static inline int32_t ag_validate_config(const AgConfig* cfg) {
  if (cfg == NULL) return AG_ERR_INVALID_ARG;
  if (cfg->abi_version != AG_ABI_VERSION) return AG_ERR_ABI_MISMATCH;
  if (cfg->reserved0 != 0ULL) return AG_ERR_INVALID_ARG;
  if ((cfg->option_flags & ~AG_OPT_LEGAL_MASK) != 0u) return AG_ERR_INVALID_ARG;
  if ((cfg->option_flags & AG_OPT_FP8_LINEAR) &&
      (cfg->option_flags & AG_OPT_STRICT_FP16)) {
    return AG_ERR_INVALID_ARG;
  }
  if (cfg->max_batch < 1u || cfg->max_batch > AG_MAX_PLAN_BATCH) return AG_ERR_INVALID_ARG;
  if (cfg->max_beams < 1u || cfg->max_beams > AG_MAX_PLAN_BEAMS) return AG_ERR_INVALID_ARG;
  if ((uint64_t)cfg->max_batch * (uint64_t)cfg->max_beams > AG_MAX_PLAN_ROWS) {
    return AG_ERR_INVALID_ARG;
  }
  if (cfg->max_prompt_tokens < 1u || cfg->max_prompt_tokens > 224u) return AG_ERR_INVALID_ARG;
  if (cfg->max_new_tokens < 1u || cfg->max_new_tokens > 447u) return AG_ERR_INVALID_ARG;
  if (cfg->max_mel_frames != AG_WHISPER_MAX_MEL_FRAMES) return AG_ERR_INVALID_ARG;
  if (cfg->max_source_pos != AG_WHISPER_MAX_SOURCE_POS) return AG_ERR_INVALID_ARG;
  if (cfg->max_target_pos != AG_WHISPER_MAX_TARGET_POS) return AG_ERR_INVALID_ARG;
  if (cfg->vocab_size != AG_WHISPER_VOCAB_SIZE) return AG_ERR_INVALID_ARG;
  if (!ag_burst_k_valid(cfg->burst_k)) return AG_ERR_INVALID_ARG;
  return AG_OK;
}

/* Exact canonical arena computation (matches audio_planner.aln bit-for-bit) */
static inline int32_t ag_plan_compute_raw(const AgConfig* cfg,
                                          AudioArenaPlan* out) {
  int32_t rc = ag_validate_config(cfg);
  if (rc != AG_OK) return rc;
  if (out == NULL) return AG_ERR_INVALID_ARG;

  const uint64_t B = (uint64_t)cfg->max_batch;
  const uint64_t M = (uint64_t)cfg->max_beams;
  const uint64_t R = B * M;
  const uint64_t b_mb = ag_min_u64(B, 8ULL);
  const bool fp8 = (cfg->option_flags & AG_OPT_FP8_LINEAR) != 0u;

  /* Fixed handoff slots H0 & H1 inside A_work */
  const uint64_t mel_out = ag_align256(B * 128ULL * 3000ULL * 2ULL);
  const uint64_t enc_h = ag_align256(B * 1500ULL * 1280ULL * 2ULL);
  const uint64_t h0_bytes = ag_max_u64(mel_out, enc_h);
  const uint64_t h1_bytes = ag_align256(B * 3000ULL * 1280ULL * 2ULL);

  /* Phase scratch sizes (each 256B aligned) */
  const uint64_t mel_s =
      ag_align256(B * 480000ULL * 4ULL) + ag_align256(B * 400ULL * 4ULL) +
      ag_align256(b_mb * 3000ULL * 201ULL * 4ULL) +
      ag_align256(b_mb * 128ULL * 3000ULL * 4ULL);
  const uint64_t conv1_s = ag_align256(b_mb * 3000ULL * 384ULL * 2ULL);
  const uint64_t conv2_s = ag_align256(b_mb * 1500ULL * 3840ULL * 2ULL);
  const uint64_t enc_fp8 =
      fp8 ? (ag_align256(B * 1500ULL * 5120ULL) +
             ag_align256(B * 1500ULL * 4ULL) +
             ag_align256(B * 1500ULL * 5120ULL * 4ULL))
          : 0ULL;
  const uint64_t enc_s =
      ag_align256(B * 1500ULL * 1280ULL * 2ULL) +
      ag_align256(B * 1500ULL * 5120ULL * 2ULL) +
      ag_align256(4ULL * B * 20ULL * 1500ULL * 64ULL * 2ULL) + enc_fp8;
  const uint64_t pfx_fp8 =
      fp8 ? (ag_align256(B * 224ULL * 5120ULL) +
             ag_align256(B * 224ULL * 4ULL) +
             ag_align256(B * 224ULL * 5120ULL * 4ULL))
          : 0ULL;
  const uint64_t pfx_s =
      ag_align256(2ULL * B * 224ULL * 1280ULL * 2ULL) +
      ag_align256(B * 224ULL * 5120ULL * 2ULL) +
      ag_align256(4ULL * B * 20ULL * 224ULL * 64ULL * 2ULL) +
      ag_align256(B * 51968ULL * 4ULL) + pfx_fp8;
  const uint64_t dec_fp8 =
      fp8 ? (ag_align256(R * 5120ULL) + ag_align256(R * 4ULL) +
             ag_align256(R * 5120ULL * 4ULL))
          : 0ULL;
  const uint64_t dec_s =
      ag_align256(2ULL * R * 1280ULL * 2ULL) +
      ag_align256(R * 5120ULL * 2ULL) +
      ag_align256(R * 51968ULL * 4ULL) +
      ag_align256(R * 20ULL * 32ULL * 64ULL * 4ULL) +
      ag_align256(R * 20ULL * 32ULL * 2ULL * 4ULL) +
      ag_align256(R * 128ULL * 32ULL) +
      ag_align256(B * (2ULL * M * 16ULL + 65536ULL)) + dec_fp8;

  const uint64_t front_total =
      h0_bytes + h1_bytes + ag_max_u64(mel_s, ag_max_u64(conv1_s, conv2_s));
  const uint64_t work_bytes = ag_max_u64(
      ag_max_u64(front_total, h0_bytes + enc_s), ag_max_u64(pfx_s, dec_s));

  memset(out, 0, sizeof(*out));
  out->abi_version = (uint64_t)AG_ABI_VERSION;
  out->flags = (uint64_t)cfg->option_flags;
  out->max_batch = B;
  out->max_beams = M;
  out->max_prompt_tokens = (uint64_t)cfg->max_prompt_tokens;
  out->max_new_tokens = (uint64_t)cfg->max_new_tokens;

  uint64_t cur = 0ULL;
  out->weights_off = cur;
  out->weights_bytes = AG_WEIGHTS_FP16_BYTES;
  cur += out->weights_bytes;

  out->weights_fp8_off = cur;
  out->weights_fp8_bytes = fp8 ? AG_WEIGHTS_FP8_BYTES : 0ULL;
  cur += out->weights_fp8_bytes;

  out->persist_off = cur;
  out->persist_bytes = AG_PERSIST_BYTES;
  cur += out->persist_bytes;

  out->kv_cross_off = cur;
  out->kv_cross_bytes = B * AG_KV_CROSS_PER_ITEM_BYTES;
  cur += out->kv_cross_bytes;

  out->kv_self_off = cur;
  out->kv_self_bytes = R * AG_KV_SELF_PER_LANE_BYTES;
  cur += out->kv_self_bytes;

  out->work_off = cur;
  out->work_bytes = work_bytes;
  out->work_h0_off = cur;
  out->work_h0_bytes = h0_bytes;
  out->work_h1_off = cur + h0_bytes;
  out->work_h1_bytes = h1_bytes;
  cur += out->work_bytes;

  out->cublas_ws_off = cur;
  out->cublas_ws_bytes = AG_CUBLAS_WS_BYTES;
  cur += out->cublas_ws_bytes;

  out->total_slab_bytes = cur;
  out->host_stage_bytes = AG_HOST_STAGE_BYTES;
  out->reserved0 = 0ULL;
  out->reserved1 = 0ULL;

  /* Little-endian SHA-256 over words 0..27 (224 bytes) -> words 28..31 */
  const uint64_t fields[28] = {
      out->abi_version,     out->flags,           out->max_batch,
      out->max_beams,       out->max_prompt_tokens, out->max_new_tokens,
      out->weights_off,     out->weights_bytes,   out->weights_fp8_off,
      out->weights_fp8_bytes, out->persist_off,   out->persist_bytes,
      out->kv_cross_off,    out->kv_cross_bytes,  out->kv_self_off,
      out->kv_self_bytes,   out->work_off,        out->work_bytes,
      out->work_h0_off,     out->work_h0_bytes,   out->work_h1_off,
      out->work_h1_bytes,   out->cublas_ws_off,   out->cublas_ws_bytes,
      out->total_slab_bytes, out->host_stage_bytes, out->reserved0,
      out->reserved1};
  uint8_t le[224];
  for (int i = 0; i < 28; ++i) {
    uint64_t v = fields[i];
    for (int j = 0; j < 8; ++j) le[8 * i + j] = (uint8_t)(v >> (8 * j));
  }
  uint8_t digest[32];
  AgSha256Ctx ctx;
  ag_sha256_init(&ctx);
  ag_sha256_update(&ctx, le, sizeof(le));
  ag_sha256_final(&ctx, digest);
  for (int i = 0; i < 4; ++i) {
    uint64_t w = 0ULL;
    for (int j = 0; j < 8; ++j) w |= ((uint64_t)digest[8 * i + j]) << (8 * j);
    out->plan_sha256[i] = w;
  }
  return AG_OK;
}

#endif /* AG_ARENA_MANIFEST_H */
