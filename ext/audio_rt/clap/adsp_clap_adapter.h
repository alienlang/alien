/* Minimal MIT CLAP v1.2 C ABI and audio_rt adapter. */
#ifndef ALIEN_AUDIO_RT_ADSP_CLAP_ADAPTER_H
#define ALIEN_AUDIO_RT_ADSP_CLAP_ADAPTER_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES)
#include <string.h>
#endif

#include "../adsp_abi.h"
#include "../native/adsp_gate.h"

#ifdef __cplusplus
extern "C" {
#endif

/* Bounded RT event processing. */
#define ADSP_SHIM_MAX_EVENTS_PER_CALL 256u
#define ADSP_SHIM_MAX_SUFFIX_SCAN     2048u
#define ADSP_SHIM_NOTE_OFF_DRAIN_CAP  16u

/* ---- Binary-compatible minimal MIT CLAP v1.2.0 C ABI ---- */
typedef uint32_t clap_id;
#define CLAP_INVALID_ID UINT32_MAX

typedef struct clap_version {
  uint32_t major;
  uint32_t minor;
  uint32_t revision;
} clap_version_t;

#define CLAP_VERSION_MAJOR 1u
#define CLAP_VERSION_MINOR 2u
#define CLAP_VERSION_REV   0u

static inline bool clap_version_is_compatible(const clap_version_t v) {
  return v.major >= 1u;
}

typedef struct clap_plugin_entry {
  clap_version_t clap_version;
  bool (*init)(const char *plugin_path);
  void (*deinit)(void);
  const void *(*get_factory)(const char *factory_id);
} clap_plugin_entry_t;

#define CLAP_PLUGIN_FACTORY_ID "clap.plugin-factory"
#define CLAP_EXT_AUDIO_PORTS   "clap.audio-ports"
#define CLAP_EXT_NOTE_PORTS    "clap.note-ports"
#define CLAP_EXT_PARAMS        "clap.params"
#define CLAP_EXT_STATE         "clap.state"

typedef struct clap_plugin_descriptor {
  clap_version_t clap_version;
  const char *id;
  const char *name;
  const char *vendor;
  const char *url;
  const char *manual_url;
  const char *support_url;
  const char *version;
  const char *description;
  const char *const *features;
} clap_plugin_descriptor_t;

typedef struct clap_host {
  clap_version_t clap_version;
  void *host_data;
  const char *name;
  const char *vendor;
  const char *url;
  const char *version;
  const void *(*get_extension)(const struct clap_host *host, const char *extension_id);
  void (*request_restart)(const struct clap_host *host);
  void (*request_process)(const struct clap_host *host);
  void (*request_callback)(const struct clap_host *host);
} clap_host_t;

typedef enum clap_process_status {
  CLAP_PROCESS_ERROR = 0,
  CLAP_PROCESS_CONTINUE = 1,
  CLAP_PROCESS_CONTINUE_IF_NOT_QUIET = 2,
  CLAP_PROCESS_TAIL = 3,
  CLAP_PROCESS_SLEEP = 4
} clap_process_status;

typedef struct clap_audio_buffer {
  float **data32;
  double **data64;
  uint32_t channel_count;
  uint32_t latency;
  uint64_t constant_mask;
} clap_audio_buffer_t;

#define CLAP_CORE_EVENT_SPACE_ID 0u

enum clap_event_type {
  CLAP_EVENT_NOTE_ON = 0,
  CLAP_EVENT_NOTE_OFF = 1,
  CLAP_EVENT_NOTE_CHOKE = 2,
  CLAP_EVENT_NOTE_END = 3,
  CLAP_EVENT_NOTE_EXPRESSION = 4,
  CLAP_EVENT_PARAM_VALUE = 5,
  CLAP_EVENT_PARAM_MOD = 6,
  CLAP_EVENT_PARAM_GESTURE_BEGIN = 7,
  CLAP_EVENT_PARAM_GESTURE_END = 8,
  CLAP_EVENT_TRANSPORT = 9,
  CLAP_EVENT_MIDI = 10,
  CLAP_EVENT_MIDI_SYSEX = 11,
  CLAP_EVENT_MIDI2 = 12
};

typedef struct clap_event_header {
  uint32_t size;
  uint32_t time;
  uint16_t space_id;
  uint16_t type;
  uint32_t flags;
} clap_event_header_t;

typedef struct clap_event_note {
  clap_event_header_t header;
  int32_t note_id;
  int16_t port_index;
  int16_t channel;
  int16_t key;
  double velocity;
} clap_event_note_t;

typedef struct clap_event_param_value {
  clap_event_header_t header;
  clap_id param_id;
  void *cookie;
  int32_t note_id;
  int16_t port_index;
  int16_t channel;
  int16_t key;
  double value;
} clap_event_param_value_t;

typedef struct clap_input_events {
  void *ctx;
  uint32_t (*size)(const struct clap_input_events *list);
  const clap_event_header_t *(*get)(const struct clap_input_events *list, uint32_t index);
} clap_input_events_t;

typedef struct clap_output_events {
  void *ctx;
  bool (*try_push)(const struct clap_output_events *list, const clap_event_header_t *event);
} clap_output_events_t;

typedef struct clap_process {
  int64_t steady_time;
  uint32_t frames_count;
  const void *transport;
  const clap_audio_buffer_t *audio_inputs;
  clap_audio_buffer_t *audio_outputs;
  uint32_t audio_inputs_count;
  uint32_t audio_outputs_count;
  const clap_input_events_t *in_events;
  const clap_output_events_t *out_events;
} clap_process_t;

typedef struct clap_plugin {
  const clap_plugin_descriptor_t *desc;
  void *plugin_data;
  bool (*init)(const struct clap_plugin *plugin);
  void (*destroy)(const struct clap_plugin *plugin);
  bool (*activate)(const struct clap_plugin *plugin, double sample_rate,
                   uint32_t min_frames_count, uint32_t max_frames_count);
  void (*deactivate)(const struct clap_plugin *plugin);
  bool (*start_processing)(const struct clap_plugin *plugin);
  void (*stop_processing)(const struct clap_plugin *plugin);
  void (*reset)(const struct clap_plugin *plugin);
  clap_process_status (*process)(const struct clap_plugin *plugin, const clap_process_t *process);
  const void *(*get_extension)(const struct clap_plugin *plugin, const char *id);
  void (*on_main_thread)(const struct clap_plugin *plugin);
} clap_plugin_t;

typedef struct clap_plugin_factory {
  uint32_t (*get_plugin_count)(const struct clap_plugin_factory *factory);
  const clap_plugin_descriptor_t *(*get_plugin_descriptor)(const struct clap_plugin_factory *factory,
                                                           uint32_t index);
  const clap_plugin_t *(*create_plugin)(const struct clap_plugin_factory *factory,
                                        const clap_host_t *host, const char *plugin_id);
} clap_plugin_factory_t;

#define CLAP_AUDIO_PORT_IS_MAIN (1u << 0)
#define CLAP_PORT_MONO   "mono"
#define CLAP_PORT_STEREO "stereo"

typedef struct clap_audio_port_info {
  clap_id id;
  char name[256];
  uint32_t flags;
  uint32_t channel_count;
  const char *port_type;
  clap_id in_place_pair;
} clap_audio_port_info_t;

typedef struct clap_plugin_audio_ports {
  uint32_t (*count)(const clap_plugin_t *plugin, bool is_input);
  bool (*get)(const clap_plugin_t *plugin, uint32_t index, bool is_input, clap_audio_port_info_t *info);
} clap_plugin_audio_ports_t;

#define CLAP_NOTE_DIALECT_CLAP (1u << 0)

typedef struct clap_note_port_info {
  clap_id id;
  uint32_t supported_dialects;
  uint32_t preferred_dialect;
  char name[256];
} clap_note_port_info_t;

typedef struct clap_plugin_note_ports {
  uint32_t (*count)(const clap_plugin_t *plugin, bool is_input);
  bool (*get)(const clap_plugin_t *plugin, uint32_t index, bool is_input, clap_note_port_info_t *info);
} clap_plugin_note_ports_t;

#define CLAP_PARAM_IS_STEPPED     (1u << 0)
#define CLAP_PARAM_IS_AUTOMATABLE (1u << 5)

typedef struct clap_param_info {
  clap_id id;
  uint32_t flags;
  void *cookie;
  char name[256];
  char module[1024];
  double min_value;
  double max_value;
  double default_value;
} clap_param_info_t;

typedef struct clap_plugin_params {
  uint32_t (*count)(const clap_plugin_t *plugin);
  bool (*get_info)(const clap_plugin_t *plugin, uint32_t param_index, clap_param_info_t *param_info);
  bool (*get_value)(const clap_plugin_t *plugin, clap_id param_id, double *out_value);
  bool (*value_to_text)(const clap_plugin_t *plugin, clap_id param_id, double value,
                        char *out_buffer, uint32_t out_buffer_capacity);
  bool (*text_to_value)(const clap_plugin_t *plugin, clap_id param_id, const char *param_value_text,
                        double *out_value);
  void (*flush)(const clap_plugin_t *plugin, const clap_input_events_t *in, const clap_output_events_t *out);
} clap_plugin_params_t;

typedef struct clap_istream {
  void *ctx;
  int64_t (*read)(const struct clap_istream *stream, void *buffer, uint64_t size);
} clap_istream_t;

typedef struct clap_ostream {
  void *ctx;
  int64_t (*write)(const struct clap_ostream *stream, const void *buffer, uint64_t size);
} clap_ostream_t;

typedef struct clap_plugin_state {
  bool (*save)(const clap_plugin_t *plugin, const clap_ostream_t *stream);
  bool (*load)(const clap_plugin_t *plugin, const clap_istream_t *stream);
} clap_plugin_state_t;

/* ---- ADSP CLAP Adapter API ---- */

/* Optional test hook invoked immediately after loading `active_ctx` and BEFORE `adsp_gate_try_enter`
 * (NULL in production; enables deterministic paused load-before-enter race testing). */
typedef void (*adsp_clap_load_hook_fn)(void *user);

/* Create a CLAP plugin instance wrapping `(vt, desc, clap_desc)`. Caller owns via `plugin->destroy()`. */
const clap_plugin_t *adsp_clap_plugin_create(const struct adsp_kernel_vtable *vt,
                                             const struct adsp_plugin_desc *desc,
                                             const clap_plugin_descriptor_t *clap_desc,
                                             const clap_host_t *host,
                                             uint64_t quiesce_timeout_ns);

/* Thread-safe off-thread parameter setter using the coherent `param_bits[64]`/`param_dirty_mask` protocol.
 * Returns 1 on success, 0 if `param_id` is not present in `desc->params`. */
int adsp_clap_set_param_offthread(const clap_plugin_t *plugin, uint32_t param_id, double value);

/* Inspect current `pending_note_off_mask` / `active_voice_mask` on the active context (diagnostic/test helper). */
uint64_t adsp_clap_get_pending_note_off_mask(const clap_plugin_t *plugin);
uint64_t adsp_clap_get_active_voice_mask(const clap_plugin_t *plugin);

/* Install optional deterministic paused load-before-enter hook (NULL in production). */
void adsp_clap_set_load_hook(const clap_plugin_t *plugin, adsp_clap_load_hook_fn hook, void *user);

#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES)
/* Inline copies of the Typed Alien-S CLAP leaves; see adsp_gate.h for why Windows needs them.
 * The tail mirrors `adsp_clap_leaf_s.aln`, and the CLAP leaf suite runs both forms. */
static inline int64_t adsp_s_clap_ctz64(int64_t x) {
  return x ? (int64_t)__builtin_ctzll((uint64_t)x) : 64;
}
static inline int64_t adsp_s_clap_clamp_bits(int64_t v, int64_t lo, int64_t hi, int64_t df) {
  uint64_t m = 0x7FFFFFFFFFFFFFFFull, lim = 0x7FF0000000000000ull;
  if (((uint64_t)v & m) > lim) return df;
  int64_t kv = (v < 0) ? -(int64_t)((uint64_t)v & m) : v;
  if (((uint64_t)lo & m) <= lim && kv < ((lo < 0) ? -(int64_t)((uint64_t)lo & m) : lo)) return lo;
  if (((uint64_t)hi & m) <= lim && kv > ((hi < 0) ? -(int64_t)((uint64_t)hi & m) : hi)) return hi;
  return v;
}
static inline int64_t adsp_s_clap_midi_hz_bits(int64_t key) {
  static const uint64_t b[12] = {
    0x40205a0250c2b956ull, 0x402152ec0e758e6full, 0x40225aa2e3af0b21ull, 0x4023720820155764ull,
    0x40249a0a791e127bull, 0x4025d3a6d600cabcull, 0x40271fe927ca0de9ull, 0x40287fed4e47adffull,
    0x4029f4e00a91d08eull, 0x402b800000000000ull, 0x402d229ec465c8a2ull, 0x402ede22007f791aull};
  int64_t k = key < 0 ? 0 : (key > 127 ? 127 : key), oct = (k * 683) >> 13;
  return (int64_t)(b[k - oct * 12] + ((uint64_t)oct << 52));
}
static inline int64_t adsp_s_clap_param_lut_build(const uint8_t *p, int64_t pl, uint8_t *pt, int64_t ptl) {
  if (ptl < 1536) return -1;
  for (size_t o = 0; o < 512; o += 8) adsp_s_w32_as64(pt, o, 0u);
  memset(pt + 512, 0, 1024);
  for (int64_t i = 0, po = 0; i < 64 && po + 40 <= pl; i++, po += 40) {
    uint32_t pid = adsp_s_w32_ru32(p, (size_t)po);
    adsp_s_w32_as64(pt, (size_t)i * 8u, adsp_s_w32_ru64(p, (size_t)po + 32u));
    uint32_t idx = (uint32_t)((((uint64_t)pid * 2654435761ull) >> 25) & 127u);
    for (int step = 0; step < 128; step++, idx = (idx + 1u) & 127u) {
      size_t lo = 512u + (size_t)idx * 8u; uint64_t e = adsp_s_w32_ru64(pt, lo);
      if (e == 0u) { adsp_s_w32_wu64(pt, lo, (uint64_t)pid | ((uint64_t)(i + 1) << 32)); break; }
      if ((uint32_t)e == pid) break;
    }
  }
  return 0;
}
static inline int64_t adsp_s_clap_find_param_slot(const uint8_t *pt, int64_t ptl, int64_t pid) {
  if (ptl < 1536) return 64;
  uint32_t want = (uint32_t)pid, idx = (uint32_t)((((uint64_t)want * 2654435761ull) >> 25) & 127u);
  for (int step = 0; step < 128; step++, idx = (idx + 1u) & 127u) {
    uint64_t e = adsp_s_w32_ru64(pt, 512u + (size_t)idx * 8u);
    if (e == 0u) return 64;
    if ((uint32_t)e == want) return (int64_t)(e >> 32) - 1;
  }
  return 64;
}
static inline int64_t adsp_s_clap_param_store_slot(const uint8_t *p, int64_t pl, uint8_t *pt, int64_t ptl, int64_t s, int64_t vb) {
  if (ptl < 512 || s < 0 || s >= 64 || s * 40 + 40 > pl) return vb;
  size_t o = (size_t)s * 40u;
  int64_t cl = adsp_s_clap_clamp_bits(vb, (int64_t)adsp_s_w32_ru64(p, o + 16), (int64_t)adsp_s_w32_ru64(p, o + 24), (int64_t)adsp_s_w32_ru64(p, o + 32));
  adsp_s_w32_as64(pt, (size_t)s * 8u, (uint64_t)cl); return cl;
}
static inline int64_t adsp_s_clap_fill_param_ev(uint8_t *e, int64_t el, int64_t idx, int64_t tgt, int64_t wh, int64_t vb) {
  if (idx < 0 || idx > 63 || idx * 24 + 24 > el) return -1;
  size_t o = (size_t)idx * 24u;
  adsp_s_w32_wu16(e, o, 1u); adsp_s_w32_wu16(e, o + 2, 0u); adsp_s_w32_wu32(e, o + 4, (uint32_t)tgt);
  adsp_s_w32_wu32(e, o + 8, (uint32_t)wh); adsp_s_w32_wu32(e, o + 12, 0u); adsp_s_w32_wu64(e, o + 16, (uint64_t)vb);
  return idx + 1;
}
static inline int64_t adsp_s_clap_voices_reset(uint8_t *vs, int64_t vl) {
  if (vl < 1048) return -1;
  adsp_s_w32_as64(vs, 0, 0u); adsp_s_w32_as64(vs, 8, 0u); memset(vs + 16, 0, 520); return 0;
}
static inline int64_t adsp_s_clap_alloc_voice(const uint8_t *vs, int64_t vl, int64_t vc) {
  if (vl < 1048 || vc <= 0) return 0;
  int64_t lim = vc > 64 ? 64 : vc, fv = adsp_s_clap_ctz64((int64_t)~adsp_s_w32_al64(vs, 0));
  if (fv < lim) return fv;
  int64_t best = 0; uint64_t ba = adsp_s_w32_ru64(vs, 24);
  for (int64_t v = 1; v < lim; v++) { uint64_t a = adsp_s_w32_ru64(vs, 24u + (size_t)v * 8u); if (a < ba) { ba = a; best = v; } }
  return best;
}
static inline int64_t adsp_s_clap_voice_commit_on(uint8_t *vs, int64_t vl, int64_t v, int64_t kch, int64_t nid) {
  if (vl < 1048 || v < 0 || v >= 64) return -1;
  uint64_t age = adsp_s_w32_ru64(vs, 16) + 1u, bit = 1ull << (unsigned)v;
  adsp_s_w32_wu64(vs, 16, age); adsp_s_w32_wu64(vs, 24u + (size_t)v * 8u, age);
  adsp_s_w32_wu32(vs, 536u + (size_t)v * 4u, (uint32_t)nid);
  adsp_s_w32_wu16(vs, 792u + (size_t)v * 2u, (uint16_t)kch);
  adsp_s_w32_wu16(vs, 920u + (size_t)v * 2u, (uint16_t)((uint64_t)kch >> 16));
  adsp_s_w32_as64(vs, 0, adsp_s_w32_al64(vs, 0) | bit); adsp_s_w32_as64(vs, 8, adsp_s_w32_al64(vs, 8) & ~bit);
  return 0;
}
static inline int64_t adsp_s_clap_match_note(const uint8_t *vs, int64_t vl, int64_t vc, int64_t kch, int64_t nid) {
  if (vl < 1048 || vc <= 0) return 0;
  int64_t lim = vc > 64 ? 64 : vc;
  int16_t key = (int16_t)(uint16_t)kch, ch = (int16_t)(uint16_t)((uint64_t)kch >> 16);
  int32_t n32 = (int32_t)(uint32_t)nid;
  uint64_t rem = adsp_s_w32_al64(vs, 0), mask = 0u;
  while (rem) {
    int64_t v = adsp_s_clap_ctz64((int64_t)rem); rem &= rem - 1u;
    if (v >= lim) continue;
    int m = (n32 >= 0) ? ((int32_t)adsp_s_w32_ru32(vs, 536u + (size_t)v * 4u) == n32)
                       : ((ch < 0 || (int16_t)adsp_s_w32_ru16(vs, 920u + (size_t)v * 2u) == ch) &&
                          (key < 0 || (int16_t)adsp_s_w32_ru16(vs, 792u + (size_t)v * 2u) == key));
    if (m) mask |= 1ull << (unsigned)v;
  }
  return (int64_t)mask;
}
static inline int64_t adsp_s_clap_suffix_note_off(uint8_t *vs, int64_t vl, int64_t vc, int64_t kch, int64_t nid) {
  if (vl < 1048) return -1;
  uint64_t m = (uint64_t)adsp_s_clap_match_note(vs, vl, vc, kch, nid), a = adsp_s_w32_al64(vs, 0), p = adsp_s_w32_al64(vs, 8);
  adsp_s_w32_as64(vs, 8, p | (m ? m : a)); return 0;
}
static inline int64_t adsp_s_clap_note_on_evs(const uint8_t *nm, int64_t nl, uint8_t *ev, int64_t el, const uint64_t *vals, int64_t vw) {
  if (nl < 28 || el < 96 || !vals) return 0;
  uint32_t v = (uint32_t)(vw & 63), wh = (uint32_t)((uint64_t)vw >> 32);
  uint32_t vb = adsp_s_w32_ru32(nm, 4) + v * adsp_s_w32_ru32(nm, 8), vo = adsp_s_w32_ru32(nm, 20);
  uint64_t p0, v0; memcpy(&p0, vals, 8); memcpy(&v0, (const uint8_t *)vals + 8, 8);
  int64_t c = adsp_s_clap_fill_param_ev(ev, el, 0, (int64_t)(uint32_t)(vb + adsp_s_w32_ru32(nm, 16)), wh, (int64_t)p0);
  if (c < 0) return 0;
  if (vo != 0xFFFFFFFFu) c = adsp_s_clap_fill_param_ev(ev, el, c, (int64_t)(uint32_t)(vb + vo), wh, adsp_s_clap_clamp_bits((int64_t)v0, 0, 0x3FF0000000000000ll, 0));
  c = adsp_s_clap_fill_param_ev(ev, el, c, (int64_t)(uint32_t)(vb + adsp_s_w32_ru32(nm, 12)), wh, 0x3FF0000000000000ll);
  return c < 0 ? 0 : c;
}
static inline int64_t adsp_s_clap_note_mask_evs(const uint8_t *nm, int64_t nl, uint8_t *ev, int64_t el, uint64_t *meta, int64_t wh) {
  if (!meta) return 0;
  if (nl < 28 || el < 96) { memset(meta, 0, 24); return 0; }
  uint64_t rem, mode, m2; memcpy(&rem, meta, 8); memcpy(&mode, (const uint8_t *)meta + 8, 8); memcpy(&m2, (const uint8_t *)meta + 16, 8);
  uint32_t base = adsp_s_w32_ru32(nm, 4), st = adsp_s_w32_ru32(nm, 8), po = adsp_s_w32_ru32(nm, mode ? 20u : 12u);
  int64_t val = mode ? adsp_s_clap_clamp_bits((int64_t)m2, 0, 0x3FF0000000000000ll, 0) : 0, c = 0;
  uint64_t bm = 0u, pvs = 0u;
  while (rem && c < 4) {
    int64_t v = adsp_s_clap_ctz64((int64_t)rem);
    int64_t nxt = adsp_s_clap_fill_param_ev(ev, el, c, (int64_t)(uint32_t)(base + (uint32_t)v * st + po), (uint32_t)wh, val);
    if (nxt < 0) break;
    rem &= rem - 1u; bm |= 1ull << (unsigned)v; pvs |= (uint64_t)v << (unsigned)(c * 8); c = nxt;
  }
  memcpy(meta, &rem, 8); memcpy((uint8_t *)meta + 8, &bm, 8); memcpy((uint8_t *)meta + 16, &pvs, 8); return c;
}
static inline int64_t adsp_s_clap_validate_create(int64_t av, int64_t pc, int64_t hp, int64_t hnm, int64_t vc) {
  return (av == 1 && pc >= 0 && pc <= 64 && (pc == 0 || hp) && (!hnm || (vc >= 0 && vc <= 64))) ? 1 : 0;
}
static inline int64_t adsp_s_clap_validate_io_buf(const uint64_t *ptrs, int64_t av, int64_t nd) {
  if (nd <= 0) return 1;
  if (!ptrs || av < nd || nd > 32) return 0;
  return adsp_s_w32_nz64((const uint8_t *)ptrs, (uint64_t)nd);
}
static inline int64_t adsp_s_clap_init_scratch(uint64_t *ptrs, int64_t ma, int64_t ch, int64_t mf) {
  if (ch < 0 || ch > 32 || mf <= 0) return 0;
  if (ch == 0) return 1;
  if (!ptrs || !ma) return 0;
  for (int64_t c = 0; c < ch; c++) { uint64_t p = (uint64_t)ma + (uint64_t)c * (uint64_t)mf * 4u; memcpy((uint8_t *)ptrs + (size_t)c * 8u, &p, 8); }
  return 1;
}
static inline int64_t adsp_s_clap_state_hdr_ok(int64_t mg, int64_t vr, int64_t cn, int64_t wv) {
  return (mg == 0x50534441ll && vr == wv && cn >= 0 && cn <= 64) ? 1 : 0;
}
static inline int64_t adsp_s_clap_state_pack(uint8_t *buf, int64_t bl, const uint8_t *p, int64_t pl, const uint8_t *b, int64_t btl) {
  if (bl < 12 || btl < 512) return 0;
  uint32_t cnt = adsp_s_w32_ru32(buf, 8); int64_t tot = 12 + (int64_t)cnt * 12;
  if (cnt > 64u || bl < tot || pl < (int64_t)cnt * 40) return 0;
  adsp_s_w32_wu32(buf, 0, 0x50534441u);
  for (uint32_t s = 0; s < cnt; s++) {
    adsp_s_w32_wu32(buf, 12u + (size_t)s * 12u, adsp_s_w32_ru32(p, (size_t)s * 40u));
    adsp_s_w32_wu64(buf, 16u + (size_t)s * 12u, adsp_s_w32_al64(b, (size_t)s * 8u));
  }
  return tot;
}
static inline int64_t adsp_s_clap_state_apply(const uint8_t *buf, int64_t bl, const uint8_t *p, int64_t pl, uint8_t *pt, int64_t ptl) {
  if (ptl < 1536) return 0;
  uint64_t dirty = 0u;
  for (int64_t i = 0, o = 0; i < 64 && o + 12 <= bl; i++, o += 12) {
    int64_t s = adsp_s_clap_find_param_slot(pt, ptl, (int64_t)adsp_s_w32_ru32(buf, (size_t)o));
    if (s < 64) { (void)adsp_s_clap_param_store_slot(p, pl, pt, ptl, s, (int64_t)adsp_s_w32_ru64(buf, (size_t)o + 4u)); dirty |= 1ull << (unsigned)s; }
  }
  return (int64_t)dirty;
}
static inline int64_t adsp_s_clap_pack_audio_port(uint8_t *info, int64_t il, int64_t ci, int64_t co, int64_t is_in, int64_t pt) {
  int64_t ch = is_in ? ci : co; if (il < 288 || ch <= 0) return 0;
  memset(info, 0, 288); adsp_s_w32_wu32(info, 0, is_in ? 0u : 1u);
  memcpy(info + 4, is_in ? "Main Input" : "Main Output", is_in ? 10u : 11u);
  adsp_s_w32_wu32(info, 260, 1u); adsp_s_w32_wu32(info, 264, (uint32_t)ch); adsp_s_w32_wu64(info, 272, (uint64_t)pt);
  adsp_s_w32_wu32(info, 280, (ci == co) ? (is_in ? 1u : 0u) : 0xFFFFFFFFu); return 1;
}
static inline int64_t adsp_s_clap_pack_note_port(uint8_t *info, int64_t il) {
  if (il < 268) return 0;
  memset(info, 0, 268); adsp_s_w32_wu32(info, 4, 1u); adsp_s_w32_wu32(info, 8, 1u); memcpy(info + 12, "Notes", 5u); return 1;
}
static inline int64_t adsp_s_clap_pack_param_info(uint8_t *info, int64_t il, const uint8_t *pd, int64_t pl, const uint8_t *ns, int64_t idx) {
  if (il < 1320 || pl < 40) return 0;
  memset(info, 0, 1320); adsp_s_w32_wu32(info, 0, adsp_s_w32_ru32(pd, 0)); adsp_s_w32_wu32(info, 4, 32u); adsp_s_w32_wu64(info, 8, (uint64_t)idx);
  if (ns) for (size_t k = 0; k < 255u && ns[k]; k++) info[16u + k] = ns[k];
  adsp_s_w32_wu64(info, 1296, adsp_s_w32_ru64(pd, 16)); adsp_s_w32_wu64(info, 1304, adsp_s_w32_ru64(pd, 24));
  adsp_s_w32_wu64(info, 1312, adsp_s_w32_ru64(pd, 32)); return 1;
}
static inline int64_t adsp_s_plg_clap_sr(double s) { return s >= 1.0 && s <= 384000.0 ? (int64_t)(s + 0.5) : 0; }
static inline int64_t adsp_s_plg_clap_ev_decode(const uint8_t *ev, int64_t n, uint8_t *out, int64_t ol) {
  uint16_t sp, ty, ch, key; uint32_t nid, xid; int64_t o[4] = {0, 0, 0, 0}, ex;
  if (!ev || !out || n < 16 || ol < 32) return 0;
  memcpy(&sp, ev + 8, 2); memcpy(&ty, ev + 10, 2);
  if (sp != 0u || (ty == 5u ? n < 56 : (n < 40 || ty == 3u || ty > 4u))) return 0;
  if (ty == 5u) { o[0] = (int64_t)adsp_plg_w32_ru32(ev, 16); memcpy(&o[2], ev + 48, 8); memcpy(out, o, 32); return 1; }
  ex = ty == 4u ? 4 : 0; memcpy(&xid, ev + 16, 4); memcpy(&nid, ev + 16 + ex, 4);
  memcpy(&ch, ev + 22 + ex, 2); memcpy(&key, ev + 24 + ex, 2);
  if (ty == 4u && xid != 0u) return 0;
  o[0] = (int64_t)((uint32_t)key | ((uint32_t)ch << 16)); o[1] = (int64_t)(int32_t)nid;
  memcpy(&o[2], ev + 32, 8); o[3] = (int64_t)(int16_t)key; memcpy(out, o, 32);
  return ty == 0u ? 2 : (ty == 4u ? 4 : 3);
}
static inline int64_t adsp_s_clap_cap_u32(int64_t n, int64_t c) { uint32_t a = (uint32_t)n, b = (uint32_t)c; return a < b ? a : b; }
static inline int64_t adsp_s_clap_param_bytes(int64_t has, int64_t pc) { return has ? adsp_s_clap_cap_u32(pc, 64) * 40 : 0; }
static inline int64_t adsp_s_clap_activate_ok(int64_t ci, int64_t co, int64_t mf) { return (uint32_t)ci <= 32u && (uint32_t)co <= 32u && (uint32_t)mf; }
static inline int64_t adsp_s_clap_scratch_floats(int64_t ch, int64_t mf) { return (int64_t)((uint64_t)(uint32_t)ch * (uint32_t)mf); }
static inline int64_t adsp_s_clap_gate_id(const uint8_t *nm, int64_t nl, int64_t v) {
  if (nl < 28 || v < 0 || v >= 64) return -1;
  return (uint32_t)(adsp_s_w32_ru32(nm, 4) + (uint32_t)v * adsp_s_w32_ru32(nm, 8) + adsp_s_w32_ru32(nm, 12));
}
static inline int64_t adsp_s_clap_drain_step(uint8_t *st, int64_t sl, const uint8_t *nm, int64_t nl, int64_t rc) {
  if (sl < 48 || nl < 28) return -1;
  uint64_t pnd = adsp_s_w32_ru64(st, 0), act = adsp_s_w32_ru64(st, 8), scan = adsp_s_w32_ru64(st, 16);
  int64_t drained = (int64_t)adsp_s_w32_ru64(st, 24), cur = (int64_t)adsp_s_w32_ru64(st, 40), answer = -1;
  if (cur >= 0) {
    if (rc != 0 || cur >= 64) return -1;
    pnd &= ~(1ull << cur); act &= ~(1ull << cur); drained += drained < INT64_MAX; cur = -1;
  }
  int64_t budget = adsp_s_clap_cap_u32((int64_t)adsp_s_w32_ru64(st, 32), 16), vc = adsp_s_clap_cap_u32(adsp_s_w32_ru32(nm, 0), 64);
  while (scan && drained < budget && answer < 0) {
    int64_t v = adsp_s_clap_ctz64((int64_t)scan); scan &= scan - 1u;
    if (v >= vc) pnd &= ~(1ull << v); else { cur = v; answer = adsp_s_clap_gate_id(nm, nl, v); }
  }
  adsp_s_w32_wu64(st, 0, pnd); adsp_s_w32_wu64(st, 8, act); adsp_s_w32_wu64(st, 16, scan);
  adsp_s_w32_wu64(st, 24, (uint64_t)drained); adsp_s_w32_wu64(st, 40, (uint64_t)cur); return answer;
}
static inline int64_t adsp_s_clap_batch_rc(uint8_t *st, int64_t sl, int64_t is_vel, int64_t rc, int64_t cnt, int64_t bm) {
  if (sl < 16) return 0;
  if (rc == -2 && cnt > 1) return 1;
  if (!is_vel && rc == 0) { adsp_s_w32_wu64(st, 0, adsp_s_w32_ru64(st, 0) & ~(uint64_t)bm); adsp_s_w32_wu64(st, 8, adsp_s_w32_ru64(st, 8) & ~(uint64_t)bm); }
  else if (!is_vel) adsp_s_w32_wu64(st, 8, adsp_s_w32_ru64(st, 8) | (uint64_t)bm);
  return 0;
}
static inline int64_t adsp_s_clap_single_rc(uint8_t *st, int64_t sl, int64_t pvs, int64_t j, int64_t is_vel, int64_t rc) {
  if (j < 0 || j > 7) return 0;
  return adsp_s_clap_batch_rc(st, sl, is_vel, rc, 1, (int64_t)(1ull << (((uint64_t)pvs >> (j * 8)) & 63u)));
}
static inline int64_t adsp_s_clap_slot_next(uint8_t *mask, int64_t ml, int64_t np) {
  if (ml < 8) return -1;
  uint64_t m = adsp_s_w32_ru64(mask, 0); int64_t answer = -1;
  while (m && answer < 0) { int64_t v = adsp_s_clap_ctz64((int64_t)m); m &= m - 1u; if (v < np) answer = v; }
  adsp_s_w32_wu64(mask, 0, m); return answer;
}
static inline int64_t adsp_s_clap_first_event(int64_t time, int64_t frames, int64_t chunk) {
  if (time < 0 || !frames) return -1;
  int64_t ev = time >= frames ? frames - 1 : time;
  return ev | (ev < chunk ? 1ll << 32 : 0);
}
static inline void adsp_s_clap_sift(uint8_t *q, int64_t root, int64_t n, uint64_t key) {
  for (int64_t child = root * 2 + 1; child < n; child = root * 2 + 1) {
    uint64_t v = adsp_s_w32_ru64(q, (size_t)child * 8u);
    if (child + 1 < n) {
      uint64_t r = adsp_s_w32_ru64(q, (size_t)(child + 1) * 8u);
      if (r > v) { v = r; ++child; }
    }
    if (v <= key) break;
    adsp_s_w32_wu64(q, (size_t)root * 8u, v); root = child;
  }
  adsp_s_w32_wu64(q, (size_t)root * 8u, key);
}
static inline int64_t adsp_s_clap_chunk_due(const uint8_t *times, int64_t tl, uint8_t *q, int64_t ql,
                                             int64_t n, int64_t chunk, int64_t prev, int64_t end) {
  int64_t lim = n > 256 ? 256 : n, count = prev >> 32, start = (prev >> 16) & 65535;
  if (lim <= 0 || chunk <= 0 || end <= 0 || tl < lim * 4 || ql < lim * 8) return 0;
  if (prev < 0) {
    uint64_t prior = 0; int ordered = 1;
    count = 0; start = 0;
    for (int64_t i = 0; i < lim; ++i) {
      uint64_t t = adsp_s_w32_ru32(times, (size_t)i * 4u);
      if (t < (uint64_t)chunk || t == UINT32_MAX) continue;
      uint64_t bucket = t / (uint64_t)chunk;
      if (bucket < prior) ordered = 0;
      prior = bucket; adsp_s_w32_wu64(q, (size_t)count++ * 8u, (bucket << 8) | (uint64_t)i);
    }
    if (!ordered) {
      for (int64_t p = count / 2; p-- > 0;) adsp_s_clap_sift(q, p, count, adsp_s_w32_ru64(q, (size_t)p * 8u));
      for (int64_t j = count - 1; j > 0; --j) {
        uint64_t key = adsp_s_w32_ru64(q, (size_t)j * 8u);
        adsp_s_w32_wu64(q, (size_t)j * 8u, adsp_s_w32_ru64(q, 0)); adsp_s_clap_sift(q, 0, j, key);
      }
    }
  }
  if (count > lim || start > count) return 0;
  int64_t next = start; uint64_t bucket = (uint64_t)(end - 1) / (uint64_t)chunk;
  while (next < count && adsp_s_w32_ru64(q, (size_t)next * 8u) >> 8 <= bucket) ++next;
  return (count << 32) | (next << 16) | start;
}
static inline int64_t adsp_s_clap_ev_action(int64_t kind, const uint8_t *nm, int64_t nl) {
  if (kind == 1) return 1;
  if (nl < 28 || !adsp_s_w32_ru32(nm, 0)) return 0;
  return kind == 2 ? 2 : (kind == 3 ? 3 : (kind == 4 && adsp_s_w32_ru32(nm, 20) != 0xFFFFFFFFu ? 4 : 0));
}
static inline int64_t adsp_s_clap_suffix_plan(int64_t n_in, const uint8_t *nm, int64_t nl) {
  uint32_t n = (uint32_t)n_in;
  if (n <= 256u || nl < 28 || !adsp_s_w32_ru32(nm, 0)) return 0;
  return adsp_s_clap_cap_u32(n, 2048) | (n > 2048u ? (1ll << 32) : 0);
}
static inline int64_t adsp_s_clap_stream_next(int64_t off, int64_t sz, int64_t n) { return (off < 0 || sz < off || n <= 0 || n > sz - off) ? -1 : off + n; }
static inline int64_t adsp_s_clap_f64_finite(int64_t b) { return ((uint64_t)b & 0x7FF0000000000000ull) == 0x7FF0000000000000ull ? 0 : 1; }
static inline int64_t adsp_s_clap_port_type(int64_t ch) { uint32_t n = (uint32_t)ch; return (n == 1u || n == 2u) ? n : 0; }
static inline int64_t adsp_s_clap_ext_id(const uint8_t *id) {
  if (!id) return 0;
  const char *s = (const char *)id;
  return !strcmp(s, CLAP_EXT_AUDIO_PORTS) ? 1 : (!strcmp(s, CLAP_EXT_NOTE_PORTS) ? 2 :
         (!strcmp(s, CLAP_EXT_PARAMS) ? 3 : (!strcmp(s, CLAP_EXT_STATE) ? 4 : 0)));
}
static inline double adsp_s_plg_midi_pitch(double hz, int64_t sr, int64_t dt) { return (dt && sr > 0) ? hz / (double)sr : hz; }
#endif /* _WIN32 && ADSP_WIN32_INLINE_LEAVES */

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_CLAP_ADAPTER_H */
