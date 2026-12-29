/* MIT CLAP v1.2 plugin adapter. */
#include "adsp_clap_adapter.h"
#include <adsp_clap_adapter_s.h>
#include <adsp_native_leaf_s.h>
#include <adsp_plugin_leaf_s.h>
#include <adsp_clap_leaf_s.h>
#if defined(__BYTE_ORDER__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "adsp_clap_adapter requires a little-endian target"
#endif
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
struct adsp_clap_voices {
  _Atomic uint64_t active_mask;
  _Atomic uint64_t pending_off_mask;
  uint64_t age_counter;
  uint64_t age[ADSP_MAX_VOICES];
  int32_t note_id[ADSP_MAX_VOICES];
  int16_t key[ADSP_MAX_VOICES];
  int16_t ch[ADSP_MAX_VOICES];
};
struct adsp_active_ctx {
  struct adsp_gate gate;
  void *slab;
  uint32_t slab_bytes, sample_rate, max_frames, ring_cap, channels_in, channels_out;
  int slab_mlocked;
  float *in_scratch_mem, *out_scratch_mem, *in_ptrs[32], *out_ptrs[32];
  struct adsp_clap_voices voices;
  struct adsp_active_ctx *retired_next;
};
struct adsp_param_table {
  _Atomic uint64_t bits[ADSP_MAX_PARAMS];
  uint64_t lut[128];
};
struct adsp_clap_adapter {
  clap_plugin_t plugin;
  struct adsp_kernel_vtable vt;
  const struct adsp_plugin_desc *desc;
  uint64_t quiesce_timeout_ns;
  _Atomic(struct adsp_active_ctx *) active_ctx;
  struct adsp_active_ctx *retired_list;
  struct adsp_param_table pt;
  uint32_t np;         /* Parameters, at most ADSP_MAX_PARAMS. */
  int64_t params_len;  /* Bytes of desc->params the leaves may read. */
  _Atomic uint64_t param_dirty_mask;
  adsp_clap_load_hook_fn load_hook;
  void *load_hook_user;
};

struct clap_voice_work {
  struct adsp_event batch[4];
  uint64_t push[6], decoded[4];
  uint32_t times[ADSP_SHIM_MAX_EVENTS_PER_CALL];
  uint64_t queue[ADSP_SHIM_MAX_EVENTS_PER_CALL];
};

struct clap_render {
  struct adsp_active_ctx *context;
  struct adsp_clap_adapter *adapter;
  const clap_audio_buffer_t *inputs;
  clap_audio_buffer_t *outputs;
  const void *events;
  uint32_t frames, chunk_limit, ring_capacity, sample_rate, param_count;
  uint64_t dirty;
};
/* Layouts and constants the leaves read by offset or bake in. */
#define PIN(c, a, n) ((c) == (a) && (a) == (n))
#define ABI_(check, ...) check(__VA_ARGS__)
#define ABI(check, ...) ABI_(check, RECORD, __VA_ARGS__)
#define ABI_SIZE(c, a, n) PIN(sizeof(c), a##_SIZEOF, n)
#define ABI_OFFSET(c, a, f, g, n) && PIN(offsetof(c, f), a##_OFF_##g, n)
#define ABI_TYPE(c, a, f, t) && _Generic(((c *)0)->f, t: 1, default: 0)
#define F(f, n) ABI(ABI_OFFSET, f, f, n)
#define RENAMED(f, g, n) ABI(ABI_OFFSET, f, g, n)
#define TYPE(f, t) ABI(ABI_TYPE, f, t)
#define LAYOUT(n, ...) _Static_assert(ABI(ABI_SIZE, n) __VA_ARGS__, "CLAP layout mismatch");
#define RECORD struct adsp_param_table, adspparamtable
LAYOUT(1536, F(bits, 0) F(lut, 512) && _Alignof(struct adsp_param_table) == 8)
#undef RECORD
#define RECORD struct adsp_clap_voices, adspclapvoices
LAYOUT(1048, F(active_mask, 0) F(pending_off_mask, 8) F(age_counter, 16) F(age, 24)
  F(note_id, 536) F(key, 792) F(ch, 920)
  TYPE(age_counter, uint64_t) TYPE(key[0], int16_t) TYPE(ch[0], int16_t) TYPE(note_id[0], int32_t)
  TYPE(age[0], uint64_t) && _Alignof(struct adsp_clap_voices) == 8)
