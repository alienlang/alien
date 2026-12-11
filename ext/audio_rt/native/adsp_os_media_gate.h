/* ext/audio_rt/native/adsp_os_media_gate.h -- Wait-free 4-slot SPSC block ring and Boehm (2012)
 * fenced C11 seqlock permit gate bridging AlienOS os_media permits into audited audio_rt kernels
 * (docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md section 5, Track C).
 *
 * Zero locks, zero dynamic allocation, zero libc dependency, zero __atomic_* libcalls.
 */
#ifndef ALIEN_AUDIO_RT_ADSP_OS_MEDIA_GATE_H
#define ALIEN_AUDIO_RT_ADSP_OS_MEDIA_GATE_H

#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
#error "adsp_os_media_gate.h requires C11 <stdatomic.h>"
#endif

_Static_assert(ATOMIC_LLONG_LOCK_FREE == 2,
               "64-bit C11 atomics must be always lock-free for adsp_permit_shm");
_Static_assert(sizeof(_Atomic uint64_t) == 8 && _Alignof(_Atomic uint64_t) == 8,
               "_Atomic uint64_t ABI mismatch");

#define ADSP_OS_MEDIA_RING_SLOTS 4u
#define ADSP_OS_MEDIA_RING_MASK (ADSP_OS_MEDIA_RING_SLOTS - 1u)
#define ADSP_OS_MEDIA_MAX_FRAMES 960u
#define ADSP_OS_MEDIA_SEQLOCK_RETRIES 64u

#define ADSP_OS_MEDIA_OK 0
#define ADSP_OS_MEDIA_MUTED_PRE 1
#define ADSP_OS_MEDIA_MUTED_POST 2
#define ADSP_OS_MEDIA_DROPPED_FULL 3
#define ADSP_OS_MEDIA_EMPTY 4
#define ADSP_OS_MEDIA_ERR_ARG -1

/* 6-tuple capture identity matching os-media-permit-read-valid-p. */
struct adsp_permit_tuple {
  uint64_t boot_id;
  uint64_t sensor;
  uint64_t sess_id;
  uint64_t sess_epoch;
  uint64_t power_epoch;
  uint64_t display_epoch;
};

/* Consistent snapshot decoded from struct adsp_permit_shm under the Boehm fenced seqlock. */
struct adsp_permit_snapshot {
  uint64_t seq;
  struct adsp_permit_tuple tuple;
  uint64_t expires_ms;
  uint64_t revocation_gen;
  uint64_t valid;
  uint64_t rail_ok;
};

/* Shared-memory capture permit page: every field is _Atomic uint64_t (lock-free, zero data races). */
struct adsp_permit_shm {
  _Atomic uint64_t seq;
  _Atomic uint64_t boot_id;
  _Atomic uint64_t sensor;
  _Atomic uint64_t sess_id;
  _Atomic uint64_t sess_epoch;
  _Atomic uint64_t power_epoch;
  _Atomic uint64_t display_epoch;
  _Atomic uint64_t expires_ms;
  _Atomic uint64_t revocation_gen;
  _Atomic uint64_t valid;
  _Atomic uint64_t rail_ok;
};

/* One 20 ms (<= 960 frames @ 48 kHz) mono capture block owned exclusively by producer or consumer. */
struct adsp_os_media_block {
  uint64_t rev_gen;
  uint64_t capture_ms;
  uint32_t frames;
  uint32_t validity;
  float pcm[ADSP_OS_MEDIA_MAX_FRAMES];
};

/* Wait-free 4-slot SPSC block ring with exclusive head/tail slot ownership and drop-when-full policy. */
struct adsp_os_media_ring {
  _Alignas(128) _Atomic uint64_t head;
  _Alignas(128) _Atomic uint64_t tail;
  _Alignas(128) _Atomic uint64_t dropped_blocks;
  const struct adsp_permit_shm *permit_shm;
  struct adsp_os_media_block slots[ADSP_OS_MEDIA_RING_SLOTS];
};

/* Kernel _process callback signature matching ADSP_DECLARE_KERNEL. */
typedef int32_t (*adsp_os_media_process_fn)(void *slab, const float *const *in,
                                            float *const *out, uint32_t frames);

/* Optional deterministic test hook invoked during mid-copy or post-authorization windows. */
typedef void (*adsp_os_media_hook_fn)(void *ctx);

