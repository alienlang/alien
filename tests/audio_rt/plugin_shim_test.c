/* tests/audio_rt/plugin_shim_test.c -- irreducible C-ABI caller stub for the Pure-Alien Phase 3 Track A3 harness
 * tests/audio_rt/plugin_shim_driver.aln: dlopen + indirect CLAP entry/factory/plugin/extension vtable calls,
 * RT-path event-list thunks, kernel vtables (incl. fault-injecting ring_push_n), private layout offsets, and the
 * pthread paused load-before-enter race. Events, buffers, streams, descriptors, and COM mocks live in Alien. */
#define _POSIX_C_SOURCE 200809L

#include <dlfcn.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stddef.h>
#include <stdlib.h>

#include "adsp_abi.h"
#include "native/adsp_gate.h"
#include "clap/adsp_clap_adapter.h"
#include "apple/adsp_auv3.h"
#include "windows/adsp_wasapi.h"

ADSP_DECLARE_KERNEL(adsp_w1_biquad8);
ADSP_DECLARE_KERNEL(adsp_w3_synth64);

/* LP64 CLAP / adsp_abi layouts hard-coded by plugin_shim_driver.aln when it builds structs in foreign memory. */
_Static_assert(sizeof(void *) == 8 && sizeof(clap_event_note_t) == 40 && sizeof(clap_event_param_value_t) == 56 &&
                   sizeof(clap_process_t) == 64 && offsetof(clap_process_t, in_events) == 48 &&
                   sizeof(clap_audio_buffer_t) == 32 && offsetof(clap_audio_buffer_t, constant_mask) == 24 &&
                   sizeof(clap_input_events_t) == 24 && sizeof(clap_istream_t) == 16 && sizeof(clap_ostream_t) == 16 &&
                   sizeof(clap_plugin_descriptor_t) == 88 && offsetof(clap_plugin_descriptor_t, id) == 16 &&
                   sizeof(struct adsp_plugin_desc) == 56 && offsetof(struct adsp_plugin_desc, state_version) == 48 &&
                   sizeof(struct adsp_param_desc) == 40 && sizeof(struct adsp_note_map) == 28 &&
                   sizeof(struct adsp_au_buffer) == 16 && sizeof(struct adsp_au_buffer_list) == 16 &&
                   sizeof(struct adsp_au_render_event) == 40 && offsetof(struct adsp_au_render_event, param_value) == 32 &&
                   offsetof(struct adsp_au_render_event, midi_data) == 36,
               "plugin_shim_driver.aln foreign-memory layout mismatch");

struct ps_clap_so { void *dl; const clap_plugin_entry_t *entry; const clap_plugin_factory_t *fac; clap_host_t host; };

void *ps_clap_open(const char *so_path, uint32_t *out_count) {
  struct ps_clap_so *h = (struct ps_clap_so *)calloc(1, sizeof(*h));
  if (!h || !(h->dl = dlopen(so_path, RTLD_NOW | RTLD_LOCAL))) { free(h); return NULL; }
  h->entry = (const clap_plugin_entry_t *)dlsym(h->dl, "clap_entry");
  if (!h->entry || !clap_version_is_compatible(h->entry->clap_version) || !h->entry->init(so_path)) { dlclose(h->dl); free(h); return NULL; }
  if (!(h->fac = (const clap_plugin_factory_t *)h->entry->get_factory(CLAP_PLUGIN_FACTORY_ID))) {
    h->entry->deinit(); dlclose(h->dl); free(h); return NULL;
  }
  h->host.clap_version = (clap_version_t){1u, 2u, 0u}; h->host.name = "adsp-test-host";
  *out_count = h->fac->get_plugin_count(h->fac);
  return h;
}
void ps_clap_close(void *vh) {
  struct ps_clap_so *h = (struct ps_clap_so *)vh;
  if (h) { h->entry->deinit(); dlclose(h->dl); free(h); }
}
const char *ps_clap_desc_id(void *vh, uint32_t idx) {
  struct ps_clap_so *h = (struct ps_clap_so *)vh;
  const clap_plugin_descriptor_t *d = h->fac->get_plugin_descriptor(h->fac, idx);
  return d ? d->id : "";
}
const clap_plugin_t *ps_clap_create(void *vh, const char *id) {
  struct ps_clap_so *h = (struct ps_clap_so *)vh;
  return h->fac->create_plugin(h->fac, &h->host, id);
}

