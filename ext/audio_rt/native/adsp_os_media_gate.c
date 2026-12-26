/* ext/audio_rt/native/adsp_os_media_gate.c -- Thin freestanding C11 ABI wrapper delegating the
 * wait-free 4-slot SPSC ring and Boehm (2012) fenced seqlock permit gate to Typed Alien-S
 * (`ext/audio_rt/native/adsp_os_media_gate_s.aln`; zero libc, zero locks, zero __atomic_* libcalls). Compiling
 * that file with `--alien-s --hidden -O2 --verify-ir --emit-header adsp_os_media_gate_s.h` generates its header. */
#include "adsp_os_media_gate.h"
#include "adsp_os_media_gate_s.h"

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_os_media_gate requires a little-endian target"
#endif

_Static_assert(sizeof(void *) == 8 && sizeof(float) == 4 &&
                   sizeof(struct adsp_permit_tuple) == 48 &&
                   sizeof(struct adsp_permit_shm) == 88 && offsetof(struct adsp_permit_shm, seq) == 0 &&
                   offsetof(struct adsp_permit_shm, boot_id) == 8 && offsetof(struct adsp_permit_shm, expires_ms) == 56 &&
                   offsetof(struct adsp_permit_shm, revocation_gen) == 64 && offsetof(struct adsp_permit_shm, valid) == 72 &&
                   offsetof(struct adsp_permit_shm, rail_ok) == 80 && sizeof(struct adsp_permit_snapshot) == 88 &&
                   offsetof(struct adsp_permit_snapshot, tuple) == 8 && offsetof(struct adsp_permit_snapshot, rail_ok) == 80 &&
                   sizeof(struct adsp_os_media_block) == 3864 && offsetof(struct adsp_os_media_block, frames) == 16 &&
                   offsetof(struct adsp_os_media_block, validity) == 20 && offsetof(struct adsp_os_media_block, pcm) == 24 &&
                   sizeof(struct adsp_os_media_ring) == 15744 && offsetof(struct adsp_os_media_ring, head) == 0 &&
                   offsetof(struct adsp_os_media_ring, tail) == 128 && offsetof(struct adsp_os_media_ring, dropped_blocks) == 256 &&
                   offsetof(struct adsp_os_media_ring, permit_shm) == 264 && offsetof(struct adsp_os_media_ring, slots) == 272 &&
                   ADSP_OS_MEDIA_RING_SLOTS == 4u && ADSP_OS_MEDIA_MAX_FRAMES == 960u &&
                   ADSP_OS_MEDIA_SEQLOCK_RETRIES == 64u && ADSP_OS_MEDIA_DROPPED_FULL == 3,
               "adsp_os_media_gate ABI layout/constant mismatch");

static inline void omg_f32_op(float *dst, const float *src, uint32_t n, uint32_t val_bits) {
  (void)adsp_s_omg_u32_op((uint32_t *)(void *)dst, (const uint32_t *)(const void *)src, (int64_t)n, (int64_t)val_bits);
}

void adsp_os_media_permit_init(struct adsp_permit_shm *shm) {
  if (shm) (void)adsp_s_omg_permit_init((uint8_t *)shm, (int64_t)sizeof(*shm));
}

void adsp_os_media_permit_publish(struct adsp_permit_shm *shm, const struct adsp_permit_tuple *tuple,
                                  uint64_t expires_ms, uint64_t revocation_gen, uint64_t valid, uint64_t rail_ok) {
  if (!shm || !tuple) return;
  uint64_t meta[4];
  meta[0] = expires_ms; meta[1] = revocation_gen; meta[2] = valid; meta[3] = rail_ok;
  (void)adsp_s_omg_permit_pub((uint8_t *)shm, (int64_t)sizeof(*shm), (const uint64_t *)(const void *)tuple, meta);
}

int adsp_os_media_permit_read_snapshot(const struct adsp_permit_shm *shm, struct adsp_permit_snapshot *out_snap) {
  if (!shm || !out_snap) return 0;
  return (int)adsp_s_omg_permit_snap((const uint8_t *)shm, (int64_t)sizeof(*shm), (uint64_t *)(void *)out_snap);
}