#undef RECORD
#define RECORD struct adsp_param_desc, adspparamdesc
LAYOUT(40, F(id, 0) F(name, 8) RENAMED(min_val, min_bits, 16) RENAMED(max_val, max_bits, 24)
  RENAMED(default_val, default_bits, 32) TYPE(id, uint32_t) TYPE(min_val, double) TYPE(max_val, double)
  TYPE(default_val, double))
#undef RECORD
#define RECORD struct adsp_plugin_desc, clapdescriptor
LAYOUT(56, F(abi_version, 0) F(id, 8) F(name, 16) F(param_count, 24)
  F(params, 32) F(note_map, 40) F(state_version, 48))
#undef RECORD
#define RECORD struct adsp_note_map, adspnotemap
LAYOUT(28, F(voice_count, 0) F(base_param_id, 4) F(param_stride, 8) F(gate_off, 12)
  F(freq_off, 16) F(vel_off, 20)
  F(pitch_unit, 24) TYPE(voice_count, uint32_t) TYPE(base_param_id, uint32_t) TYPE(param_stride, uint32_t)
  TYPE(gate_off, uint32_t) TYPE(freq_off, uint32_t) TYPE(vel_off, uint32_t))
#undef RECORD
#define RECORD struct adsp_event, adspevent
LAYOUT(24, F(kind, 0) F(flags, 2) F(target, 4) F(when, 8) F(group, 12)
  RENAMED(value, value_bits, 16) TYPE(kind, uint16_t)
  TYPE(target, uint32_t) TYPE(when, uint32_t) TYPE(value, double))
#undef RECORD
#define RECORD struct clap_audio_port_info, clapaudioportinfo
LAYOUT(288, F(id, 0) F(name, 4) F(flags, 260) F(channel_count, 264) F(port_type, 272) F(in_place_pair, 280))
#undef RECORD
#define RECORD struct clap_note_port_info, clapnoteportinfo
LAYOUT(268, F(id, 0) F(supported_dialects, 4) F(preferred_dialect, 8) F(name, 12))
#undef RECORD
#define RECORD struct clap_param_info, clapparaminfo
LAYOUT(1320, F(id, 0) F(flags, 4) F(cookie, 8) F(name, 16) F(module, 272)
  RENAMED(min_value, min_bits, 1296)
  RENAMED(max_value, max_bits, 1304) RENAMED(default_value, default_bits, 1312)
  TYPE(flags, uint32_t) TYPE(min_value, double))
#undef RECORD
/* Serialized state uses three u32 words and packed 4+8 byte entries. */
struct clap_state_header {
  uint32_t magic, version, count;
};
#define RECORD struct clap_state_header, clapstateheader
LAYOUT(12, F(magic, 0) F(version, 4) F(count, 8))
#undef RECORD
struct clap_state_param {
  uint8_t id[4], value_bits[8];
};
#define RECORD struct clap_state_param, clapstateparam
LAYOUT(12, F(id, 0) F(value_bits, 4))
#undef RECORD
_Static_assert(ATOMIC_LLONG_LOCK_FREE == 2 && ATOMIC_LONG_LOCK_FREE == 2 &&
  ATOMIC_POINTER_LOCK_FREE == 2 && sizeof(float) == 4 && sizeof(void *) == 8 &&
  sizeof(size_t) == 8 && sizeof(uintptr_t) == 8 &&
  sizeof(_Atomic uint64_t) == 8 && _Alignof(_Atomic uint64_t) == 8, "64-bit audio ABI required");