int32_t ps_clap_init(const clap_plugin_t *p) { return p->init(p) ? 1 : 0; }
int32_t ps_clap_activate(const clap_plugin_t *p, double sr, uint32_t mn, uint32_t mx) { return p->activate(p, sr, mn, mx) ? 1 : 0; }
void ps_clap_deactivate(const clap_plugin_t *p) { p->deactivate(p); }
void ps_clap_reset(const clap_plugin_t *p) { p->reset(p); }
void ps_clap_destroy(const clap_plugin_t *p) { p->destroy(p); }
int32_t ps_clap_process(const clap_plugin_t *p, const clap_process_t *pr) { return (int32_t)p->process(p, pr); }

static const clap_plugin_params_t *ps_pm(const clap_plugin_t *p) { return (const clap_plugin_params_t *)p->get_extension(p, CLAP_EXT_PARAMS); }
uint32_t ps_clap_param_count(const clap_plugin_t *p) { return ps_pm(p) ? ps_pm(p)->count(p) : 0u; }
int64_t ps_clap_param_id(const clap_plugin_t *p, uint32_t slot) {
  clap_param_info_t pi;
  return (ps_pm(p) && ps_pm(p)->get_info(p, slot, &pi)) ? (int64_t)pi.id : -1;
}
int32_t ps_clap_param_get(const clap_plugin_t *p, uint32_t pid, double *v) { return (ps_pm(p) && ps_pm(p)->get_value(p, pid, v)) ? 1 : 0; }
int32_t ps_clap_param_t2v(const clap_plugin_t *p, uint32_t pid, const char *t, double *v) { return (ps_pm(p) && ps_pm(p)->text_to_value(p, pid, t, v)) ? 1 : 0; }
void ps_clap_flush(const clap_plugin_t *p, const clap_input_events_t *in) { if (ps_pm(p)) ps_pm(p)->flush(p, in, NULL); }
int32_t ps_clap_state_io(const clap_plugin_t *p, const void *stream, int32_t is_load) {
  const clap_plugin_state_t *st = (const clap_plugin_state_t *)p->get_extension(p, CLAP_EXT_STATE);
  if (!st) return -1;
  return (is_load ? st->load(p, (const clap_istream_t *)stream) : st->save(p, (const clap_ostream_t *)stream)) ? 1 : 0;
}

/* RT-path input-event list over an Alien-built `{items, count}` context (no Alien callback inside process()). */
struct ps_ev_list { const clap_event_header_t *const *items; uint32_t count; };
static uint32_t ps_ev_size(const clap_input_events_t *l) { return ((const struct ps_ev_list *)l->ctx)->count; }
static const clap_event_header_t *ps_ev_get(const clap_input_events_t *l, uint32_t i) {
  const struct ps_ev_list *tl = (const struct ps_ev_list *)l->ctx;
  return (i < tl->count) ? tl->items[i] : NULL;
}
void ps_ev_bind(clap_input_events_t *in) { in->size = ps_ev_size; in->get = ps_ev_get; }

/* Kernel vtables: 0 = W1 biquad8, 1 = W3 synth64, 2 = W3 synth64 with fault-injecting ring_push_n. */
static _Atomic int g_fail_rp = 0;
static int32_t w3_fault_rp(void *s, const struct adsp_event *e, uint32_t n) {
  return atomic_load_explicit(&g_fail_rp, memory_order_acquire) ? ADSP_ERR_FULL : adsp_w3_synth64_ring_push_n(s, e, n);
}
void ps_set_fail_rp(int32_t on) { atomic_store(&g_fail_rp, on); }
const struct adsp_kernel_vtable *ps_vt(int32_t k) {
  static struct adsp_kernel_vtable vts[3];
  static const struct adsp_kernel_vtable w1 = ADSP_KERNEL_VTABLE(adsp_w1_biquad8), w3 = ADSP_KERNEL_VTABLE(adsp_w3_synth64);
  vts[0] = w1; vts[1] = w3; vts[2] = w3; vts[2].ring_push_n = w3_fault_rp;
  return (k >= 0 && k < 3) ? &vts[k] : NULL;
}

