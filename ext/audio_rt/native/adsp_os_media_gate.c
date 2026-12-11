/* ext/audio_rt/native/adsp_os_media_gate.c -- Wait-free 4-slot SPSC block ring and Boehm (2012)
 * fenced C11 seqlock permit gate implementation (docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md section 5).
 *
 * Freestanding-clean: uses only <stdatomic.h>, <stddef.h>, <stdint.h>, zero libc calls, zero locks,
 * and zero __atomic_* libcalls on x86-64 and AArch64.
 */
#include "adsp_os_media_gate.h"

static void zero_f32(float *dst, uint32_t n) {
  for (uint32_t i = 0u; i < n; ++i) {
    dst[i] = 0.0f;
  }
}

static void fill_f32(float *dst, uint32_t n, float v) {
  for (uint32_t i = 0u; i < n; ++i) {
    dst[i] = v;
  }
}

static void copy_f32(float *dst, const float *src, uint32_t n) {
  for (uint32_t i = 0u; i < n; ++i) {
    dst[i] = src[i];
  }
}

static int tuple_matches(const struct adsp_permit_tuple *a,
                         const struct adsp_permit_tuple *b) {
  return a->boot_id == b->boot_id && a->sensor == b->sensor &&
         a->sess_id == b->sess_id && a->sess_epoch == b->sess_epoch &&
         a->power_epoch == b->power_epoch && a->display_epoch == b->display_epoch;
}

void adsp_os_media_permit_init(struct adsp_permit_shm *shm) {
  if (!shm) return;
  atomic_store_explicit(&shm->seq, 0ULL, memory_order_relaxed);
  atomic_store_explicit(&shm->boot_id, 0ULL, memory_order_relaxed);
  atomic_store_explicit(&shm->sensor, 0ULL, memory_order_relaxed);
  atomic_store_explicit(&shm->sess_id, 0ULL, memory_order_relaxed);
  atomic_store_explicit(&shm->sess_epoch, 0ULL, memory_order_relaxed);
  atomic_store_explicit(&shm->power_epoch, 0ULL, memory_order_relaxed);
  atomic_store_explicit(&shm->display_epoch, 0ULL, memory_order_relaxed);
  atomic_store_explicit(&shm->expires_ms, 0ULL, memory_order_relaxed);
  atomic_store_explicit(&shm->revocation_gen, 0ULL, memory_order_relaxed);
  atomic_store_explicit(&shm->valid, 0ULL, memory_order_relaxed);
  atomic_store_explicit(&shm->rail_ok, 0ULL, memory_order_relaxed);
  atomic_thread_fence(memory_order_release);
}

void adsp_os_media_permit_publish(struct adsp_permit_shm *shm,
                                  const struct adsp_permit_tuple *tuple,
                                  uint64_t expires_ms, uint64_t revocation_gen,
                                  uint64_t valid, uint64_t rail_ok) {
  if (!shm || !tuple) return;
  uint64_t s = atomic_load_explicit(&shm->seq, memory_order_relaxed);
  /* Boehm (2012) fenced C11 seqlock writer protocol (single broker writer):
   * 1) store(seq, s+1, RELAXED) marks write-in-progress (odd).
   * 2) atomic_thread_fence(RELEASE) prevents payload stores hoisting before odd seq.
   * 3) relaxed atomic payload stores.
   * 4) store(seq, s+2, RELEASE) commits even seq after all payload stores. */
  atomic_store_explicit(&shm->seq, s + 1ULL, memory_order_relaxed);
  atomic_thread_fence(memory_order_release);
  atomic_store_explicit(&shm->boot_id, tuple->boot_id, memory_order_relaxed);
  atomic_store_explicit(&shm->sensor, tuple->sensor, memory_order_relaxed);
  atomic_store_explicit(&shm->sess_id, tuple->sess_id, memory_order_relaxed);
  atomic_store_explicit(&shm->sess_epoch, tuple->sess_epoch, memory_order_relaxed);
  atomic_store_explicit(&shm->power_epoch, tuple->power_epoch, memory_order_relaxed);
  atomic_store_explicit(&shm->display_epoch, tuple->display_epoch, memory_order_relaxed);
  atomic_store_explicit(&shm->expires_ms, expires_ms, memory_order_relaxed);
  atomic_store_explicit(&shm->revocation_gen, revocation_gen, memory_order_relaxed);
  atomic_store_explicit(&shm->valid, valid, memory_order_relaxed);
  atomic_store_explicit(&shm->rail_ok, rail_ok, memory_order_relaxed);
  atomic_store_explicit(&shm->seq, s + 2ULL, memory_order_release);
}

