/* tests/audio_rt/plugin_shim_test.c -- minimal C ABI/vtable/COM/pthread bridge for Pure-Alien
 * tests/audio_rt/plugin_shim_driver.aln (Phase 3 Track A3 CLAP/AUv3/WASAPI verification harness). */
#define _POSIX_C_SOURCE 200809L

#include <dlfcn.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "adsp_abi.h"
#include "native/adsp_gate.h"
#include "native/adsp_fifo.h"
#include "clap/adsp_clap_adapter.h"
#include "apple/adsp_auv3.h"
#include "windows/adsp_wasapi.h"

ADSP_DECLARE_KERNEL(adsp_w1_biquad8);
ADSP_DECLARE_KERNEL(adsp_w3_synth64);
ADSP_DECLARE_KERNEL(adsp_w5_freeverb);

/* ---- CLAP dynamic event list & memory/hostile streams ---- */
struct test_ev_list { const clap_event_header_t **items; uint32_t count; };
static uint32_t ev_list_size(const clap_input_events_t *l) { return ((const struct test_ev_list *)l->ctx)->count; }
static const clap_event_header_t *ev_list_get(const clap_input_events_t *l, uint32_t i) {
  const struct test_ev_list *tl = (const struct test_ev_list *)l->ctx;
  return (i < tl->count) ? tl->items[i] : NULL;
}

static clap_event_note_t mk_note(uint16_t ty, uint32_t t, int32_t nid, int16_t ch, int16_t key, double vel) {
  clap_event_note_t e; memset(&e, 0, sizeof(e));
  e.header.size = (uint32_t)sizeof(e); e.header.time = t;
  e.header.space_id = CLAP_CORE_EVENT_SPACE_ID; e.header.type = ty;
  e.note_id = nid; e.port_index = 0; e.channel = ch; e.key = key; e.velocity = vel;
  return e;
}
static clap_event_param_value_t mk_param(uint32_t t, clap_id pid, double val) {
  clap_event_param_value_t e; memset(&e, 0, sizeof(e));
  e.header.size = (uint32_t)sizeof(e); e.header.time = t;
  e.header.space_id = CLAP_CORE_EVENT_SPACE_ID; e.header.type = CLAP_EVENT_PARAM_VALUE;
  e.param_id = pid; e.note_id = -1; e.port_index = -1; e.channel = -1; e.key = -1; e.value = val;
  return e;
}

struct mem_stream { uint8_t buf[4096]; size_t len, pos; };
static int64_t ms_write(const clap_ostream_t *s, const void *b, uint64_t sz) {
  struct mem_stream *ms = (struct mem_stream *)s->ctx;
  if (ms->len + sz > sizeof(ms->buf)) return -1;
  memcpy(ms->buf + ms->len, b, (size_t)sz); ms->len += (size_t)sz; return (int64_t)sz;
}
static int64_t ms_read(const clap_istream_t *s, void *b, uint64_t sz) {
  struct mem_stream *ms = (struct mem_stream *)s->ctx;
  if (ms->pos + sz > ms->len) return -1;
  memcpy(b, ms->buf + ms->pos, (size_t)sz); ms->pos += (size_t)sz; return (int64_t)sz;
}

struct hostile_stream_ctx { int call, mode; };
static int64_t hostile_is_read(const clap_istream_t *s, void *buf, uint64_t sz) {
  struct hostile_stream_ctx *c = (struct hostile_stream_ctx *)s->ctx;
  int n = c->call++;
  if (c->mode == 0) { if (sz > 0u) ((uint8_t *)buf)[0] = 0u; return (int64_t)sz + 1; }
  if (n == 0) { if (sz > 0u) ((uint8_t *)buf)[0] = 0x41u; return 1; }
  return INT64_MAX;
}
static int64_t hostile_os_write(const clap_ostream_t *s, const void *buf, uint64_t sz) {
  (void)buf;
  struct hostile_stream_ctx *c = (struct hostile_stream_ctx *)s->ctx;
  int n = c->call++;
  if (c->mode == 0) return (int64_t)sz + 1;
  return (n == 0) ? 1 : INT64_MAX;
}

/* ---- CLAP `.so` & plugin method thunks ---- */
struct clap_so_handle {
  void *dl;
  const clap_plugin_entry_t *entry;
  const clap_plugin_factory_t *fac;
  clap_host_t host;
};

