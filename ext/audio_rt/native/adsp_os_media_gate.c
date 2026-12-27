/* ext/audio_rt/native/adsp_os_media_gate.c -- Callback boundary for the wait-free media ring.
 * Permit and ring state are exported by adsp_os_media_state.als, the hidden leaves in
 * adsp_os_media_gate_s.aln move and scrub blocks, and adsp_os_media_gate_leaf_s.aln makes every
 * argument, permit, authorization, cap, and mute decision. This unit remains only because Typed
 * Alien-S has no indirect C calls: it owns the stack buffers a kernel sees and invokes the hooks
 * and kernels that a leaf step asks for. It needs no libc or locks.
 *
 * Build the state exports without --hidden and the block leaves with --hidden --allow-fp-simd,
 * both with --verify-ir --emit-leaf-sigs. Build the gate steps with --alien-s --hidden
 * --allow-fp-simd --verify-ir --emit-header adsp_os_media_gate_leaf_s.h and
 * --allow-extern-leaf adsp_s_omg_prod_begin:3:gpr,adsp_s_omg_prod_copy:4:gpr,
 * adsp_s_omg_prod_commit:6:gpr,adsp_s_omg_cons_peek:3:gpr,adsp_s_omg_cons_finish:5:gpr,
 * adsp_s_omg_u32_op:4:gpr,adsp_os_media_permit_read_valid:5:gpr (as one argument). */
#include "adsp_os_media_gate.h"
#include "adsp_os_media_gate_leaf_s.h"

/* Gate steps at or above this value ask the wrapper to run the kernel; smaller values are final. */
#define OMG_CALL_KERNEL 10

#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_os_media_gate requires a little-endian target"
#endif

_Static_assert(sizeof(void *) == 8 && sizeof(float) == 4 &&
                   sizeof(struct adsp_permit_tuple) == 48 &&
                   sizeof(struct adsp_permit_shm) == 88 && offsetof(struct adsp_permit_shm, seq) == 0 &&
                   offsetof(struct adsp_permit_shm, boot_id) == 8 && offsetof(struct adsp_permit_shm, expires_ms) == 56 &&
                   offsetof(struct adsp_permit_shm, revocation_gen) == 64 && offsetof(struct adsp_permit_shm, valid) == 72 &&
                   offsetof(struct adsp_permit_shm, rail_ok) == 80 && sizeof(struct adsp_permit_snapshot) == 88 &&
                   offsetof(struct adsp_permit_snapshot, tuple) == 8 &&
                   offsetof(struct adsp_permit_snapshot, revocation_gen) == 64 &&
                   offsetof(struct adsp_permit_snapshot, rail_ok) == 80 &&
                   sizeof(struct adsp_os_media_block) == 3864 && offsetof(struct adsp_os_media_block, frames) == 16 &&
                   offsetof(struct adsp_os_media_block, validity) == 20 && offsetof(struct adsp_os_media_block, pcm) == 24 &&
                   sizeof(struct adsp_os_media_ring) == 15744 && offsetof(struct adsp_os_media_ring, head) == 0 &&
                   offsetof(struct adsp_os_media_ring, tail) == 128 && offsetof(struct adsp_os_media_ring, dropped_blocks) == 256 &&
                   offsetof(struct adsp_os_media_ring, permit_shm) == 264 && offsetof(struct adsp_os_media_ring, slots) == 272 &&
                   ADSP_OS_MEDIA_RING_SLOTS == 4u && ADSP_OS_MEDIA_MAX_FRAMES == 960u &&
                   ADSP_OS_MEDIA_SEQLOCK_RETRIES == 64u && ADSP_OS_MEDIA_ERR_ARG == -1 &&
                   ADSP_OS_MEDIA_OK == 0 && ADSP_OS_MEDIA_MUTED_PRE == 1 && ADSP_OS_MEDIA_MUTED_POST == 2 &&
                   ADSP_OS_MEDIA_DROPPED_FULL == 3 && ADSP_OS_MEDIA_EMPTY == 4,
               "adsp_os_media_gate ABI layout/constant mismatch");

