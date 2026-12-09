/* ext/audio_rt/adsp_abi.h -- shared C11 ABI types, constants, and declarations for audio_rt kernels
 * (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.5 and 5.6). */
#ifndef ALIEN_AUDIO_RT_ADSP_ABI_H
#define ALIEN_AUDIO_RT_ADSP_ABI_H

#include <stdint.h>

#define ADSP_ABI_VERSION_V1 1u

#define ADSP_OK 0
#define ADSP_ERR_SLAB -1
#define ADSP_ERR_ARG -2
#define ADSP_ERR_FULL -3
#define ADSP_ERR_MALFORMED -4
#define ADSP_ERR_UNSTABLE -5

#define ADSP_EV_FLAG_SINGLE 0u
#define ADSP_EV_FLAG_GROUP_HEAD 1u
#define ADSP_EV_FLAG_GROUP_MEMBER 2u

#define ADSP_EV_PARAM 1u
#define ADSP_EV_PARAM_GROUP 2u
#define ADSP_EV_BANK 3u
#define ADSP_EV_BANK_COEF 4u
#define ADSP_EV_CUSTOM_BASE 16u

#define ADSP_STAT_REJECTED_CALLS 0u
#define ADSP_STAT_MALFORMED_EVENTS 1u
#define ADSP_STAT_LATE_EVENTS 2u
#define ADSP_STAT_REJECTED_BANKS 3u
#define ADSP_STAT_DROPPED_EVENTS 4u
#define ADSP_STAT_COUNT 5u

#ifndef ADSP_EVENT_DEFINED
#define ADSP_EVENT_DEFINED
struct adsp_event {
  uint16_t kind;
  uint16_t flags;
  uint32_t target;
  uint32_t when;
  uint32_t group;
  double value;
};
#endif

_Static_assert(sizeof(struct adsp_event) == 24 && _Alignof(struct adsp_event) == 8,
               "struct adsp_event ABI mismatch");

#define ADSP_DECLARE_KERNEL(p)                                                                 \
  uint32_t p##_abi_version(void);                                                              \
  uint64_t p##_layout_hash(void);                                                              \
  uint32_t p##_slab_bytes(void);                                                               \
  uint32_t p##_slab_align(void);                                                               \
  uint32_t p##_max_frames(void);                                                               \
  uint32_t p##_channels_in(void);                                                              \
  uint32_t p##_channels_out(void);                                                             \
  uint32_t p##_latency_frames(void);                                                           \
  uint32_t p##_ring_capacity(void);                                                            \
  int32_t p##_init(void *slab, uint32_t sample_rate);                                          \
  int32_t p##_param_set(void *slab, uint32_t id, double value);                                \
  int32_t p##_table_set(void *slab, uint32_t table_id, const float *data, uint32_t n);         \
  int32_t p##_bank_set(void *slab, uint32_t bank_id, const double *coeffs, uint32_t n);        \
  int32_t p##_prefault(const void *slab);                                                      \
  int32_t p##_position(const void *slab, uint32_t *pos);                                       \
  int32_t p##_ring_push_n(void *slab, const struct adsp_event *evs, uint32_t n);               \
  int32_t p##_process(void *slab, const float *const *in, float *const *out, uint32_t frames); \
  int32_t p##_process_interleaved(void *slab, const float *in, float *out, uint32_t frames)

#endif