/* Initialize a permit shared-memory page to an even revoked state (seq = 0, valid = 0, rail_ok = 0). */
void adsp_os_media_permit_init(struct adsp_permit_shm *shm);

/* Single-writer Boehm (2012) fenced C11 seqlock publication of a capture permit update.
 * Sequence: store(seq, s+1, RELAXED) -> fence(RELEASE) -> relaxed field stores -> store(seq, s+2, RELEASE). */
void adsp_os_media_permit_publish(struct adsp_permit_shm *shm,
                                  const struct adsp_permit_tuple *tuple,
                                  uint64_t expires_ms, uint64_t revocation_gen,
                                  uint64_t valid, uint64_t rail_ok);

/* Bounded (<= 64 retries) Boehm (2012) fenced C11 seqlock consistent snapshot reader.
 * Returns 1 and writes *out_snap on a consistent even snapshot; returns 0 (fail closed) on exhaustion. */
int adsp_os_media_permit_read_snapshot(const struct adsp_permit_shm *shm,
                                       struct adsp_permit_snapshot *out_snap);

/* Bounded (<= 64 retries) permit validation checking consistent seqlock snapshot, exact 6-tuple identity,
 * valid == 1, rail_ok == 1, and overflow-checked (now_ms + block_ms <= expires_ms).
 * Returns 1 if valid (writing *out_snap when non-NULL), 0 otherwise (fail closed to mute). */
int adsp_os_media_permit_read_valid(const struct adsp_permit_shm *shm,
                                    const struct adsp_permit_tuple *expected,
                                    uint64_t now_ms, uint64_t block_ms,
                                    struct adsp_permit_snapshot *out_snap);

/* Initialize a 4-slot wait-free SPSC block ring bound to permit_shm. Returns 0 on success, -1 on error. */
int adsp_os_media_ring_init(struct adsp_os_media_ring *ring,
                            const struct adsp_permit_shm *permit_shm);

/* Read current ring occupancy (head - tail). */
uint64_t adsp_os_media_ring_occupancy(const struct adsp_os_media_ring *ring);

/* Read total blocks dropped because the 4-slot ring was full (never overwriting unconsumed slots). */
uint64_t adsp_os_media_ring_dropped(const struct adsp_os_media_ring *ring);

/* Producer publish with pre-copy permit check AND post-copy revocation_gen == g0 revalidation.
 * Drops and counts when ring full (head - tail == 4). Zeroes slot PCM and sets validity = 0 on any failure. */
int adsp_os_media_ring_produce_ex(struct adsp_os_media_ring *ring,
                                  const struct adsp_permit_tuple *expected,
                                  const float *src_pcm, uint32_t frames,
                                  uint64_t now_ms, uint64_t block_ms,
                                  adsp_os_media_hook_fn mid_copy_hook,
                                  void *hook_ctx);

/* Standard producer publish (mid_copy_hook == NULL). */
int adsp_os_media_ring_produce(struct adsp_os_media_ring *ring,
                               const struct adsp_permit_tuple *expected,
                               const float *src_pcm, uint32_t frames,
                               uint64_t now_ms, uint64_t block_ms);

/* Consumer pop with callback-entry permit revalidation (checking revocation_gen == slot.rev_gen).
 * Mutes out_capture to exact zeros and sets *out_validity = 0 immediately on any failure. */
int adsp_os_media_ring_consume(struct adsp_os_media_ring *ring,
                               const struct adsp_permit_tuple *expected,
                               uint64_t now_ms, uint64_t block_ms,
                               float *out_capture, uint32_t *out_frames,
                               uint32_t *out_validity);

/* Consumer callback runner bridging one block from ring into a 3-in/2-out voice-capture kernel
 * ([capture, far_end, capture_validity] -> [speaker, send]). Mutes BOTH capture and send immediately
 * on authorization failure; optional post_auth_hook exercises the bounded single in-flight block window. */
int adsp_os_media_consume_and_process(struct adsp_os_media_ring *ring,
                                      const struct adsp_permit_tuple *expected,
                                      uint64_t now_ms, uint64_t block_ms,
                                      const float *far_end, uint32_t frames_cap,
                                      float *out_speaker, float *out_send,
                                      uint32_t *out_frames,
                                      adsp_os_media_process_fn process_fn,
                                      void *slab,
                                      adsp_os_media_hook_fn post_auth_hook,
                                      void *hook_ctx);

#endif /* ALIEN_AUDIO_RT_ADSP_OS_MEDIA_GATE_H */