#define CL_F(T, f, n) (offsetof(struct T, f) == (n))
_Static_assert(sizeof(clap_event_header_t) == clapeventheader_SIZEOF &&
  CL_F(clap_event_header, time, clapeventheader_OFF_time) &&
  CL_F(clap_event_header, space_id, 8) && CL_F(clap_event_header, type, clapeventheader_OFF_type) &&
  sizeof(clap_event_note_t) == 40 && CL_F(clap_event_note, note_id, 16) &&
  CL_F(clap_event_note, channel, 22) && CL_F(clap_event_note, key, 24) &&
  CL_F(clap_event_note, velocity, 32) && sizeof(clap_event_param_value_t) == 56 &&
  CL_F(clap_event_param_value, param_id, 16) && CL_F(clap_event_param_value, value, 48) &&
  ADSP_MAX_PARAMS == 64u && ADSP_MAX_VOICES == 64u && ADSP_PARAM_NONE == 0xFFFFFFFFu &&
  ADSP_EV_PARAM == 1u && ADSP_EV_FLAG_SINGLE == 0u && ADSP_ABI_VERSION_V1 == 1u &&
  ADSP_OK == 0 && ADSP_ERR_ARG == -2 && ADSP_SHIM_MAX_EVENTS_PER_CALL == 256u &&
  ADSP_SHIM_MAX_SUFFIX_SCAN == 2048u && ADSP_SHIM_NOTE_OFF_DRAIN_CAP == 16u &&
  ADSP_PITCH_DT_NORM == 1u && CLAP_AUDIO_PORT_IS_MAIN == 1u && CLAP_NOTE_DIALECT_CLAP == 1u &&
  CLAP_PARAM_IS_STEPPED == 1u && CLAP_PARAM_IS_AUTOMATABLE == 32u && CLAP_INVALID_ID == 0xFFFFFFFFu &&
  CLAP_PROCESS_ERROR == 0 && CLAP_PROCESS_CONTINUE == 1 && CLAP_EVENT_PARAM_VALUE == 5 &&
  CLAP_EVENT_NOTE_OFF == 1 && CLAP_EVENT_NOTE_CHOKE == 2, "CLAP layout mismatch");
#undef CL_F

#define RECORD struct clap_voice_work, clapvoicework
LAYOUT(3248, F(batch, 0) F(push, 96) F(decoded, 144) F(times, 176) F(queue, 1200))
#undef RECORD
#define RECORD struct clap_render, claprender
LAYOUT(72, F(context, 0) F(adapter, 8) F(inputs, 16) F(outputs, 24) F(events, 32)
  F(frames, 40) F(chunk_limit, 44) F(ring_capacity, 48) F(sample_rate, 52) F(param_count, 56) F(dirty, 64))
#undef RECORD

#define VIEW(x) (uint8_t *)&(x), (int64_t)sizeof(x)
#define MAP(ad) (const uint8_t *)(ad)->desc->note_map, \
  ((ad)->desc->note_map ? sizeof(struct adsp_note_map) : 0)
#define PARAMS(ad) (const uint8_t *)(ad)->desc->params, (ad)->params_len

#ifdef _WIN32
#define ADSP_CLAP_HIDDEN
#else
#define ADSP_CLAP_HIDDEN __attribute__((visibility("hidden")))
#endif

static inline struct adsp_clap_adapter *adapter(const clap_plugin_t *plugin) {
  return plugin ? plugin->plugin_data : NULL;
}
static inline struct adsp_active_ctx *active(struct adsp_clap_adapter *ad) {
  return ad ? atomic_load_explicit(&ad->active_ctx, memory_order_acquire) : NULL;
}


enum clap_effect {
  CLAP_POSITION, CLAP_EVENT_COUNT, CLAP_EVENT_GET, CLAP_RING_PUSH, CLAP_COPY_PROCESS,
  CLAP_DIRTY_OR, CLAP_PARAM_SET, CLAP_CLEAR_CONSTANT_MASK, CLAP_WRITE, CLAP_READ,
};
static int32_t copy_and_process(const struct clap_render *io, uint32_t off, uint32_t frames) {
  struct adsp_active_ctx *ctx = io->context;
  size_t bytes = (size_t)frames * sizeof(float);
  for (uint32_t ch = 0; ch < ctx->channels_in; ++ch)
    memcpy(ctx->in_ptrs[ch], io->inputs->data32[ch] + off, bytes);
  const float *const *in = ctx->channels_in ? (const float *const *)ctx->in_ptrs : NULL;
  float *const *out = ctx->channels_out ? ctx->out_ptrs : NULL;
  int32_t result = io->adapter->vt.process(ctx->slab, in, out, frames);
  if (result == ADSP_OK) {
    for (uint32_t ch = 0; ch < ctx->channels_out; ++ch)
      memcpy(io->outputs->data32[ch] + off, ctx->out_ptrs[ch], bytes);
  }
  return result;
}