int adsp_os_media_permit_read_valid(const struct adsp_permit_shm *shm, const struct adsp_permit_tuple *expected,
                                    uint64_t now_ms, uint64_t block_ms, struct adsp_permit_snapshot *out_snap) {
  if (!shm || !expected) return 0;
  struct adsp_permit_snapshot snap;
  if (!adsp_os_media_permit_read_snapshot(shm, &snap)) return 0;
  if (!adsp_s_omg_permit_check((const uint64_t *)(const void *)&snap, (const uint64_t *)(const void *)expected,
                               (int64_t)now_ms, (int64_t)block_ms)) return 0;
  if (out_snap) *out_snap = snap;
  return 1;
}

int adsp_os_media_ring_init(struct adsp_os_media_ring *ring, const struct adsp_permit_shm *permit_shm) {
  if (!ring || !permit_shm) return ADSP_OS_MEDIA_ERR_ARG;
  return (int)adsp_s_omg_ring_init((uint8_t *)ring, (int64_t)sizeof(*ring), (int64_t)(uintptr_t)permit_shm);
}

uint64_t adsp_os_media_ring_occupancy(const struct adsp_os_media_ring *ring) {
  return ring ? (uint64_t)adsp_s_omg_ring_occ((const uint8_t *)ring, (int64_t)sizeof(*ring)) : 0ULL;
}

uint64_t adsp_os_media_ring_dropped(const struct adsp_os_media_ring *ring) {
  return ring ? (uint64_t)adsp_s_omg_ring_drop((const uint8_t *)ring, (int64_t)sizeof(*ring)) : 0ULL;
}

int adsp_os_media_ring_produce_ex(struct adsp_os_media_ring *ring, const struct adsp_permit_tuple *expected,
                                  const float *src_pcm, uint32_t frames, uint64_t now_ms, uint64_t block_ms,
                                  adsp_os_media_hook_fn mid_copy_hook, void *hook_ctx) {
  if (!ring || !ring->permit_shm || !expected || !src_pcm || frames == 0u || frames > ADSP_OS_MEDIA_MAX_FRAMES)
    return ADSP_OS_MEDIA_ERR_ARG;
  int64_t br = adsp_s_omg_prod_begin((uint8_t *)ring, (int64_t)sizeof(*ring), (int64_t)frames);
  if (br != 0) return (int)br;
  struct adsp_permit_snapshot snap0, snap1;
  if (!adsp_os_media_permit_read_valid(ring->permit_shm, expected, now_ms, block_ms, &snap0)) {
    (void)adsp_s_omg_prod_commit((uint8_t *)ring, (int64_t)sizeof(*ring), (int64_t)frames, (int64_t)now_ms, 0, 0);
    return ADSP_OS_MEDIA_MUTED_PRE;
  }
  (void)adsp_s_omg_prod_copy((uint8_t *)ring, (int64_t)sizeof(*ring), (const uint32_t *)(const void *)src_pcm, (int64_t)frames);
  if (mid_copy_hook) mid_copy_hook(hook_ctx);
  if (!adsp_os_media_permit_read_valid(ring->permit_shm, expected, now_ms, block_ms, &snap1) ||
      snap1.revocation_gen != snap0.revocation_gen) {
    (void)adsp_s_omg_prod_commit((uint8_t *)ring, (int64_t)sizeof(*ring), (int64_t)frames, (int64_t)now_ms, 0, 0);
    return ADSP_OS_MEDIA_MUTED_POST;
  }
  (void)adsp_s_omg_prod_commit((uint8_t *)ring, (int64_t)sizeof(*ring), (int64_t)frames,
                               (int64_t)now_ms, (int64_t)snap0.revocation_gen, 1);
  return ADSP_OS_MEDIA_OK;
}

int adsp_os_media_ring_produce(struct adsp_os_media_ring *ring, const struct adsp_permit_tuple *expected,
                               const float *src_pcm, uint32_t frames, uint64_t now_ms, uint64_t block_ms) {
  return adsp_os_media_ring_produce_ex(ring, expected, src_pcm, frames, now_ms, block_ms, NULL, NULL);
}