void *ps_clap_open(const char *so_path, uint32_t *out_count) {
  void *dl = dlopen(so_path, RTLD_NOW | RTLD_LOCAL);
  if (!dl) return NULL;
  const clap_plugin_entry_t *entry = (const clap_plugin_entry_t *)dlsym(dl, "clap_entry");
  if (!entry || !clap_version_is_compatible(entry->clap_version) || !entry->init(so_path)) { dlclose(dl); return NULL; }
  const clap_plugin_factory_t *fac = (const clap_plugin_factory_t *)entry->get_factory(CLAP_PLUGIN_FACTORY_ID);
  if (!fac) { entry->deinit(); dlclose(dl); return NULL; }
  struct clap_so_handle *h = (struct clap_so_handle *)calloc(1, sizeof(*h));
  if (!h) { entry->deinit(); dlclose(dl); return NULL; }
  h->dl = dl; h->entry = entry; h->fac = fac;
  h->host.clap_version.major = 1u; h->host.clap_version.minor = 2u; h->host.name = "adsp-test-host";
  if (out_count) *out_count = fac->get_plugin_count(fac);
  return h;
}
void ps_clap_close(void *vh) {
  struct clap_so_handle *h = (struct clap_so_handle *)vh;
  if (!h) return;
  h->entry->deinit(); dlclose(h->dl); free(h);
}
const char *ps_clap_desc_id(void *vh, uint32_t idx) {
  struct clap_so_handle *h = (struct clap_so_handle *)vh;
  const clap_plugin_descriptor_t *d = h->fac->get_plugin_descriptor(h->fac, idx);
  return d ? d->id : "";
}
const clap_plugin_t *ps_clap_create(void *vh, const char *id) {
  struct clap_so_handle *h = (struct clap_so_handle *)vh;
  const clap_plugin_t *p = h->fac->create_plugin(h->fac, &h->host, id);
  if (p && !p->init(p)) { p->destroy(p); return NULL; }
  return p;
}
int32_t ps_clap_activate(const clap_plugin_t *p, double sr, uint32_t mn, uint32_t mx) { return p->activate(p, sr, mn, mx) ? 1 : 0; }
void ps_clap_deactivate(const clap_plugin_t *p) { p->deactivate(p); }
void ps_clap_reset(const clap_plugin_t *p) { p->reset(p); }
void ps_clap_destroy(const clap_plugin_t *p) { p->destroy(p); }

int32_t ps_clap_proc_audio(const clap_plugin_t *p, uint32_t nf, float *in_l, float *in_r,
                           float *out_l, float *out_r, uint64_t *const_mask_io, int32_t use_f64) {
  float *ips[2] = {in_l, in_r}, *ops[2] = {out_l, out_r};
  double d0[64] = {0}, d1[64] = {0}; double *dps[2] = {d0, d1};
  clap_audio_buffer_t ib = {use_f64 ? NULL : ips, use_f64 ? dps : NULL, 2u, 0u, 0u};
  clap_audio_buffer_t ob = {use_f64 ? NULL : ops, use_f64 ? dps : NULL, 2u, 0u, const_mask_io ? *const_mask_io : 0ull};
  clap_process_t pr; memset(&pr, 0, sizeof(pr));
  pr.frames_count = nf;
  if (in_l && in_r) { pr.audio_inputs = (in_l == out_l && in_r == out_r) ? &ob : &ib; pr.audio_inputs_count = 1u; }
  pr.audio_outputs = &ob; pr.audio_outputs_count = 1u;
  int32_t st = (int32_t)p->process(p, &pr);
  if (const_mask_io) *const_mask_io = ob.constant_mask;
  return st;
}