int adsp_os_media_permit_read_snapshot(const struct adsp_permit_shm *shm,
                                       struct adsp_permit_snapshot *out_snap) {
  if (!shm || !out_snap) return 0;
  /* Boehm (2012) fenced C11 seqlock reader protocol (bounded <= 64 retries):
   * 1) s1 = load(seq, ACQUIRE); retry if odd.
   * 2) relaxed atomic loads of all payload fields.
   * 3) atomic_thread_fence(ACQUIRE) prevents field loads sinking past s2.
   * 4) s2 = load(seq, RELAXED); accept iff s1 == s2. */
  for (uint32_t tries = 0u; tries < ADSP_OS_MEDIA_SEQLOCK_RETRIES; ++tries) {
    uint64_t s1 = atomic_load_explicit(&shm->seq, memory_order_acquire);
    if ((s1 & 1ULL) != 0ULL) {
      continue;
    }
    struct adsp_permit_snapshot snap;
    snap.seq = s1;
    snap.tuple.boot_id = atomic_load_explicit(&shm->boot_id, memory_order_relaxed);
    snap.tuple.sensor = atomic_load_explicit(&shm->sensor, memory_order_relaxed);
    snap.tuple.sess_id = atomic_load_explicit(&shm->sess_id, memory_order_relaxed);
    snap.tuple.sess_epoch = atomic_load_explicit(&shm->sess_epoch, memory_order_relaxed);
    snap.tuple.power_epoch = atomic_load_explicit(&shm->power_epoch, memory_order_relaxed);
    snap.tuple.display_epoch = atomic_load_explicit(&shm->display_epoch, memory_order_relaxed);
    snap.expires_ms = atomic_load_explicit(&shm->expires_ms, memory_order_relaxed);
    snap.revocation_gen = atomic_load_explicit(&shm->revocation_gen, memory_order_relaxed);
    snap.valid = atomic_load_explicit(&shm->valid, memory_order_relaxed);
    snap.rail_ok = atomic_load_explicit(&shm->rail_ok, memory_order_relaxed);
    atomic_thread_fence(memory_order_acquire);
    uint64_t s2 = atomic_load_explicit(&shm->seq, memory_order_relaxed);
    if (s1 == s2) {
      *out_snap = snap;
      return 1;
    }
  }
  return 0;
}

int adsp_os_media_permit_read_valid(const struct adsp_permit_shm *shm,
                                    const struct adsp_permit_tuple *expected,
                                    uint64_t now_ms, uint64_t block_ms,
                                    struct adsp_permit_snapshot *out_snap) {
  if (!shm || !expected) return 0;
  struct adsp_permit_snapshot snap;
  if (!adsp_os_media_permit_read_snapshot(shm, &snap)) {
    return 0;
  }
  if (!tuple_matches(&snap.tuple, expected)) {
    return 0;
  }
  if (snap.valid != 1ULL || snap.rail_ok != 1ULL || snap.expires_ms == 0ULL) {
    return 0;
  }
  /* Checked overflow-free expiry: block_ms > 0 && now_ms + block_ms <= expires_ms. */
  if (block_ms == 0ULL || block_ms > UINT64_MAX - now_ms) {
    return 0;
  }
  uint64_t end_ms = now_ms + block_ms;
  if (end_ms > snap.expires_ms || now_ms >= snap.expires_ms) {
    return 0;
  }
  if (out_snap) {
    *out_snap = snap;
  }
  return 1;
}

int adsp_os_media_ring_init(struct adsp_os_media_ring *ring,
                            const struct adsp_permit_shm *permit_shm) {
  if (!ring || !permit_shm) return ADSP_OS_MEDIA_ERR_ARG;
  atomic_store_explicit(&ring->head, 0ULL, memory_order_relaxed);
  atomic_store_explicit(&ring->tail, 0ULL, memory_order_relaxed);
  atomic_store_explicit(&ring->dropped_blocks, 0ULL, memory_order_relaxed);
  ring->permit_shm = permit_shm;
  for (uint32_t s = 0u; s < ADSP_OS_MEDIA_RING_SLOTS; ++s) {
    ring->slots[s].rev_gen = 0ULL;
    ring->slots[s].capture_ms = 0ULL;
    ring->slots[s].frames = 0u;
    ring->slots[s].validity = 0u;
    zero_f32(ring->slots[s].pcm, ADSP_OS_MEDIA_MAX_FRAMES);
  }
  atomic_thread_fence(memory_order_release);
  return ADSP_OS_MEDIA_OK;
}

uint64_t adsp_os_media_ring_occupancy(const struct adsp_os_media_ring *ring) {
  if (!ring) return 0ULL;
  uint64_t t = atomic_load_explicit(&ring->tail, memory_order_acquire);
  uint64_t h = atomic_load_explicit(&ring->head, memory_order_acquire);
  if (h < t) return 0ULL;
  uint64_t occ = h - t;
  return occ > (uint64_t)ADSP_OS_MEDIA_RING_SLOTS ? (uint64_t)ADSP_OS_MEDIA_RING_SLOTS : occ;
}

