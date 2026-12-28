/* C callback adapter for the wait-free media ring. Build adsp_os_media_gate_leaf_s.aln
 * for the native target with --alien-s -O2 --verify-ir and --quoted-def for each entry:
 * media-state: --emit-leaf-sigs
 * media-blocks: --hidden --allow-fp-simd --emit-leaf-sigs
 * media-gate: --hidden --allow-fp-simd --emit-header adsp_os_media_gate_leaf_s.h and
 * --allow-extern-leaf adsp_s_omg_prod_begin:3:gpr,adsp_s_omg_prod_copy:4:gpr,
 * adsp_s_omg_prod_commit:6:gpr,adsp_s_omg_cons_peek:3:gpr,adsp_s_omg_cons_finish:5:gpr,
 * adsp_s_omg_u32_op:4:gpr,adsp_os_media_permit_read_valid:5:gpr (one argument). */
#include "adsp_os_media_gate.h"
#include "adsp_os_media_gate_leaf_s.h"

/* Gate steps at or above this value ask the wrapper to run the kernel; smaller values are final. */
#define OMG_CALL_KERNEL 10

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_os_media_gate requires a little-endian target"
#endif

#define ABI_SIZE(t) (sizeof(struct t) == t##_SIZEOF)
#define ABI_FIELD(t, f) (offsetof(struct t, f) == t##_OFF_##f)
#define ABI_IDENTITY(t) (ABI_FIELD(t, boot_id) && ABI_FIELD(t, sensor) && ABI_FIELD(t, sess_id) && \
                         ABI_FIELD(t, sess_epoch) && ABI_FIELD(t, power_epoch) && ABI_FIELD(t, display_epoch))
#define ABI_PERMIT(t) (ABI_FIELD(t, seq) && ABI_FIELD(t, expires_ms) && ABI_FIELD(t, revocation_gen) && \
                       ABI_FIELD(t, valid) && ABI_FIELD(t, rail_ok))

_Static_assert(sizeof(void *) == 8 && sizeof(float) == 4 &&
               ABI_SIZE(adsp_permit_tuple) && ABI_IDENTITY(adsp_permit_tuple) &&
               ABI_SIZE(adsp_permit_shm) && ABI_IDENTITY(adsp_permit_shm) && ABI_PERMIT(adsp_permit_shm) &&
               ABI_SIZE(adsp_permit_snapshot) && ABI_FIELD(adsp_permit_snapshot, tuple) && ABI_PERMIT(adsp_permit_snapshot) &&
               ABI_SIZE(adsp_os_media_block) && ABI_FIELD(adsp_os_media_block, rev_gen) &&
               ABI_FIELD(adsp_os_media_block, capture_ms) && ABI_FIELD(adsp_os_media_block, frames) &&
               ABI_FIELD(adsp_os_media_block, validity) && ABI_FIELD(adsp_os_media_block, pcm) &&
               ABI_SIZE(adsp_os_media_ring) && _Alignof(struct adsp_os_media_ring) == 128 &&
               ABI_FIELD(adsp_os_media_ring, head) && ABI_FIELD(adsp_os_media_ring, tail) &&
               ABI_FIELD(adsp_os_media_ring, dropped_blocks) && ABI_FIELD(adsp_os_media_ring, permit_shm) &&
               ABI_FIELD(adsp_os_media_ring, slots) && ADSP_OS_MEDIA_RING_SLOTS == 4u &&
               ADSP_OS_MEDIA_MAX_FRAMES == 960u && ADSP_OS_MEDIA_SEQLOCK_RETRIES == 64u &&
               ADSP_OS_MEDIA_ERR_ARG == -1 && ADSP_OS_MEDIA_OK == 0 && ADSP_OS_MEDIA_MUTED_PRE == 1 &&
               ADSP_OS_MEDIA_MUTED_POST == 2 && ADSP_OS_MEDIA_DROPPED_FULL == 3 && ADSP_OS_MEDIA_EMPTY == 4,
               "adsp_os_media_gate ABI layout/constant mismatch");