int32_t ps_clap_params_info(const clap_plugin_t *p, uint32_t slot, uint32_t *out_cnt, uint32_t *out_id) {
  const clap_plugin_params_t *pm = (const clap_plugin_params_t *)p->get_extension(p, CLAP_EXT_PARAMS);
  if (!pm) return 0;
  if (out_cnt) *out_cnt = pm->count(p);
  if (out_id) {
    clap_param_info_t pi;
    if (!pm->get_info(p, slot, &pi)) return 0;
    *out_id = pi.id;
  }
  return 1;
}
int32_t ps_clap_param_get(const clap_plugin_t *p, uint32_t pid, double *out_v) {
  const clap_plugin_params_t *pm = (const clap_plugin_params_t *)p->get_extension(p, CLAP_EXT_PARAMS);
  return (pm && pm->get_value(p, pid, out_v)) ? 1 : 0;
}
int32_t ps_clap_param_t2v(const clap_plugin_t *p, uint32_t pid, const char *txt, double *out_v) {
  const clap_plugin_params_t *pm = (const clap_plugin_params_t *)p->get_extension(p, CLAP_EXT_PARAMS);
  return (pm && pm->text_to_value(p, pid, txt, out_v)) ? 1 : 0;
}
void ps_clap_flush_one(const clap_plugin_t *p, uint32_t pid, double val) {
  const clap_plugin_params_t *pm = (const clap_plugin_params_t *)p->get_extension(p, CLAP_EXT_PARAMS);
  if (!pm) return;
  clap_event_param_value_t ev = mk_param(0u, pid, val);
  const clap_event_header_t *a[1] = {&ev.header};
  struct test_ev_list tl = {a, 1u};
  clap_input_events_t in = {&tl, ev_list_size, ev_list_get};
  pm->flush(p, &in, NULL);
}
void *ps_clap_ms_new(void) { return calloc(1, sizeof(struct mem_stream)); }
int32_t ps_clap_state_save(const clap_plugin_t *p, void *vms) {
  const clap_plugin_state_t *st = (const clap_plugin_state_t *)p->get_extension(p, CLAP_EXT_STATE);
  if (!st) return 0;
  clap_ostream_t os = {vms, ms_write};
  return st->save(p, &os) ? 1 : 0;
}
int32_t ps_clap_state_load(const clap_plugin_t *p, void *vms, uint32_t trunc_len) {
  const clap_plugin_state_t *st = (const clap_plugin_state_t *)p->get_extension(p, CLAP_EXT_STATE);
  if (!st) return 0;
  struct mem_stream copy = *(const struct mem_stream *)vms;
  copy.pos = 0u;
  if (trunc_len > 0u && trunc_len < copy.len) copy.len = trunc_len;
  clap_istream_t is = {&copy, ms_read};
  return st->load(p, &is) ? 1 : 0;
}
int32_t ps_clap_hostile_io(const clap_plugin_t *p, int32_t mode, int32_t is_load) {
  const clap_plugin_state_t *st = (const clap_plugin_state_t *)p->get_extension(p, CLAP_EXT_STATE);
  if (!st) return -1;
  struct hostile_stream_ctx hc = {0, mode};
  if (is_load) { clap_istream_t is = {&hc, hostile_is_read}; return st->load(p, &is) ? 1 : 0; }
  clap_ostream_t os = {&hc, hostile_os_write}; return st->save(p, &os) ? 1 : 0;
}