/* External leaf ABI. The companion symbol binds the flattened signature at link time. */
ADSP_CLAP_HIDDEN const unsigned char xa_leafsig_adsp_clap_invoke_8af5d240a52aef3f = 0;
ADSP_CLAP_HIDDEN
int64_t adsp_clap_invoke(uint8_t *bytes, int64_t len, int64_t op, int64_t a, int64_t b, int64_t unused) {
  (void)unused;
  if (len != sizeof(struct clap_render))
    return -1;
  struct clap_render *io = (struct clap_render *)bytes;
  const struct adsp_kernel_vtable *vt = &io->adapter->vt;
  const clap_input_events_t *events = io->events;
  struct adsp_active_ctx *ctx = io->context;
  switch (op) {
  case CLAP_POSITION: {
    uint32_t position = 0;
    return vt->position(ctx->slab, &position) == ADSP_OK ? (int64_t)position : -1;
  }
  case CLAP_EVENT_COUNT:
    return events && events->size && events->get ? events->size(events) : 0;
  case CLAP_EVENT_GET:
    return (intptr_t)events->get(events, (uint32_t)a);
  case CLAP_RING_PUSH:
    return vt->ring_push_n(ctx->slab, (const struct adsp_event *)(uintptr_t)a, (uint32_t)b);
  case CLAP_COPY_PROCESS:
    return copy_and_process(io, (uint32_t)a, (uint32_t)b);
  case CLAP_DIRTY_OR:
    atomic_fetch_or_explicit(&io->adapter->param_dirty_mask, (uint64_t)a, memory_order_release);
    return 0;
  case CLAP_PARAM_SET: {
    double value;
    memcpy(&value, &b, sizeof(value));
    return vt->param_set(ctx->slab, (uint32_t)a, value);
  }
  case CLAP_CLEAR_CONSTANT_MASK:
    if (io->outputs)
      io->outputs->constant_mask = 0;
    return 0;
  case CLAP_WRITE: {
    const clap_ostream_t *stream = io->events;
    return stream->write(stream, (const void *)(uintptr_t)a, (uint64_t)b);
  }
  case CLAP_READ: {
    const clap_istream_t *stream = io->events;
    return stream->read(stream, (void *)(uintptr_t)a, (uint64_t)b);
  }
  default:
    return -1;
  }
}

