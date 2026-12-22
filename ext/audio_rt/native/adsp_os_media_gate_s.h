/* Private internal prototypes for freestanding Typed Alien-S os_media gate leaves
 * (`ext/audio_rt/native/adsp_os_media_gate_s.aln`, compiled via `--alien-s --hidden -O2 --verify-ir`). */
#ifndef ALIEN_AUDIO_RT_ADSP_OS_MEDIA_GATE_S_H
#define ALIEN_AUDIO_RT_ADSP_OS_MEDIA_GATE_S_H
#include <stdint.h>
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_os_media_gate_s requires a little-endian target"
#endif
#if defined(__GNUC__) || defined(__clang__)
#define ADSP_OMG_HIDDEN __attribute__((visibility("hidden")))
#else
#define ADSP_OMG_HIDDEN
#endif
ADSP_OMG_HIDDEN int64_t adsp_s_omg_permit_init(uint8_t *shm, int64_t len);
ADSP_OMG_HIDDEN int64_t adsp_s_omg_permit_pub(uint8_t *shm, int64_t len, const uint64_t *tup, const uint64_t *meta);
ADSP_OMG_HIDDEN int64_t adsp_s_omg_permit_snap(const uint8_t *shm, int64_t len, uint64_t *out);
ADSP_OMG_HIDDEN int64_t adsp_s_omg_permit_check(const uint64_t *snap, const uint64_t *exp, int64_t now_ms, int64_t block_ms);
ADSP_OMG_HIDDEN int64_t adsp_s_omg_ring_init(uint8_t *ring, int64_t len, int64_t shm_addr);
ADSP_OMG_HIDDEN int64_t adsp_s_omg_ring_occ(const uint8_t *ring, int64_t len);
ADSP_OMG_HIDDEN int64_t adsp_s_omg_ring_drop(const uint8_t *ring, int64_t len);
ADSP_OMG_HIDDEN int64_t adsp_s_omg_prod_begin(uint8_t *ring, int64_t len, int64_t frames);
ADSP_OMG_HIDDEN int64_t adsp_s_omg_prod_copy(uint8_t *ring, int64_t len, const uint32_t *src, int64_t frames);
ADSP_OMG_HIDDEN int64_t adsp_s_omg_prod_commit(uint8_t *ring, int64_t len, int64_t frames, int64_t now_ms, int64_t rev_gen, int64_t ok);
ADSP_OMG_HIDDEN int64_t adsp_s_omg_cons_peek(const uint8_t *ring, int64_t len, uint64_t *meta);
ADSP_OMG_HIDDEN int64_t adsp_s_omg_cons_finish(uint8_t *ring, int64_t len, uint32_t *out_cap, int64_t n, int64_t auth);
ADSP_OMG_HIDDEN int64_t adsp_s_omg_u32_op(uint32_t *dst, const uint32_t *src, int64_t n, int64_t val_u32);
#endif /* ALIEN_AUDIO_RT_ADSP_OS_MEDIA_GATE_S_H */
