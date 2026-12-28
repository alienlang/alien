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

/* A proc_prepare step >= this value runs the kernel; smaller ones are final. */
#define OMG_CALL_KERNEL 10

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_os_media_gate requires a little-endian target"
#endif

/* Field f is at byte o in C and in the leaf header. ABI_IS also requires exact type T. */
#define ABI_SIZE(t, n) (sizeof(struct adsp_##t) == n && adsp_##t##_SIZEOF == n)
#define ABI_AT(t, f, o) (offsetof(struct adsp_##t, f) == o && adsp_##t##_OFF_##f == o)
#define ABI_IS(t, f, o, T) (ABI_AT(t, f, o) && _Generic(&((struct adsp_##t *)0)->f, T *: 1, default: 0))
#define ABI_ID(t, o, T) (ABI_IS(t, boot_id, o, T) && ABI_IS(t, sensor, o + 8, T) && ABI_IS(t, sess_id, o + 16, T) && \
  ABI_IS(t, sess_epoch, o + 24, T) && ABI_IS(t, power_epoch, o + 32, T) && ABI_IS(t, display_epoch, o + 40, T))
#define ABI_PERMIT(t, T) (ABI_SIZE(t, 88) && ABI_IS(t, seq, 0, T) && ABI_IS(t, expires_ms, 56, T) && \
  ABI_IS(t, revocation_gen, 64, T) && ABI_IS(t, valid, 72, T) && ABI_IS(t, rail_ok, 80, T))
#define ABI_VAL(n, v) (ADSP_OS_MEDIA_##n == v)
_Static_assert(sizeof(void *) == 8 && sizeof(float) == 4 && ABI_SIZE(permit_tuple, 48) &&
  ABI_ID(permit_tuple, 0, uint64_t) && ABI_PERMIT(permit_snapshot, uint64_t) &&
  ABI_IS(permit_snapshot, tuple, 8, struct adsp_permit_tuple) &&
  ABI_PERMIT(permit_shm, _Atomic uint64_t) && ABI_ID(permit_shm, 8, _Atomic uint64_t) &&
  ABI_SIZE(os_media_block, 3864) && ABI_AT(os_media_block, rev_gen, 0) && ABI_AT(os_media_block, capture_ms, 8) &&
  ABI_AT(os_media_block, frames, 16) && ABI_AT(os_media_block, validity, 20) && ABI_AT(os_media_block, pcm, 24) &&
  ABI_SIZE(os_media_ring, 15744) && _Alignof(struct adsp_os_media_ring) == 128 &&
  ABI_AT(os_media_ring, head, 0) && ABI_AT(os_media_ring, tail, 128) && ABI_AT(os_media_ring, dropped_blocks, 256) &&
  ABI_AT(os_media_ring, permit_shm, 264) && ABI_AT(os_media_ring, slots, 272) &&
  ABI_VAL(RING_SLOTS, 4u) && ABI_VAL(MAX_FRAMES, 960u) && ABI_VAL(SEQLOCK_RETRIES, 64u) && ABI_VAL(ERR_ARG, -1) &&
  ABI_VAL(OK, 0) && ABI_VAL(MUTED_PRE, 1) && ABI_VAL(MUTED_POST, 2) && ABI_VAL(DROPPED_FULL, 3) && ABI_VAL(EMPTY, 4),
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
  /* The leaf caps a local count and rejects a null out_frames, so publish it below. */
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
