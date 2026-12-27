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

#ifdef __cplusplus
static_assert(sizeof(struct adsp_event) == 24 && alignof(struct adsp_event) == 8,
              "struct adsp_event ABI mismatch");
#else
_Static_assert(sizeof(struct adsp_event) == 24 && _Alignof(struct adsp_event) == 8,
               "struct adsp_event ABI mismatch");
#endif

/* ---- Phase 3 section 4.2: Immutable Plugin Metadata Descriptor (CLAP / AUv3) ---- */
#define ADSP_MAX_PARAMS 64u
#define ADSP_MAX_VOICES 64u
#define ADSP_PARAM_NONE UINT32_MAX
#define ADSP_PITCH_HZ 0u
#define ADSP_PITCH_DT_NORM 1u

struct adsp_param_desc {
  uint32_t id;         /* Arbitrary kernel parameter ID (decoupled from descriptor slot index 0..param_count-1). */
  const char *name;    /* Immutable NUL-terminated ASCII parameter name. */
  double min_val;      /* Lower bound (inclusive). */
  double max_val;      /* Upper bound (inclusive). */
  double default_val;  /* Default value in [min_val, max_val]. */
};

struct adsp_note_map {
  uint32_t voice_count;   /* <= ADSP_MAX_VOICES (64). */
  uint32_t base_param_id; /* Base kernel param ID for voice 0. */
  uint32_t param_stride;  /* Kernel param ID stride per voice (1 for W3_synth64). */
  uint32_t gate_off;      /* Gate param offset: id = base + v * stride + gate_off. */
  uint32_t freq_off;      /* Pitch param offset: id = base + v * stride + freq_off. */
  uint32_t vel_off;       /* Velocity param offset, or ADSP_PARAM_NONE when absent. */
  uint32_t pitch_unit;    /* ADSP_PITCH_HZ or ADSP_PITCH_DT_NORM (freq_hz / sample_rate). */
};

struct adsp_plugin_desc {
  uint32_t abi_version;                /* Must equal ADSP_ABI_VERSION_V1. */
  const char *id;                      /* Reverse-DNS unique plugin identifier. */
  const char *name;                    /* Human-readable plugin name. */
  uint32_t param_count;                /* <= ADSP_MAX_PARAMS (64). */
  const struct adsp_param_desc *params;/* Immutable array of param_count entries (indexed by slot_idx). */
  const struct adsp_note_map *note_map;/* Optional polyphonic note map (NULL for non-instrument FX). */
  uint32_t state_version;              /* Version tag for host state save/load serialization. */
};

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