/* Process CLAP synth with event batch: kind=0 empty, 1=single note, 2=N auto + opt tail note, 3=batch of N note-ons. */
int32_t ps_clap_proc_evs(const clap_plugin_t *p, float *ol, float *or_b, int32_t kind,
                         uint32_t count, uint32_t nty, int32_t nid, int32_t key, double vel, uint32_t pid) {
  float *op[2] = {ol, or_b};
  clap_audio_buffer_t ob = {op, NULL, 2u, 0u, 0u};
  clap_process_t pr; memset(&pr, 0, sizeof(pr));
  pr.frames_count = 128u; pr.audio_outputs = &ob; pr.audio_outputs_count = 1u;
  if (kind == 0) return (int32_t)p->process(p, &pr);
  if (kind == 1) {
    clap_event_note_t ev = mk_note((uint16_t)nty, 0u, nid, 0, (int16_t)key, vel);
    const clap_event_header_t *a[1] = {&ev.header};
    struct test_ev_list tl = {a, 1u}; clap_input_events_t in = {&tl, ev_list_size, ev_list_get};
    pr.in_events = &in; return (int32_t)p->process(p, &pr);
  }
  if (kind == 3) {
    clap_event_note_t ns[16]; const clap_event_header_t *a[16];
    uint32_t n = count > 16u ? 16u : count;
    for (uint32_t i = 0u; i < n; i++) {
      ns[i] = mk_note(CLAP_EVENT_NOTE_ON, 0u, nid + (int32_t)i, 0, (int16_t)(36 + (((uint32_t)key + i) % 48u)), vel);
      a[i] = &ns[i].header;
    }
    struct test_ev_list tl = {a, n}; clap_input_events_t in = {&tl, ev_list_size, ev_list_get};
    pr.in_events = &in; return (int32_t)p->process(p, &pr);
  }
  if (kind == 5) {
    clap_event_note_t n0 = mk_note(CLAP_EVENT_NOTE_ON, 0u, nid, 0, (int16_t)key, vel);
    clap_event_note_t n1 = mk_note(CLAP_EVENT_NOTE_ON, 0u, nid + 1, 0, (int16_t)(key + 4), vel);
    const clap_event_header_t *a[2] = {&n0.header, &n1.header};
    struct test_ev_list tl = {a, 2u}; clap_input_events_t in = {&tl, ev_list_size, ev_list_get};
    pr.in_events = &in; return (int32_t)p->process(p, &pr);
  }
  /* kind == 2 (auto only) or kind == 4 (auto + tail note off). */
  uint32_t total = count + (kind == 4 ? 1u : 0u);
  const clap_event_header_t **ptrs = (const clap_event_header_t **)malloc(total * sizeof(*ptrs));
  clap_event_param_value_t *pevs = (clap_event_param_value_t *)malloc((count <= 300u ? count : 1u) * sizeof(*pevs));
  if (!ptrs || !pevs) { free(ptrs); free(pevs); return CLAP_PROCESS_ERROR; }
  if (count <= 300u) {
    for (uint32_t i = 0u; i < count; i++) {
      pevs[i] = mk_param(i % 128u, pid, 0.25 + 0.001 * (double)(i % 50u));
      ptrs[i] = &pevs[i].header;
    }
  } else {
    pevs[0] = mk_param(0u, pid, 0.8);
    for (uint32_t i = 0u; i < count; i++) ptrs[i] = &pevs[0].header;
  }
  clap_event_note_t tail = mk_note((uint16_t)nty, count <= 300u ? 64u : 0u, nid, 0, (int16_t)key, 0.0);
  if (kind == 4) ptrs[count] = &tail.header;
  struct test_ev_list tl = {ptrs, total}; clap_input_events_t in = {&tl, ev_list_size, ev_list_get};
  pr.in_events = &in;
  int32_t st = (int32_t)p->process(p, &pr);
  free(pevs); free(ptrs);
  return st;
}

/* ---- Paused load-before-enter race pthread ---- */
struct pause_race_ctx { const clap_plugin_t *plugin; _Atomic int hit, rel, done, st; };
static void pause_load_hook(void *u) {
  struct pause_race_ctx *rc = (struct pause_race_ctx *)u;
  atomic_store_explicit(&rc->hit, 1, memory_order_release);
  while (atomic_load_explicit(&rc->rel, memory_order_acquire) == 0) __asm__ volatile("" ::: "memory");
}
static void *pause_audio_thread(void *u) {
  struct pause_race_ctx *rc = (struct pause_race_ctx *)u;
  float ol[128] = {0}, or_b[128] = {0};
  int32_t st = ps_clap_proc_audio(rc->plugin, 128u, NULL, NULL, ol, or_b, NULL, 0);
  atomic_store_explicit(&rc->st, st, memory_order_release);
  atomic_store_explicit(&rc->done, 1, memory_order_release);
  return NULL;
}
int32_t ps_clap_pause_race(const clap_plugin_t *p) {
  struct pause_race_ctx prc = {p, 0, 0, 0, -1};
  adsp_clap_set_load_hook(p, pause_load_hook, &prc);
  pthread_t th;
  if (pthread_create(&th, NULL, pause_audio_thread, &prc) != 0) {
    adsp_clap_set_load_hook(p, NULL, NULL);
    return -1;
  }
  while (atomic_load_explicit(&prc.hit, memory_order_acquire) == 0 &&
         atomic_load_explicit(&prc.done, memory_order_acquire) == 0) {}
  int hit = atomic_load_explicit(&prc.hit, memory_order_acquire);
  if (hit) p->deactivate(p);
  atomic_store_explicit(&prc.rel, 1, memory_order_release);
  int jrc = pthread_join(th, NULL);
  adsp_clap_set_load_hook(p, NULL, NULL);
  return (hit && jrc == 0) ? atomic_load(&prc.st) : -1;
}

