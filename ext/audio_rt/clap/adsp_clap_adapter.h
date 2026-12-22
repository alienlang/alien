/* ext/audio_rt/clap/adsp_clap_adapter.h -- zero-dependency MIT CLAP v1.2 real-time audio plugin adapter
 * over any audited `audio_rt` kernel (docs/ALIEN-AUDIO-DSP-PHASE3-DESIGN.md section 4.2).
 *
 * Implements the binary-compatible CLAP v1.2.0 C ABI (MIT License) with:
 * - UAF-free per-activation `struct adsp_active_ctx` retired-list `adsp_gate` lifecycle;
 * - Lock-free `_Atomic uint64_t param_bits[64]` + `param_dirty_mask` indexed strictly by descriptor `slot_idx`;
 * - Bounded `ADSP_SHIM_MAX_EVENTS_PER_CALL = 256` prefix + `[256..2048)` type-only Note Off suffix scan;
 * - Audio-thread-owned `uint64_t pending_note_off_mask` priority monotonic drain (clearing only on `ADSP_OK`);
 * - Preallocated in-place scratch buffers, `data64`-only rejection, `params->flush()`, and state save/load.
 */
#ifndef ALIEN_AUDIO_RT_ADSP_CLAP_ADAPTER_H
#define ALIEN_AUDIO_RT_ADSP_CLAP_ADAPTER_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#include "../adsp_abi.h"
#include "../native/adsp_gate.h"

#ifdef __cplusplus
extern "C" {
#endif

/* ---- Bounded RT event-processing ceilings (Phase 3 Design §4.2) ---- */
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

/* Registration entry binding one audited `audio_rt` kernel to its CLAP metadata. */
struct adsp_clap_reg {
  struct adsp_kernel_vtable vt;
  const struct adsp_plugin_desc *desc;
  clap_plugin_descriptor_t clap_desc;
};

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

#ifdef __cplusplus
}
#endif

#endif /* ALIEN_AUDIO_RT_ADSP_CLAP_ADAPTER_H */