/* AUv3 static-inline lifecycle thunks over an Alien-allocated adapter bound to the W3 synth64 vtable. */
int32_t ps_auv3_init(struct adsp_auv3_adapter *ad, const struct adsp_plugin_desc *d) { return adsp_auv3_adapter_init(ad, ps_vt(1), d, 500000000ull); }
int32_t ps_auv3_alloc(struct adsp_auv3_adapter *ad, uint32_t sr, uint32_t hm) { return adsp_auv3_adapter_allocate(ad, sr, hm); }
void ps_auv3_dealloc(struct adsp_auv3_adapter *ad) { adsp_auv3_adapter_deallocate(ad); }
void ps_auv3_destroy(struct adsp_auv3_adapter *ad) { adsp_auv3_adapter_destroy(ad); }
/* Mode 4 (`render_c_locked`) or 5 (`render_ctx_c`, suffix_overflow=1) inside one admitted gate span. */
int32_t ps_auv3_locked(struct adsp_auv3_adapter *ad, int32_t mode, int64_t ts, uint32_t nf, struct adsp_au_buffer_list *ol) {
  struct adsp_auv3_active_ctx *ctx = ad->active_ctx;
  int gap = 0;
  if (!ctx || adsp_gate_try_enter(&ctx->gate, &gap) != ADSP_GATE_ADMITTED) return -99;
  int32_t rc = (mode == 4) ? adsp_auv3_render_c_locked(ad, ctx, ts, nf, NULL, NULL, ol)
                           : adsp_auv3_render_ctx_c(ad, ctx, ts, nf, NULL, 1, NULL, ol);
  adsp_gate_exit(&ctx->gate);
  return rc;
}

/* Private AUv3 / WASAPI struct sizes and field offsets read by the Alien harness. */
uint64_t ps_off(int32_t k) {
  static const uint64_t t[] = {
    sizeof(struct adsp_auv3_adapter), offsetof(struct adsp_auv3_adapter, active_ctx), offsetof(struct adsp_auv3_active_ctx, voices),
    sizeof(struct adsp_wasapi_shim), offsetof(struct adsp_wasapi_shim, active_ctx),
    offsetof(struct adsp_wasapi_shim, stats) + offsetof(struct adsp_shim_stats, ts_discontinuities),
    offsetof(struct adsp_wasapi_shim, stats) + offsetof(struct adsp_shim_stats, gap_frames_marked),
    offsetof(struct adsp_wasapi_shim, stats) + offsetof(struct adsp_shim_stats, frames_rendered),
    offsetof(struct adsp_wasapi_active_ctx, last_clean_frames), offsetof(struct adsp_wasapi_active_ctx, last_discontinuity_frames),
    offsetof(struct adsp_wasapi_active_ctx, channels_in), offsetof(struct adsp_wasapi_active_ctx, in_chunk_buf)
  };
  return (k >= 0 && (size_t)k < sizeof(t) / sizeof(t[0])) ? t[k] : 0u;
}

/* Paused load-before-enter race: audio pthread parks inside the load hook while main deactivates. */
struct ps_race { const clap_plugin_t *p; const clap_process_t *pr; _Atomic int hit, rel, done, st; };
static void ps_race_hook(void *u) {
  struct ps_race *r = (struct ps_race *)u;
  atomic_store_explicit(&r->hit, 1, memory_order_release);
  while (atomic_load_explicit(&r->rel, memory_order_acquire) == 0) __asm__ volatile("" ::: "memory");
}
static void *ps_race_thread(void *u) {
  struct ps_race *r = (struct ps_race *)u;
  atomic_store_explicit(&r->st, (int)r->p->process(r->p, r->pr), memory_order_release);
  atomic_store_explicit(&r->done, 1, memory_order_release);
  return NULL;
}
int32_t ps_clap_pause_race(const clap_plugin_t *p, const clap_process_t *pr) {
  struct ps_race r = {p, pr, 0, 0, 0, -1};
  pthread_t th;
  adsp_clap_set_load_hook(p, ps_race_hook, &r);
  if (pthread_create(&th, NULL, ps_race_thread, &r) != 0) { adsp_clap_set_load_hook(p, NULL, NULL); return -1; }
  while (atomic_load_explicit(&r.hit, memory_order_acquire) == 0 && atomic_load_explicit(&r.done, memory_order_acquire) == 0) {}
  int hit = atomic_load_explicit(&r.hit, memory_order_acquire);
  if (hit) p->deactivate(p);
  atomic_store_explicit(&r.rel, 1, memory_order_release);
  int jrc = pthread_join(th, NULL);
  adsp_clap_set_load_hook(p, NULL, NULL);
  return (hit && jrc == 0) ? atomic_load(&r.st) : -1;
}