static bool enter(struct adsp_active_ctx *ctx) {
  int gap = 0;
  return ctx && adsp_gate_is_ready(&ctx->gate) && adsp_gate_try_enter(&ctx->gate, &gap) == ADSP_GATE_ADMITTED;
}
/* Deactivation and destroy may release the same idle context. */
static void release(struct adsp_active_ctx *ctx) {
  adsp_slab_free(ctx->slab, ctx->slab_bytes, ctx->slab_mlocked);
  ctx->slab = NULL;
  free(ctx->in_scratch_mem);
  ctx->in_scratch_mem = NULL;
  free(ctx->out_scratch_mem);
  ctx->out_scratch_mem = NULL;
}
static void deactivate(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adapter(plugin);
  if (!ad)
    return;
  struct adsp_active_ctx *ctx = atomic_exchange_explicit(&ad->active_ctx, NULL, memory_order_acq_rel);
  if (!ctx)
    return;
  if (adsp_gate_close_and_wait(&ctx->gate, ad->quiesce_timeout_ns) == 1)
    release(ctx);
  ctx->retired_next = ad->retired_list;
  ad->retired_list = ctx;
}
static void destroy(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adapter(plugin);
  if (!ad)
    return;
  deactivate(plugin);
  for (struct adsp_active_ctx **link = &ad->retired_list, *r; (r = *link) != NULL;) {
    /* Acquire the callback's exit without waiting. */
    if (!adsp_gate_close_and_wait(&r->gate, 0u)) {
      link = &r->retired_next;
      continue;
    }
    *link = r->retired_next;
    release(r);
    free(r);
  }
  /* A late callback still owns its context, its buffers and the adapter. Keep them alive. */
  if (!ad->retired_list)
    free(ad);
}
static bool scratch(float **mem, float **ptrs, uint32_t channels, uint32_t frames) {
  if (channels == 0)
    return true;
  *mem = calloc((size_t)adsp_s_clap_scratch_floats(channels, frames), sizeof(float));
  return adsp_s_clap_init_scratch((uint64_t *)ptrs, (intptr_t)*mem, channels, frames) != 0;
}
static bool activate(const clap_plugin_t *plugin, double rate, uint32_t min, uint32_t max) {
  (void)min;
  (void)max;
  struct adsp_clap_adapter *ad = adapter(plugin);
  uint32_t sr = (uint32_t)adsp_s_plg_clap_sr(rate);
  if (!ad || !sr)
    return false;
  deactivate(plugin);
  struct adsp_active_ctx *ctx = calloc(1, sizeof(*ctx));
  if (!ctx)
    return false;
  const struct adsp_kernel_vtable *vt = &ad->vt;
  ctx->channels_in = vt->channels_in();
  ctx->channels_out = vt->channels_out();
  ctx->max_frames = vt->max_frames();
  ctx->ring_cap = vt->ring_capacity();
  ctx->slab_bytes = vt->slab_bytes();
  ctx->sample_rate = sr;
  adsp_gate_init(&ctx->gate);
  adsp_s_clap_voices_reset(VIEW(ctx->voices));
  if (!adsp_s_clap_activate_ok(ctx->channels_in, ctx->channels_out, ctx->max_frames) ||
      !(ctx->slab = adsp_slab_alloc(ctx->slab_bytes, vt->slab_align(), &ctx->slab_mlocked)) ||
      !scratch(&ctx->in_scratch_mem, ctx->in_ptrs, ctx->channels_in, ctx->max_frames) ||
      !scratch(&ctx->out_scratch_mem, ctx->out_ptrs, ctx->channels_out, ctx->max_frames) ||
      vt->init(ctx->slab, sr) != ADSP_OK || vt->prefault(ctx->slab) != ADSP_OK) {
    release(ctx);
    free(ctx);
    return false;
  }
  struct clap_render io = {.context = ctx, .adapter = ad};
  atomic_exchange_explicit(&ad->param_dirty_mask, 0, memory_order_acq_rel);
  adsp_s_clap_apply_shadow(VIEW(io), PARAMS(ad), VIEW(ad->pt), -1);
  adsp_s_clap_zero_gates(VIEW(io), MAP(ad));
  adsp_gate_publish_ready(&ctx->gate);
  adsp_gate_open(&ctx->gate);
  atomic_store_explicit(&ad->active_ctx, ctx, memory_order_release);
  return true;
}
static void reset(const clap_plugin_t *plugin) {
  struct adsp_clap_adapter *ad = adapter(plugin);
  struct adsp_active_ctx *ctx = active(ad);
  if (!enter(ctx))
    return;
  struct clap_render io = {.context = ctx, .adapter = ad};
  ad->vt.init(ctx->slab, ctx->sample_rate);
  adsp_s_clap_voices_reset(VIEW(ctx->voices));
  atomic_exchange_explicit(&ad->param_dirty_mask, 0, memory_order_acq_rel);
  adsp_s_clap_zero_gates(VIEW(io), MAP(ad));
  adsp_s_clap_apply_shadow(VIEW(io), PARAMS(ad), VIEW(ad->pt), -1);
  adsp_gate_exit(&ctx->gate);
}
static bool valid_audio(uint32_t channels, const clap_audio_buffer_t *buffer) {
  return !channels || (buffer &&
    adsp_s_clap_validate_io_buf((const uint64_t *)buffer->data32, buffer->channel_count, channels));
}
static clap_process_status render(struct adsp_clap_adapter *ad, struct adsp_active_ctx *ctx,
                                  const clap_process_t *proc) {
  if (!proc->frames_count)
    return CLAP_PROCESS_CONTINUE;
  struct clap_render io = {
    .context = ctx, .adapter = ad, .events = proc->in_events,
    .inputs = ctx->channels_in && proc->audio_inputs_count ? proc->audio_inputs : NULL,
    .outputs = ctx->channels_out && proc->audio_outputs_count ? proc->audio_outputs : NULL,
    .frames = proc->frames_count, .chunk_limit = ctx->max_frames, .ring_capacity = ctx->ring_cap,
    .sample_rate = ctx->sample_rate, .param_count = ad->np,
  };
  if (!valid_audio(ctx->channels_in, io.inputs) || !valid_audio(ctx->channels_out, io.outputs))
    return CLAP_PROCESS_ERROR;
  io.dirty = atomic_exchange_explicit(&ad->param_dirty_mask, 0, memory_order_acquire);
  struct clap_voice_work workspace;
  uint64_t meta[3];
  return adsp_s_clap_render(VIEW(io), VIEW(workspace), VIEW(ctx->voices), MAP(ad), meta,
                           PARAMS(ad), VIEW(ad->pt));
}
static clap_process_status process(const clap_plugin_t *plugin, const clap_process_t *proc) {
  ADSP_RT_SCOPE_ENTER();
  struct adsp_clap_adapter *ad = proc ? adapter(plugin) : NULL;
  struct adsp_active_ctx *ctx = active(ad);
  clap_process_status result = CLAP_PROCESS_ERROR;
  if (ad && ad->load_hook)
    ad->load_hook(ad->load_hook_user);
  if (enter(ctx)) {
    result = render(ad, ctx, proc);
    adsp_gate_exit(&ctx->gate);
  }
  ADSP_RT_SCOPE_LEAVE();
  return result;
}

