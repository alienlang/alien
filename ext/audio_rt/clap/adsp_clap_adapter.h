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

/* Test hook between the load of `active_ctx` and `adsp_gate_try_enter`, to pause a call there. NULL in production. */
typedef void (*adsp_clap_load_hook_fn)(void *user);

/* Create a CLAP plugin instance wrapping `(vt, desc, clap_desc)`. Caller owns via `plugin->destroy()`, which leaks what a
 * process call uses that is still inside after `quiesce_timeout_ns`. `vt`'s code and `desc` must outlive that call. */
const clap_plugin_t *adsp_clap_plugin_create(const struct adsp_kernel_vtable *vt,
                                             const struct adsp_plugin_desc *desc,
                                             const clap_plugin_descriptor_t *clap_desc,
                                             const clap_host_t *host,
                                             uint64_t quiesce_timeout_ns);

/* Set a parameter from any thread. Returns 1, or 0 if `param_id` is not in `desc->params`. */
int adsp_clap_set_param_offthread(const clap_plugin_t *plugin, uint32_t param_id, double value);

/* Voice masks of the active context, for tests and diagnostics. */
uint64_t adsp_clap_get_pending_note_off_mask(const clap_plugin_t *plugin);
uint64_t adsp_clap_get_active_voice_mask(const clap_plugin_t *plugin);

/* Install the test hook. */
void adsp_clap_set_load_hook(const clap_plugin_t *plugin, adsp_clap_load_hook_fn hook, void *user);

#if defined(_WIN32) && defined(ADSP_WIN32_INLINE_LEAVES)
/* Legacy leaf parity fixtures. The CLAP adapter uses native objects on every target. */
static inline int64_t adsp_s_clap_ctz64(int64_t x) {
  return x ? (int64_t)__builtin_ctzll((uint64_t)x) : 64;
}
static inline int64_t adsp_s_clap_init_scratch(uint64_t *ptrs, int64_t ma, int64_t ch, int64_t mf) {
  if (ch < 0 || ch > 32 || mf <= 0) return 0;
  if (ch == 0) return 1;
  if (!ptrs || !ma) return 0;
  for (int64_t c = 0; c < ch; c++) { uint64_t p = (uint64_t)ma + (uint64_t)c * (uint64_t)mf * 4u; memcpy((uint8_t *)ptrs + (size_t)c * 8u, &p, 8); }
  return 1;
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
  if (nl < 28 || v < 0 || v >= 64 || v >= (int64_t)adsp_s_w32_ru32(nm, 0)) return -1;
  return (uint32_t)(adsp_s_w32_ru32(nm, 4) + (uint32_t)v * adsp_s_w32_ru32(nm, 8) + adsp_s_w32_ru32(nm, 12));
}
static inline int64_t adsp_s_clap_voice_step(uint8_t *st, int64_t sl, uint8_t *vs, int64_t vl, int64_t vc, int64_t rc) {
  uint64_t w[6], mode, last, valid, left; /* {mode, todo, group, retry, landed, ring capacity} */
  if (sl < 48 || vl < 1048) return 0;
  memcpy(w, st, 48); mode = w[0]; last = w[2]; w[2] = 0u;
  if (last && rc == 0) {
    ++w[4];
    if (mode != 1u) { adsp_s_w32_as64(vs, 0, adsp_s_w32_al64(vs, 0) & ~last); adsp_s_w32_as64(vs, 8, adsp_s_w32_al64(vs, 8) & ~last); }
  } else if (last && mode == 2u) w[1] = 0u;
  else if (last && rc == -2 && (last & (last - 1u))) w[3] = last;
  else if (last && mode == 0u) adsp_s_w32_as64(vs, 8, adsp_s_w32_al64(vs, 8) | last);
  if (w[3]) { w[2] = w[3] & (0u - w[3]); w[3] &= w[3] - 1u; }
  else if (mode != 2u || w[4] < (uint64_t)adsp_s_clap_cap_u32((int64_t)w[5], 16)) {
    valid = w[1] & (vc >= 64 ? ~0ull : (vc <= 0 ? 0u : (1ull << vc) - 1u));
    if (mode == 2u && !valid && w[1]) adsp_s_w32_as64(vs, 8, adsp_s_w32_al64(vs, 8) & ~w[1]);
    left = valid & (valid - 1u);
    if (mode != 2u) { left &= left - 1u; left &= left - 1u; left &= left - 1u; }
    w[2] = valid ^ left; w[1] = w[2] ? w[1] ^ w[2] : 0u;
  }
  memcpy(st, w, 48); return (int64_t)w[2];
}
static inline int64_t adsp_s_clap_slot_next(int64_t mask, int64_t np) {
  int64_t v = adsp_s_clap_ctz64(mask); return mask && v < np ? v : -1;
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