/* ---- Slots64 + Fault-Injecting ring_push_n ---- */
static _Atomic int g_fail_rp = 0;
static int32_t w3_fault_rp(void *s, const struct adsp_event *e, uint32_t n) {
  return atomic_load_explicit(&g_fail_rp, memory_order_acquire) ? ADSP_ERR_FULL : adsp_w3_synth64_ring_push_n(s, e, n);
}
void ps_set_fail_rp(int32_t on) { atomic_store(&g_fail_rp, on); }
const clap_plugin_t *ps_create_slots64(void) {
  static struct adsp_param_desc p64[64];
  static char names[64][16];
  static int inited = 0;
  if (!inited) {
    for (uint32_t i = 0u; i < 64u; i++) {
      snprintf(names[i], sizeof(names[i]), "p_%u", i);
      p64[i] = (struct adsp_param_desc){i, names[i], 0.00001, 0.45, 0.01};
    }
    inited = 1;
  }
  static const struct adsp_note_map nm = {64u, 0u, 1u, 64u, 0u, ADSP_PARAM_NONE, ADSP_PITCH_DT_NORM};
  static const struct adsp_plugin_desc desc = {ADSP_ABI_VERSION_V1, "org.alien.test.slots64", "Slots64", 64u, p64, &nm, 1u};
  static clap_plugin_descriptor_t cdesc = {{1u, 2u, 0u}, "org.alien.test.slots64", "Slots64", NULL, NULL, NULL, NULL, NULL, NULL, NULL};
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w3_synth64);
  vt.ring_push_n = w3_fault_rp;
  const clap_plugin_t *p = adsp_clap_plugin_create(&vt, &desc, &cdesc, NULL, 500000000ull);
  if (p && !p->init(p)) { p->destroy(p); return NULL; }
  return p;
}

/* ---- AUv3 bridge helpers ---- */
struct ps_auv3_env {
  struct adsp_auv3_adapter ad;
  void *reused_ptr[2];
  uint32_t reused_bytes[2];
};