int adsp_os_media_ring_produce_ex(struct adsp_os_media_ring *ring, const struct adsp_permit_tuple *expected,
                                  const float *src_pcm, uint32_t frames, uint64_t now_ms, uint64_t block_ms,
                                  adsp_os_media_hook_fn mid_copy_hook, void *hook_ctx) {
  uint64_t snap[11];
  int64_t step = adsp_s_omg_gate_prod_pre((uint8_t *)ring, (int64_t)sizeof(*ring),
                                          (const uint64_t *)expected, src_pcm, (int64_t)frames,
                                          (int64_t)now_ms, (int64_t)block_ms, snap);
  if (step != 0) return (int)step;
  if (mid_copy_hook) mid_copy_hook(hook_ctx);
  return (int)adsp_s_omg_gate_prod_post((uint8_t *)ring, (int64_t)sizeof(*ring),
                                        (const uint64_t *)expected, (int64_t)frames,
                                        (int64_t)now_ms, (int64_t)block_ms, snap);
}

int adsp_os_media_ring_produce(struct adsp_os_media_ring *ring, const struct adsp_permit_tuple *expected,
                               const float *src_pcm, uint32_t frames, uint64_t now_ms, uint64_t block_ms) {
  return adsp_os_media_ring_produce_ex(ring, expected, src_pcm, frames, now_ms, block_ms, NULL, NULL);
}

int adsp_os_media_ring_consume(struct adsp_os_media_ring *ring, const struct adsp_permit_tuple *expected,
                               uint64_t now_ms, uint64_t block_ms, float *out_capture,
                               uint32_t *out_frames, uint32_t *out_validity) {
  uint64_t scratch[11];
  return (int)adsp_s_omg_gate_consume((uint8_t *)ring, (int64_t)sizeof(*ring),
                                      (const uint64_t *)expected, (int64_t)now_ms, (int64_t)block_ms,
                                      out_capture, out_frames, out_validity, scratch);
}

int adsp_os_media_consume_and_process(struct adsp_os_media_ring *ring, const struct adsp_permit_tuple *expected,
                                      uint64_t now_ms, uint64_t block_ms, const float *far_end, uint32_t frames_cap,
                                      float *out_speaker, float *out_send, uint32_t *out_frames,
                                      adsp_os_media_process_fn process_fn, void *slab,
                                      adsp_os_media_hook_fn post_auth_hook, void *hook_ctx) {
  float cap_buf[ADSP_OS_MEDIA_MAX_FRAMES], val_buf[ADSP_OS_MEDIA_MAX_FRAMES];
  uint64_t scratch[11];
  uint32_t validity = 0u, n = 0u;
  /* The leaf caps a local count and rejects a null out_frames, so publish the count once below. */
  int64_t step = adsp_s_omg_gate_proc_begin(
      (uint8_t *)ring, (int64_t)sizeof(*ring), (const uint64_t *)expected, (int64_t)now_ms,
      (int64_t)block_ms, far_end, (int64_t)frames_cap, out_speaker, out_send, out_frames ? &n : NULL,
      process_fn != NULL, slab != NULL, cap_buf, &validity, scratch);
  if (step < 0) return (int)step;
  *out_frames = n;
  if (step == ADSP_OS_MEDIA_EMPTY) return (int)step;
  const float *ins[3] = { cap_buf, far_end, val_buf };
  float *outs[2] = { out_speaker, out_send };
  if (step == 0 && post_auth_hook) post_auth_hook(hook_ctx);
  step = adsp_s_omg_gate_proc_prepare(step, cap_buf, val_buf, far_end, out_speaker, out_send,
                                      (int64_t)n, process_fn != NULL);
  if (step < OMG_CALL_KERNEL) return (int)step;
  int32_t process_rc = process_fn(slab, ins, outs, n);
  return (int)adsp_s_omg_gate_proc_finish(step, process_rc, out_speaker, out_send, (int64_t)n);
}