int adsp_os_media_ring_consume(struct adsp_os_media_ring *ring, const struct adsp_permit_tuple *expected,
                               uint64_t now_ms, uint64_t block_ms, float *out_capture,
                               uint32_t *out_frames, uint32_t *out_validity) {
  if (!ring || !ring->permit_shm || !expected || !out_capture || !out_frames || !out_validity)
    return ADSP_OS_MEDIA_ERR_ARG;
  uint64_t meta[3];
  int64_t pk = adsp_s_omg_cons_peek((const uint8_t *)ring, (int64_t)sizeof(*ring), meta);
  if (pk <= 0) { *out_frames = 0u; *out_validity = 0u; return (pk == 0) ? ADSP_OS_MEDIA_EMPTY : ADSP_OS_MEDIA_ERR_ARG; }
  uint32_t n = (uint32_t)meta[0];
  struct adsp_permit_snapshot snap;
  int ok = adsp_os_media_permit_read_valid(ring->permit_shm, expected, now_ms, block_ms, &snap);
  int auth = (n > 0u) && (meta[1] == 1ULL) && ok && (snap.revocation_gen == meta[2]);
  (void)adsp_s_omg_cons_finish((uint8_t *)ring, (int64_t)sizeof(*ring),
                               (uint32_t *)(void *)out_capture, (int64_t)n, (int64_t)auth);
  *out_frames = n; *out_validity = auth ? 1u : 0u;
  return auth ? ADSP_OS_MEDIA_OK : ADSP_OS_MEDIA_MUTED_PRE;
}

int adsp_os_media_consume_and_process(struct adsp_os_media_ring *ring, const struct adsp_permit_tuple *expected,
                                      uint64_t now_ms, uint64_t block_ms, const float *far_end, uint32_t frames_cap,
                                      float *out_speaker, float *out_send, uint32_t *out_frames,
                                      adsp_os_media_process_fn process_fn, void *slab,
                                      adsp_os_media_hook_fn post_auth_hook, void *hook_ctx) {
  if (!ring || !expected || !far_end || !out_speaker || !out_send || !out_frames ||
      frames_cap == 0u || frames_cap > ADSP_OS_MEDIA_MAX_FRAMES || (process_fn != NULL && slab == NULL))
    return ADSP_OS_MEDIA_ERR_ARG;
  float cap_buf[ADSP_OS_MEDIA_MAX_FRAMES], val_buf[ADSP_OS_MEDIA_MAX_FRAMES];
  uint32_t n = 0u, validity = 0u;
  int rc = adsp_os_media_ring_consume(ring, expected, now_ms, block_ms, cap_buf, &n, &validity);
  if (rc == ADSP_OS_MEDIA_EMPTY) { *out_frames = 0u; return ADSP_OS_MEDIA_EMPTY; }
  if (rc < 0) return rc;
  if (n > frames_cap) n = frames_cap;
  *out_frames = n;
  const float *ins[3] = { cap_buf, far_end, val_buf };
  float *outs[2] = { out_speaker, out_send };
  if (rc == ADSP_OS_MEDIA_OK && validity == 1u && n > 0u) {
    if (post_auth_hook) post_auth_hook(hook_ctx);
    omg_f32_op(val_buf, NULL, n, 0x3F800000u);
    if (process_fn) {
      if (process_fn(slab, ins, outs, n) != 0) {
        omg_f32_op(out_speaker, NULL, n, 0u); omg_f32_op(out_send, NULL, n, 0u);
        return ADSP_OS_MEDIA_ERR_ARG;
      }
    } else {
      omg_f32_op(out_speaker, far_end, n, 0u); omg_f32_op(out_send, cap_buf, n, 0u);
    }
    return ADSP_OS_MEDIA_OK;
  }
  omg_f32_op(cap_buf, NULL, n, 0u); omg_f32_op(val_buf, NULL, n, 0u);
  if (process_fn && n > 0u) (void)process_fn(slab, ins, outs, n);
  else omg_f32_op(out_speaker, far_end, n, 0u);
  omg_f32_op(out_send, NULL, n, 0u);
  return ADSP_OS_MEDIA_MUTED_PRE;
}