static bool ready(const clap_plugin_t *plugin) {
  (void)plugin;
  return true;
}
static void noop(const clap_plugin_t *plugin) {
  (void)plugin;
}
static uint32_t audio_count(const clap_plugin_t *plugin, bool in) {
  const struct adsp_clap_adapter *ad = adapter(plugin);
  return ad && (in ? ad->vt.channels_in() : ad->vt.channels_out()) > 0;
}
static bool audio_get(const clap_plugin_t *plugin, uint32_t index, bool in, clap_audio_port_info_t *info) {
  const struct adsp_clap_adapter *ad = adapter(plugin);
  if (!ad || !info || index != 0)
    return false;
  uint32_t ci = ad->vt.channels_in(), co = ad->vt.channels_out();
  const char *const names[] = {NULL, CLAP_PORT_MONO, CLAP_PORT_STEREO};
  const char *name = names[adsp_s_clap_port_type(in ? ci : co)];
  return adsp_s_clap_pack_audio_port(VIEW(*info), ci, co, in, (intptr_t)name) != 0;
}
static uint32_t note_count(const clap_plugin_t *plugin, bool in) {
  const struct adsp_clap_adapter *ad = adapter(plugin);
  return ad && in && ad->desc->note_map && ad->desc->note_map->voice_count > 0;
}
static bool note_get(const clap_plugin_t *plugin, uint32_t index, bool in, clap_note_port_info_t *info) {
  return info && index == 0 && note_count(plugin, in) && adsp_s_clap_pack_note_port(VIEW(*info));
}
static uint32_t param_count(const clap_plugin_t *plugin) {
  const struct adsp_clap_adapter *ad = adapter(plugin);
  return ad ? ad->np : 0;
}
static bool param_info(const clap_plugin_t *plugin, uint32_t index, clap_param_info_t *info) {
  const struct adsp_clap_adapter *ad = adapter(plugin);
  if (!ad || !info || index >= ad->np)
    return false;
  const struct adsp_param_desc *param = &ad->desc->params[index];
  return adsp_s_clap_pack_param_info(VIEW(*info), VIEW(*param), (const uint8_t *)param->name, index) != 0;
}
static bool param_value(const clap_plugin_t *plugin, clap_id id, double *out) {
  const struct adsp_clap_adapter *ad = adapter(plugin);
  return ad && out && adsp_s_clap_param_value(VIEW(ad->pt), id, ad->np, out);
}
static bool value_to_text(const clap_plugin_t *plugin, clap_id id, double value, char *buf, uint32_t cap) {
  (void)plugin;
  (void)id;
  if (!buf || !cap)
    return false;
  snprintf(buf, cap, "%.6g", value);
  return true;
}
static bool text_to_value(const clap_plugin_t *plugin, clap_id id, const char *text, double *out) {
  (void)plugin;
  (void)id;
  if (!text || !out)
    return false;
  char *end;
  double value = strtod(text, &end);
  uint64_t bits;
  memcpy(&bits, &value, sizeof(bits));
  if (end == text || !adsp_s_clap_f64_finite(bits))
    return false;
  *out = value;
  return true;
}
static void flush(const clap_plugin_t *plugin, const clap_input_events_t *in,
                  const clap_output_events_t *out) {
  (void)out;
  struct adsp_clap_adapter *ad = adapter(plugin);
  if (!ad)
    return;
  struct clap_render io = {.adapter = ad, .events = in};
  uint64_t fields[4];
  uint64_t mask = adsp_s_clap_flush(VIEW(io), VIEW(fields), PARAMS(ad), VIEW(ad->pt));
  if (mask)
    atomic_fetch_or_explicit(&ad->param_dirty_mask, mask, memory_order_release);
  io.context = active(ad);
  if (!enter(io.context))
    return;
  mask = atomic_exchange_explicit(&ad->param_dirty_mask, 0, memory_order_acquire);
  adsp_s_clap_apply_shadow(VIEW(io), PARAMS(ad), VIEW(ad->pt), mask);
  adsp_gate_exit(&io.context->gate);
}
static bool save(const clap_plugin_t *plugin, const clap_ostream_t *stream) {
  struct adsp_clap_adapter *ad = adapter(plugin);
  if (!ad || !stream || !stream->write)
    return false;
  struct clap_render io = {.adapter = ad, .events = stream};
  uint32_t buf[3 + ADSP_MAX_PARAMS * 3];
  return adsp_s_clap_save(VIEW(io), VIEW(buf), PARAMS(ad), VIEW(ad->pt),
                         ad->desc->state_version, ad->np) != 0;
}
static bool load(const clap_plugin_t *plugin, const clap_istream_t *stream) {
  struct adsp_clap_adapter *ad = adapter(plugin);
  if (!ad || !stream || !stream->read)
    return false;
  struct clap_render io = {.adapter = ad, .events = stream};
  uint32_t buf[3 + ADSP_MAX_PARAMS * 3];
  return adsp_s_clap_load(VIEW(io), VIEW(buf), PARAMS(ad), VIEW(ad->pt), ad->desc->state_version) != 0;
}
static const void *extension(const clap_plugin_t *plugin, const char *id) {
  (void)plugin;
  static const clap_plugin_audio_ports_t audio = {audio_count, audio_get};
  static const clap_plugin_note_ports_t note = {note_count, note_get};
  static const clap_plugin_params_t params = {
    param_count, param_info, param_value, value_to_text, text_to_value, flush,
  };
  static const clap_plugin_state_t state = {save, load};
  const void *const extensions[] = {NULL, &audio, &note, &params, &state};
  return extensions[adsp_s_clap_ext_id((const uint8_t *)id)];
}