typedef uint64_t permit_scratch[adsp_permit_snapshot_SIZEOF / sizeof(uint64_t)];

int adsp_os_media_ring_produce_ex(struct adsp_os_media_ring *ring, const struct adsp_permit_tuple *expected,
                                  const float *src_pcm, uint32_t frames, uint64_t now_ms, uint64_t block_ms,
                                  adsp_os_media_hook_fn mid_copy_hook, void *hook_ctx) {
  permit_scratch snap;
  int64_t step = adsp_s_omg_gate_prod_pre((uint8_t *)ring, sizeof(*ring),
                                          (const uint64_t *)expected, src_pcm, frames,
                                          (int64_t)now_ms, (int64_t)block_ms, snap);
  if (step != 0) return (int)step;
  if (mid_copy_hook) mid_copy_hook(hook_ctx);
  return (int)adsp_s_omg_gate_prod_post((uint8_t *)ring, sizeof(*ring),
                                        (const uint64_t *)expected, frames,
                                        (int64_t)now_ms, (int64_t)block_ms, snap);
}

int adsp_os_media_ring_produce(struct adsp_os_media_ring *ring, const struct adsp_permit_tuple *expected,
                               const float *src_pcm, uint32_t frames, uint64_t now_ms, uint64_t block_ms) {
  return adsp_os_media_ring_produce_ex(ring, expected, src_pcm, frames, now_ms, block_ms, NULL, NULL);
}

int adsp_os_media_ring_consume(struct adsp_os_media_ring *ring, const struct adsp_permit_tuple *expected,
                               uint64_t now_ms, uint64_t block_ms, float *out_capture,
                               uint32_t *out_frames, uint32_t *out_validity) {
  permit_scratch scratch;
  return (int)adsp_s_omg_gate_consume((uint8_t *)ring, sizeof(*ring),
                                      (const uint64_t *)expected, (int64_t)now_ms, (int64_t)block_ms,
                                      out_capture, out_frames, out_validity, scratch);
}

int adsp_os_media_consume_and_process(struct adsp_os_media_ring *ring, const struct adsp_permit_tuple *expected,
                                      uint64_t now_ms, uint64_t block_ms, const float *far_end, uint32_t frames_cap,
                                      float *out_speaker, float *out_send, uint32_t *out_frames,
                                      adsp_os_media_process_fn process_fn, void *slab,
                                      adsp_os_media_hook_fn post_auth_hook, void *hook_ctx) {
  float cap_buf[ADSP_OS_MEDIA_MAX_FRAMES], val_buf[ADSP_OS_MEDIA_MAX_FRAMES];
  permit_scratch scratch;
  uint32_t n = 0;
  /* The leaf caps a local count and rejects a null out_frames, so publish the count once below. */
  int64_t step = adsp_s_omg_gate_proc_begin(
      (uint8_t *)ring, sizeof(*ring), (const uint64_t *)expected, (int64_t)now_ms, (int64_t)block_ms,
      far_end, frames_cap, out_speaker, out_send, out_frames ? &n : NULL,
      process_fn != NULL, slab != NULL, cap_buf, scratch);
  if (step < 0) return (int)step;
  *out_frames = n;
  if (step == ADSP_OS_MEDIA_EMPTY) return (int)step;
  if (step == 0 && post_auth_hook) post_auth_hook(hook_ctx);
  step = adsp_s_omg_gate_proc_prepare(step, cap_buf, val_buf, far_end, out_speaker, out_send,
                                      n, process_fn != NULL);
  if (step < OMG_CALL_KERNEL) return (int)step;
  const float *ins[] = { cap_buf, far_end, val_buf };
  float *outs[] = { out_speaker, out_send };
  return (int)adsp_s_omg_gate_proc_finish(step, process_fn(slab, ins, outs, n), out_speaker, out_send, n);
}