uint64_t adsp_os_media_ring_dropped(const struct adsp_os_media_ring *ring) {
  if (!ring) return 0ULL;
  return atomic_load_explicit(&ring->dropped_blocks, memory_order_acquire);
}

int adsp_os_media_ring_produce_ex(struct adsp_os_media_ring *ring,
                                  const struct adsp_permit_tuple *expected,
                                  const float *src_pcm, uint32_t frames,
                                  uint64_t now_ms, uint64_t block_ms,
                                  adsp_os_media_hook_fn mid_copy_hook,
                                  void *hook_ctx) {
  if (!ring || !ring->permit_shm || !expected || !src_pcm ||
      frames == 0u || frames > ADSP_OS_MEDIA_MAX_FRAMES) {
    return ADSP_OS_MEDIA_ERR_ARG;
  }
  uint64_t head = atomic_load_explicit(&ring->head, memory_order_relaxed);
  uint64_t tail = atomic_load_explicit(&ring->tail, memory_order_acquire);
  if ((head - tail) >= (uint64_t)ADSP_OS_MEDIA_RING_SLOTS) {
    /* Ring full: drop-and-count policy, NEVER overwrite an unconsumed slot.
     * Single producer owns dropped_blocks -> plain relaxed load+store avoids RMW libcalls. */
    uint64_t d = atomic_load_explicit(&ring->dropped_blocks, memory_order_relaxed);
    atomic_store_explicit(&ring->dropped_blocks, d + 1ULL, memory_order_release);
    return ADSP_OS_MEDIA_DROPPED_FULL;
  }

  struct adsp_os_media_block *slot = &ring->slots[head & (uint64_t)ADSP_OS_MEDIA_RING_MASK];

  /* Step 1: Validate permit BEFORE copying PCM into producer-owned slot. */
  struct adsp_permit_snapshot snap0;
  if (!adsp_os_media_permit_read_valid(ring->permit_shm, expected, now_ms, block_ms, &snap0)) {
    zero_f32(slot->pcm, ADSP_OS_MEDIA_MAX_FRAMES);
    slot->rev_gen = 0ULL;
    slot->capture_ms = now_ms;
    slot->frames = frames;
    slot->validity = 0u;
    atomic_store_explicit(&ring->head, head + 1ULL, memory_order_release);
    return ADSP_OS_MEDIA_MUTED_PRE;
  }

  /* Step 2: Copy PCM into producer-owned slot. */
  copy_f32(slot->pcm, src_pcm, frames);
  if (frames < ADSP_OS_MEDIA_MAX_FRAMES) {
    zero_f32(slot->pcm + frames, ADSP_OS_MEDIA_MAX_FRAMES - frames);
  }
  if (mid_copy_hook) {
    mid_copy_hook(hook_ctx);
  }

  /* Step 3: Revalidate permit AND revocation_gen == g0 AFTER copy before releasing head. */
  struct adsp_permit_snapshot snap1;
  if (!adsp_os_media_permit_read_valid(ring->permit_shm, expected, now_ms, block_ms, &snap1) ||
      snap1.revocation_gen != snap0.revocation_gen) {
    zero_f32(slot->pcm, ADSP_OS_MEDIA_MAX_FRAMES);
    slot->rev_gen = 0ULL;
    slot->capture_ms = now_ms;
    slot->frames = frames;
    slot->validity = 0u;
    atomic_store_explicit(&ring->head, head + 1ULL, memory_order_release);
    return ADSP_OS_MEDIA_MUTED_POST;
  }

  slot->rev_gen = snap0.revocation_gen;
  slot->capture_ms = now_ms;
  slot->frames = frames;
  slot->validity = 1u;
  atomic_store_explicit(&ring->head, head + 1ULL, memory_order_release);
  return ADSP_OS_MEDIA_OK;
}

int adsp_os_media_ring_produce(struct adsp_os_media_ring *ring,
                               const struct adsp_permit_tuple *expected,
                               const float *src_pcm, uint32_t frames,
                               uint64_t now_ms, uint64_t block_ms) {
  return adsp_os_media_ring_produce_ex(ring, expected, src_pcm, frames,
                                       now_ms, block_ms, NULL, NULL);
}