void *ps_auv3_new(void) {
  static const struct adsp_param_desc w3_ps[6] = {
    {128u, "svf_g", 0.01, 1.5, 0.25}, {129u, "svf_k", 0.1, 2.0, 0.8}, {130u, "atk", 0.0001, 1.0, 0.01},
    {131u, "dec", 0.0001, 1.0, 0.002}, {132u, "sus", 0.0, 1.0, 0.7}, {133u, "rel", 0.0001, 1.0, 0.005}
  };
  static const struct adsp_note_map w3_nm = {64u, 0u, 1u, 64u, 0u, ADSP_PARAM_NONE, ADSP_PITCH_DT_NORM};
  static const struct adsp_plugin_desc w3_desc = {ADSP_ABI_VERSION_V1, "org.alien.auv3.w3", "W3 AUv3", 6u, w3_ps, &w3_nm, 1u};
  struct ps_auv3_env *env = (struct ps_auv3_env *)calloc(1, sizeof(*env));
  if (!env) return NULL;
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w3_synth64);
  if (!adsp_auv3_adapter_init(&env->ad, &vt, &w3_desc, 500000000ull)) { free(env); return NULL; }
  return env;
}
void ps_auv3_free(void *venv) {
  if (!venv) return;
  struct ps_auv3_env *env = (struct ps_auv3_env *)venv;
  adsp_auv3_adapter_destroy(&env->ad);
  free(env);
}
int32_t ps_auv3_alloc(void *venv, uint32_t sr, uint32_t hm) {
  if (!venv) return 0;
  struct ps_auv3_env *env = (struct ps_auv3_env *)venv;
  env->reused_ptr[0] = env->reused_ptr[1] = NULL;
  env->reused_bytes[0] = env->reused_bytes[1] = 0u;
  return adsp_auv3_adapter_allocate(&env->ad, sr, hm) ? 1 : 0;
}
void ps_auv3_dealloc(void *venv) {
  if (!venv) return;
  struct ps_auv3_env *env = (struct ps_auv3_env *)venv;
  env->reused_ptr[0] = env->reused_ptr[1] = NULL;
  env->reused_bytes[0] = env->reused_bytes[1] = 0u;
  adsp_auv3_adapter_deallocate(&env->ad);
}
void ps_auv3_masks(void *venv, uint64_t *act, uint64_t *pend) {
  struct ps_auv3_env *env = (struct ps_auv3_env *)venv;
  struct adsp_auv3_adapter *ad = env ? &env->ad : NULL;
  *act = (ad && ad->active_ctx) ? ad->active_ctx->voices.active_voice_mask : 0ull;
  *pend = (ad && ad->active_ctx) ? ad->active_ctx->voices.pending_note_off_mask : 0ull;
}
/* mode: 0=empty(host_bufs), 1=midi_note_on(mData==NULL->saves reused), 2=300_param+note_off(reuses), 3=bad_ch1, 4=locked(host_bufs), 5=ctx_suffix_ovf(reuses), 6=empty(reuses larger 1024B) */
int32_t ps_auv3_render(void *venv, int32_t mode, int64_t base_ts, uint32_t nf, uint32_t *out_info) {
  struct ps_auv3_env *env = (struct ps_auv3_env *)venv;
  struct adsp_auv3_adapter *ad = env ? &env->ad : NULL;
  if (!ad || !ad->active_ctx) return -99;
  struct adsp_au_buffer ob[2]; memset(ob, 0, sizeof(ob));
  ob[0].num_channels = 1u; ob[1].num_channels = 1u;
  float small_b[4] = {0};
  float host0[256] = {0}, host1[256] = {0};
  if (mode == 0 || mode == 4) {
    uint32_t bytes = (nf <= 256u ? nf : 256u) * (uint32_t)sizeof(float);
    ob[0].data = host0; ob[0].data_byte_size = bytes;
    ob[1].data = host1; ob[1].data_byte_size = bytes;
  } else if (mode == 2 || mode == 5 || mode == 6) {
    /* Reuse the renderer-assigned output buffers from mode 1 (including 1024B reused for 128-frame calls). */
    ob[0].data = env->reused_ptr[0]; ob[0].data_byte_size = env->reused_bytes[0];
    ob[1].data = env->reused_ptr[1]; ob[1].data_byte_size = env->reused_bytes[1];
  } else if (mode == 3) {
    ob[1].data = small_b; ob[1].data_byte_size = sizeof(small_b);
  }
  struct adsp_au_buffer_list ol = {2u, ob};
  int32_t rc = ADSP_AU_OK;
  if (mode == 1) {
    struct adsp_au_render_event ev; memset(&ev, 0, sizeof(ev));
    ev.event_sample_time = base_ts; ev.event_type = ADSP_AU_EV_MIDI; ev.length = 3u;
    ev.midi_data[0] = 0x90u; ev.midi_data[1] = 60u; ev.midi_data[2] = 100u;
    rc = adsp_auv3_render_c(ad, base_ts, nf, &ev, NULL, &ol);
    if (rc == ADSP_AU_OK) {
      env->reused_ptr[0] = ob[0].data; env->reused_bytes[0] = ob[0].data_byte_size;
      env->reused_ptr[1] = ob[1].data; env->reused_bytes[1] = ob[1].data_byte_size;
    }
  } else if (mode == 2) {
    struct adsp_au_render_event ch[301]; memset(ch, 0, sizeof(ch));
    for (uint32_t i = 0u; i < 300u; i++) {
      ch[i].next = &ch[i + 1u]; ch[i].event_sample_time = base_ts;
      ch[i].event_type = ADSP_AU_EV_PARAM; ch[i].param_address = 128u; ch[i].param_value = 0.3f;
    }
    ch[300].event_sample_time = base_ts; ch[300].event_type = ADSP_AU_EV_MIDI;
    ch[300].length = 3u; ch[300].midi_data[0] = 0x80u; ch[300].midi_data[1] = 60u;
    rc = adsp_auv3_render_c(ad, base_ts, nf, &ch[0], NULL, &ol);
  } else if (mode == 4 || mode == 5) {
    int gap = 0;
    if (adsp_gate_try_enter(&ad->active_ctx->gate, &gap) != ADSP_GATE_ADMITTED) return -99;
    rc = (mode == 4) ? adsp_auv3_render_c_locked(ad, ad->active_ctx, base_ts, nf, NULL, NULL, &ol)
                     : adsp_auv3_render_ctx_c(ad, ad->active_ctx, base_ts, nf, NULL, 1, NULL, &ol);
    adsp_gate_exit(&ad->active_ctx->gate);
  } else {
    rc = adsp_auv3_render_c(ad, base_ts, nf, NULL, NULL, &ol);
  }
  if (out_info) { out_info[0] = (ob[0].data != NULL) ? 1u : 0u; out_info[1] = (ob[1].data != NULL) ? 1u : 0u; out_info[2] = ob[0].data_byte_size; }
  return rc;
}