const clap_plugin_t *adsp_clap_plugin_create(const struct adsp_kernel_vtable *vt,
                                            const struct adsp_plugin_desc *desc,
                                            const clap_plugin_descriptor_t *clap_desc,
                                            const clap_host_t *host, uint64_t timeout) {
  (void)host;
  if (!vt || !desc || !clap_desc || !adsp_s_clap_desc_valid(VIEW(*desc)) ||
      !adsp_validate_kernel_vtable(vt, ADSP_DEFAULT_H_MAX))
    return NULL;
  struct adsp_clap_adapter *ad = calloc(1, sizeof(*ad));
  if (!ad)
    return NULL;
  ad->plugin = (clap_plugin_t){
    clap_desc, ad, ready, destroy, activate, deactivate, ready, noop, reset, process, extension, noop,
  };
  ad->vt = *vt;
  ad->desc = desc;
  ad->np = desc->param_count;
  ad->params_len = adsp_s_clap_param_bytes(desc->params != NULL, ad->np);
  ad->quiesce_timeout_ns = timeout ? timeout : 500000000;
  atomic_init(&ad->active_ctx, NULL);
  atomic_init(&ad->param_dirty_mask, 0);
  adsp_s_clap_param_lut_build(PARAMS(ad), VIEW(ad->pt));
  return &ad->plugin;
}
int adsp_clap_set_param_offthread(const clap_plugin_t *plugin, uint32_t id, double value) {
  struct adsp_clap_adapter *ad = adapter(plugin);
  if (!ad)
    return 0;
  uint64_t bits;
  memcpy(&bits, &value, sizeof(bits));
  int64_t slot = adsp_s_clap_store(VIEW(ad->pt), PARAMS(ad), id, bits);
  if (slot < 0)
    return 0;
  atomic_fetch_or_explicit(&ad->param_dirty_mask, UINT64_C(1) << slot, memory_order_release);
  return 1;
}
uint64_t adsp_clap_get_active_voice_mask(const clap_plugin_t *plugin) {
  const struct adsp_active_ctx *ctx = active(adapter(plugin));
  return ctx ? atomic_load_explicit(&ctx->voices.active_mask, memory_order_acquire) : 0;
}
uint64_t adsp_clap_get_pending_note_off_mask(const clap_plugin_t *plugin) {
  const struct adsp_active_ctx *ctx = active(adapter(plugin));
  return ctx ? atomic_load_explicit(&ctx->voices.pending_off_mask, memory_order_acquire) : 0;
}
void adsp_clap_set_load_hook(const clap_plugin_t *plugin, adsp_clap_load_hook_fn hook, void *user) {
  struct adsp_clap_adapter *ad = adapter(plugin);
  if (ad) {
    ad->load_hook = hook;
    ad->load_hook_user = user;
  }
}