int adsp_os_media_ring_consume(struct adsp_os_media_ring *ring,
                               const struct adsp_permit_tuple *expected,
                               uint64_t now_ms, uint64_t block_ms,
                               float *out_capture, uint32_t *out_frames,
                               uint32_t *out_validity) {
  if (!ring || !ring->permit_shm || !expected || !out_capture ||
      !out_frames || !out_validity) {
    return ADSP_OS_MEDIA_ERR_ARG;
  }
  uint64_t head = atomic_load_explicit(&ring->head, memory_order_acquire);
  uint64_t tail = atomic_load_explicit(&ring->tail, memory_order_relaxed);
  if (tail == head) {
    *out_frames = 0u;
    *out_validity = 0u;
    return ADSP_OS_MEDIA_EMPTY;
  }

  struct adsp_os_media_block *slot = &ring->slots[tail & (uint64_t)ADSP_OS_MEDIA_RING_MASK];
  uint32_t n = slot->frames;
  if (n > ADSP_OS_MEDIA_MAX_FRAMES) {
    n = ADSP_OS_MEDIA_MAX_FRAMES;
  }
  uint32_t slot_valid = slot->validity;
  uint64_t slot_rev_gen = slot->rev_gen;

  /* Consumer callback-entry revalidation against live seqlock permit page. */
  struct adsp_permit_snapshot snap;
  int permit_ok = adsp_os_media_permit_read_valid(ring->permit_shm, expected,
                                                  now_ms, block_ms, &snap);
  int authorized = (n > 0u) && (slot_valid == 1u) && permit_ok && (snap.revocation_gen == slot_rev_gen);
  if (authorized) {
    copy_f32(out_capture, slot->pcm, n);
    *out_frames = n;
    *out_validity = 1u;
  } else {
    zero_f32(out_capture, n);
    *out_frames = n;
    *out_validity = 0u;
  }

  /* Scrub consumed slot PCM & metadata before returning ownership to producer. */
  zero_f32(slot->pcm, ADSP_OS_MEDIA_MAX_FRAMES);
  slot->validity = 0u;
  slot->rev_gen = 0ULL;
  slot->frames = 0u;
  atomic_store_explicit(&ring->tail, tail + 1ULL, memory_order_release);
  return authorized ? ADSP_OS_MEDIA_OK : ADSP_OS_MEDIA_MUTED_PRE;
}

int adsp_os_media_consume_and_process(struct adsp_os_media_ring *ring,
                                      const struct adsp_permit_tuple *expected,
                                      uint64_t now_ms, uint64_t block_ms,
                                      const float *far_end, uint32_t frames_cap,
                                      float *out_speaker, float *out_send,
                                      uint32_t *out_frames,
                                      adsp_os_media_process_fn process_fn,
                                      void *slab,
                                      adsp_os_media_hook_fn post_auth_hook,
                                      void *hook_ctx) {
  if (!ring || !expected || !far_end || !out_speaker || !out_send || !out_frames ||
      frames_cap == 0u || frames_cap > ADSP_OS_MEDIA_MAX_FRAMES ||
      (process_fn != NULL && slab == NULL)) {
    return ADSP_OS_MEDIA_ERR_ARG;
  }

  float cap_buf[ADSP_OS_MEDIA_MAX_FRAMES];
  float val_buf[ADSP_OS_MEDIA_MAX_FRAMES];
  uint32_t n = 0u;
  uint32_t validity = 0u;

  int rc = adsp_os_media_ring_consume(ring, expected, now_ms, block_ms,
                                      cap_buf, &n, &validity);
  if (rc == ADSP_OS_MEDIA_EMPTY) {
    *out_frames = 0u;
    return ADSP_OS_MEDIA_EMPTY;
  }
  if (rc < 0) {
    return rc;
  }
  if (n > frames_cap) {
    n = frames_cap;
  }
  *out_frames = n;

  if (rc == ADSP_OS_MEDIA_OK && validity == 1u && n > 0u) {
    /* Callback-entry authorization succeeded; any revocation arriving now hits the bounded
     * single in-flight block window, while the very next callback outputs exact zeros. */
    if (post_auth_hook) {
      post_auth_hook(hook_ctx);
    }
    fill_f32(val_buf, n, 1.0f);
    if (process_fn) {
      const float *ins[3] = { cap_buf, far_end, val_buf };
      float *outs[2] = { out_speaker, out_send };
      if (process_fn(slab, ins, outs, n) != 0) {
        zero_f32(out_speaker, n);
        zero_f32(out_send, n);
        return ADSP_OS_MEDIA_ERR_ARG;
      }
    } else {
      copy_f32(out_speaker, far_end, n);
      copy_f32(out_send, cap_buf, n);
    }
    return ADSP_OS_MEDIA_OK;
  }

  /* Unauthorized/revoked: mute capture AND send immediately to exact zeros. */
  zero_f32(cap_buf, n);
  zero_f32(val_buf, n);
  if (process_fn && n > 0u) {
    const float *ins[3] = { cap_buf, far_end, val_buf };
    float *outs[2] = { out_speaker, out_send };
    (void)process_fn(slab, ins, outs, n);
  } else {
    copy_f32(out_speaker, far_end, n);
  }
  zero_f32(out_send, n);
  return ADSP_OS_MEDIA_MUTED_PRE;
}