/* ---- WASAPI mock COM vtable harness ---- */
struct mock_wc { struct adsp_wasapi_audio_client base; uint32_t buf_fr, pad; int started, fail_start; };
struct mock_wr { struct adsp_wasapi_render_client base; float buf[2048]; uint32_t last_wr; int fail_rel; };
struct mock_wp { struct adsp_wasapi_capture_client base; float pkt[1024]; uint32_t pkt_fr, pkt_fl; int has_pkt, null_raw; };
struct mock_wasapi_env { struct mock_wc rctl, cctl, bad_rctl; struct mock_wr ren; struct mock_wp cap; struct adsp_wasapi_shim sh; };

static int32_t m_gbs(struct adsp_wasapi_audio_client *s, uint32_t *o) { *o = ((struct mock_wc *)s)->buf_fr; return ADSP_WASAPI_S_OK; }
static int32_t m_gpd(struct adsp_wasapi_audio_client *s, uint32_t *o) { *o = ((struct mock_wc *)s)->pad; return ADSP_WASAPI_S_OK; }
static int32_t m_st(struct adsp_wasapi_audio_client *s) { struct mock_wc *c = (struct mock_wc *)s; if (c->fail_start) return ADSP_WASAPI_E_FAIL; c->started = 1; return ADSP_WASAPI_S_OK; }
static int32_t m_sp(struct adsp_wasapi_audio_client *s) { ((struct mock_wc *)s)->started = 0; return ADSP_WASAPI_S_OK; }
static int32_t m_rs(struct adsp_wasapi_audio_client *s) { (void)s; return ADSP_WASAPI_S_OK; }
static int32_t m_rg(struct adsp_wasapi_render_client *s, uint32_t n, uint8_t **o) { if (n > 1024u) return ADSP_WASAPI_E_FAIL; *o = (uint8_t *)((struct mock_wr *)s)->buf; return ADSP_WASAPI_S_OK; }
static int32_t m_rr(struct adsp_wasapi_render_client *s, uint32_t n, uint32_t fl) { (void)fl; struct mock_wr *r = (struct mock_wr *)s; if (r->fail_rel) return ADSP_WASAPI_E_FAIL; r->last_wr = n; return ADSP_WASAPI_S_OK; }
static int32_t m_cn(struct adsp_wasapi_capture_client *s, uint32_t *o) { struct mock_wp *c = (struct mock_wp *)s; *o = c->has_pkt ? c->pkt_fr : 0u; return ADSP_WASAPI_S_OK; }
static int32_t m_cg(struct adsp_wasapi_capture_client *s, uint8_t **o, uint32_t *nf, uint32_t *fl, uint64_t *d, uint64_t *q) {
  struct mock_wp *c = (struct mock_wp *)s; if (!c->has_pkt) return ADSP_WASAPI_E_FAIL;
  *o = c->null_raw ? NULL : (uint8_t *)c->pkt; *nf = c->pkt_fr; *fl = c->pkt_fl; if (d) *d = 0u; if (q) *q = 0u; return ADSP_WASAPI_S_OK;
}
static int32_t m_cr(struct adsp_wasapi_capture_client *s, uint32_t nf) { (void)nf; struct mock_wp *c = (struct mock_wp *)s; if (c->has_pkt > 0) c->has_pkt--; return ADSP_WASAPI_S_OK; }

void *ps_wasapi_new(void) {
  static const struct adsp_wasapi_audio_client_vtbl cv = {m_gbs, m_gpd, m_st, m_sp, m_rs};
  static const struct adsp_wasapi_audio_client_vtbl bcv = {m_gbs, NULL, m_st, m_sp, m_rs};
  static const struct adsp_wasapi_render_client_vtbl rv = {m_rg, m_rr};
  static const struct adsp_wasapi_capture_client_vtbl pv = {m_cn, m_cg, m_cr};
  struct mock_wasapi_env *e = (struct mock_wasapi_env *)calloc(1, sizeof(*e));
  if (!e) return NULL;
  e->rctl = (struct mock_wc){{&cv}, 300u, 44u, 0, 0}; e->cctl = (struct mock_wc){{&cv}, 300u, 0u, 0, 0};
  e->bad_rctl = (struct mock_wc){{&bcv}, 300u, 0u, 0, 0};
  e->ren.base.lpVtbl = &rv; e->cap.base.lpVtbl = &pv;
  return e;
}
int32_t ps_wasapi_init(void *ve, int32_t use_bad, int32_t with_cap, uint32_t share, uint32_t has_val) {
  struct mock_wasapi_env *e = (struct mock_wasapi_env *)ve;
  struct adsp_kernel_vtable vt = ADSP_KERNEL_VTABLE(adsp_w1_biquad8);
  return adsp_wasapi_init(&e->sh, &vt, use_bad ? &e->bad_rctl.base : &e->rctl.base, &e->ren.base,
                          with_cap ? &e->cctl.base : NULL, with_cap ? &e->cap.base : NULL,
                          share, has_val, 500000000ull) ? 1 : 0;
}
int32_t ps_wasapi_start(void *ve, uint32_t sr) { return adsp_wasapi_start(&((struct mock_wasapi_env *)ve)->sh, sr) ? 1 : 0; }
int32_t ps_wasapi_pump(void *ve) { return adsp_wasapi_pump_once(&((struct mock_wasapi_env *)ve)->sh); }
int32_t ps_wasapi_stop(void *ve) { return adsp_wasapi_stop(&((struct mock_wasapi_env *)ve)->sh); }
void ps_wasapi_destroy(void *ve) { adsp_wasapi_destroy(&((struct mock_wasapi_env *)ve)->sh); }
void ps_wasapi_set(void *ve, int32_t fld, int32_t val) {
  struct mock_wasapi_env *e = (struct mock_wasapi_env *)ve;
  switch (fld) {
    case 0: e->rctl.fail_start = val; break; case 1: e->rctl.pad = (uint32_t)val; break;
    case 2: e->ren.fail_rel = val; break; case 3: e->cap.pkt_fr = (uint32_t)val; break;
    case 4: e->cap.pkt_fl = (uint32_t)val; break; case 5: e->cap.has_pkt = val; break;
    case 6: e->cap.null_raw = val; break;
    case 7: for (int i = 0; i < 512; i++) e->cap.pkt[i] = (i < 2) ? 1.0f : 0.0f; break;
  }
}
void ps_wasapi_get(void *ve, uint64_t *out9, float *out_f3) {
  struct mock_wasapi_env *e = (struct mock_wasapi_env *)ve;
  out9[0] = (uint64_t)e->cctl.started; out9[1] = (e->sh.active_ctx != NULL) ? 1u : 0u;
  out9[2] = e->ren.last_wr;
  out9[3] = e->sh.active_ctx ? e->sh.active_ctx->last_clean_frames : 0u;
  out9[4] = e->sh.active_ctx ? e->sh.active_ctx->last_discontinuity_frames : 0u;
  out9[5] = e->sh.stats.ts_discontinuities; out9[6] = e->sh.stats.gap_frames_marked;
  out9[7] = e->sh.stats.frames_rendered;
  out9[8] = e->sh.active_ctx ? e->sh.active_ctx->channels_in : 0u;
  out_f3[0] = e->ren.buf[0];
  uint32_t vci = e->sh.active_ctx ? e->sh.active_ctx->channels_in : 0u;
  out_f3[1] = (e->sh.active_ctx && vci > 0u) ? e->sh.active_ctx->in_chunk_buf[vci - 1u] : -1.0f;
  out_f3[2] = (e->sh.active_ctx && vci > 0u) ? e->sh.active_ctx->in_chunk_buf[2u * vci - 1u] : -1.0f;
}
