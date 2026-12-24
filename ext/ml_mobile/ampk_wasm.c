/* AMPK freestanding Wasm runtime and two-stage async open protocol (Sections 7.5, 7.6, 7.9). Cold (-Os). */
#include "ampk_rt_internal.h"
#if defined(__wasm__)
#include "ampk_meta_tail.h"

_Static_assert(sizeof(ampk_open_opts) == 56u && offsetof(ampk_open_opts, force_tier) == 44u &&
               offsetof(ampk_open_opts, metal_profile_policy) == 48u, "ampk_open_opts wasm32 ABI mismatch");
#define AMPK_WASM_CTL_BYTES 16384u
#define AMPK_WASM_MAX_PAGES 65535ull /* 4 GiB - 64 KiB: no 32-bit pointer wrap */
static __attribute__((noinline)) int w_err(ampk_err *e, int c, const char *m) { return ampk_set_err(e, c, m); }
#define W_ERR(e, c, m) w_err((e), AMPK_ERR_##c, (m))
#define W_WEAK __attribute__((weak))

extern unsigned char __heap_base;
static _Alignas(64) uint8_t g_wasm_stage[AMPK_WASM_STAGE_BYTES], g_wasm_ctl[AMPK_WASM_CTL_BYTES];
W_WEAK void *memcpy(void *d, const void *s, size_t n) { uint8_t *dp = d; const uint8_t *sp = s; for (size_t i = 0u; i < n; i++) dp[i] = sp[i]; return d; }
W_WEAK void *memmove(void *d, const void *s, size_t n) {
    uint8_t *dp = d; const uint8_t *sp = s;
    if ((uintptr_t)dp < (uintptr_t)sp) for (size_t i = 0u; i < n; i++) dp[i] = sp[i];
    else for (size_t i = n; i > 0u; i--) dp[i - 1u] = sp[i - 1u];
    return d;
}
W_WEAK void *memset(void *d, int v, size_t n) { uint8_t *dp = d; for (size_t i = 0u; i < n; i++) dp[i] = (uint8_t)v; return d; }
W_WEAK int memcmp(const void *a, const void *b, size_t n) { const uint8_t *x = a, *y = b; for (size_t i = 0u; i < n; i++) if (x[i] != y[i]) return x[i] < y[i] ? -1 : 1; return 0; }

_Static_assert(sizeof(ampk_section)==32 && offsetof(ampk_section,kind)==0 && offsetof(ampk_section,offset)==8 &&
    offsetof(ampk_section,size)==16 && AMPK_WASM_MAX_READS==128 && AMPK_WASM_MAX_REQ_BYTES==67108864 &&
    sizeof(ampk_wasm_read_req)==24 && offsetof(ampk_wasm_read_req,id)==0 && offsetof(ampk_wasm_read_req,stage)==4 &&
    offsetof(ampk_wasm_read_req,offset)==8 && offsetof(ampk_wasm_read_req,length)==16 && AMPK_WASM_STAGE_STRUCT==1 &&
    AMPK_WASM_STAGE_GAP==2 && AMPK_WASM_STAGE_OPTIONAL==3 && AMPK_WASM_STAGE_WEIGHTS==4 && AMPK_PREFIX_BYTES==1152 &&
    AMPK_META_PREFIX_BYTES==512 && AMPK_SLOTS==16 && offsetof(ampk_wasm_reads,count)==0 &&
    offsetof(ampk_wasm_reads,structural_count)==4 && offsetof(ampk_wasm_reads,reqs)==8 && AMPK_WASM_MAX_PAGES*65536ull==4294901760ull, "ampk_open_reads ABI");
AMPK_INTERNAL int64_t ampk_open_reads(const uint8_t *sec_base, int64_t sec_len, const uint8_t *lay_base,
    int64_t lay_len, uint8_t *out_base, int64_t out_len, uint8_t *dst_base, int64_t dst_len);
typedef struct {
    uint32_t gen, struct_done;
    uint64_t file_size, slab_bytes, ceiling, struct_bytes;
    ampk_wasm_reads reads;
    uint64_t dst[AMPK_WASM_MAX_READS], cursor[AMPK_WASM_MAX_READS];
} wasm_pending_open;

static uint32_t g_generation = 0u;
static ampk_model *g_open_model = NULL;
static wasm_pending_open g_pending;

static inline uint64_t wasm_initial_pages(void) { return ((uint64_t)(uintptr_t)&__heap_base + 65535ull) >> 16; }
uint64_t ampk_wasm_initial_extent(void) { return wasm_initial_pages() * 65536ull; }
uint64_t ampk_wasm_retained_bytes(void) { return (uint64_t)__builtin_wasm_memory_size(0) * 65536ull; }
uint8_t *ampk_wasm_stage(void) { return g_wasm_stage; }
uint8_t *ampk_wasm_ctl_buf(uint32_t *out_cap) { if (out_cap) *out_cap = AMPK_WASM_CTL_BYTES; return g_wasm_ctl; }
int ampk_wasm_is_open_model(const ampk_model *m) { return m != NULL && m == g_open_model; }
static uint8_t *wasm_slab_base(void) { return (uint8_t *)(uintptr_t)ampk_wasm_initial_extent(); }
uint8_t *ampk_wasm_image_ingress(uint32_t *out_cap) {
    ampk_model *m = g_open_model;
    int ok = m && ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_VISION && m->wasm_ingress_ptr && m->wasm_ingress_cap > 0u;
    if (out_cap) *out_cap = ok ? m->wasm_ingress_cap : 0u;
    return ok ? m->wasm_ingress_ptr : NULL;
}
/* The module's only open-path memory.grow (Sections 7.5, 7.9). */
__attribute__((noinline)) static int wasm_ensure_slab_bytes(uint64_t need_bytes) {
    uint64_t ip = wasm_initial_pages();
    if (ip >= AMPK_WASM_MAX_PAGES || need_bytes > (AMPK_WASM_MAX_PAGES - ip) * 65536ull) return 0;
    uint64_t tp = ip + ((need_bytes + 65535ull) >> 16), cp = (uint64_t)__builtin_wasm_memory_size(0);
    return tp <= cp || __builtin_wasm_memory_grow(0, (size_t)(tp - cp)) != (size_t)-1;
}
static int ptr_below_slab(const void *ptr, size_t n) {
    uint64_t a = (uint64_t)(uintptr_t)ptr, base = ampk_wasm_initial_extent(); return !ptr || (a < base && (uint64_t)n <= base - a);
}
static int check_metal_policy(const ampk_open_opts *o, ampk_err *e) {
    return (o && o->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY) ? W_ERR(e, ARG, "unknown metal_profile_policy") : AMPK_OK;
}
static int wasm_reader_prefix(const ampk_reader *r, const ampk_open_opts *o, const void *out_p, uint8_t *dst,
                              uint64_t *out_fsize, int chk_min, const char *arg_msg, const char *sz_msg, ampk_err *e) {
    int rc; if ((rc = check_metal_policy(o, e)) != AMPK_OK) return rc;
    if (!r || !r->size || (!r->read_at && !r->read_seq) || !out_p) return W_ERR(e, ARG, arg_msg);
    if (r->size(r->ctx, out_fsize) != 0 || (chk_min && *out_fsize < AMPK_PREFIX_BYTES)) return W_ERR(e, FORMAT, sz_msg);
    return ampk_read_exact(r, 0u, dst, AMPK_PREFIX_BYTES) ? AMPK_OK : W_ERR(e, FORMAT, "short prefix read");
}
static int wasm_validate_prefix_opts(const uint8_t *prefix, uint64_t fsize, const ampk_open_opts *o, ampk_prefix_info *pi, const ampk_tier **out_tier, ampk_err *e) {
    int rc; if ((rc = check_metal_policy(o, e)) != AMPK_OK) return rc;
    if (fsize < AMPK_PREFIX_BYTES || fsize >= AMPK_FILE_LIMIT_WASM32) return W_ERR(e, FORMAT, "invalid wasm32 package size");
    const ampk_tier *t = NULL; ampk_diag diag;
    if (o) {
        if (o->weights != AMPK_WEIGHTS_COPY) return W_ERR(e, UNSUPPORTED, "WebAssembly supports copy weights mode only");
        if (o->backend > AMPK_BACKEND_METAL_REQUIRED) return W_ERR(e, ARG, "unknown backend enum");
        if (o->backend == AMPK_BACKEND_METAL_REQUIRED) return W_ERR(e, UNSUPPORTED, "Metal backend unavailable on WebAssembly");
        if (o->force_tier && (!(t = ampk_find_tier(o->force_tier)) || !ampk_tier_supported(t, ampk_cpu_detect())))
            return W_ERR(e, UNSUPPORTED, "requested CPU tier unsupported in this wasm module");
    }
    if (out_tier) *out_tier = t ? t : ampk_select_tier(ampk_cpu_detect());
    return ampk_validate_prefix(prefix, fsize, 0, pi, &diag) == AMPK_OK ? AMPK_OK : W_ERR(e, FORMAT, "prefix validation failed");
}
#define WASM_MODEL_BYTES ((sizeof(ampk_model) + 63u) & ~(uint64_t)63u)
int ampk_wasm_budget_prefix(const uint8_t *prefix, uint32_t prefix_len, uint64_t file_size, const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e) {
    int rc; ampk_prefix_info pi; ampk_layout lay;
    if ((rc = check_metal_policy(o, e)) != AMPK_OK) return rc;
    if (!prefix || prefix_len != AMPK_PREFIX_BYTES || !out) return W_ERR(e, ARG, "invalid prefix or output buffer");
    rc = wasm_validate_prefix_opts(prefix, file_size, o, &pi, NULL, e);
    return rc ? rc : ampk_compute_layout(&pi, o, WASM_MODEL_BYTES, ampk_wasm_retained_bytes(), &lay, out, e);
}
int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e) {
    uint8_t prefix[AMPK_PREFIX_BYTES]; uint64_t fsize = 0u;
    int rc = wasm_reader_prefix(r, o, out, prefix, &fsize, 0, "invalid arguments to ampk_budget", "unable to query package size", e);
    return rc != AMPK_OK ? rc : ampk_wasm_budget_prefix(prefix, AMPK_PREFIX_BYTES, fsize, o, out, e);
}
int ampk_wasm_open_begin(const uint8_t *prefix, uint32_t prefix_len, uint64_t file_size, const ampk_open_opts *o,
                         ampk_wasm_reads *out_reads, uint32_t *out_generation, ampk_err *e) {
    if (g_open_model || g_pending.gen) return W_ERR(e, ARG, "another model is open or an open is pending");
    if (!prefix || prefix_len != AMPK_PREFIX_BYTES || !out_reads || !out_generation) return W_ERR(e, ARG, "invalid arguments to ampk_wasm_open_begin");
    uint64_t a = (uintptr_t)out_reads, bgen = (uintptr_t)out_generation;
    if (!ptr_below_slab(out_reads, sizeof(*out_reads)) || !ptr_below_slab(out_generation, sizeof(*out_generation)) ||
        !ptr_below_slab(e, sizeof(*e)) || (a < bgen + sizeof(*out_generation) && bgen < a + sizeof(*out_reads)))
        return W_ERR(e, ARG, "output buffers overlap runtime slab or each other");
    if (!o || !o->memory_ceiling) return W_ERR(e, ARG, "WebAssembly open requires a non-zero memory_ceiling");
    const ampk_tier *tier = NULL;
    ampk_prefix_info pi;
    ampk_layout lay;
    ampk_budget_info b;
    int rc = wasm_validate_prefix_opts(prefix, file_size, o, &pi, &tier, e);
    if (rc || (rc = ampk_compute_layout(&pi, o, WASM_MODEL_BYTES, ampk_wasm_retained_bytes(), &lay, &b, e))) return rc;
    if (b.wasm_retained_bytes > o->memory_ceiling || b.total_bytes > o->memory_ceiling)
        return W_ERR(e, MEMORY, "max(retained memory, B) exceeds host memory ceiling");
    uint8_t meta_copy[AMPK_META_PREFIX_BYTES]; AMPK_MEMCPY(meta_copy, prefix + AMPK_META_OFFSET, AMPK_META_PREFIX_BYTES);
    uint32_t max_input = o->max_input ? o->max_input : 2048u;
    g_pending = (wasm_pending_open){.file_size = file_size, .slab_bytes = lay.slab_size,
        .ceiling = o->memory_ceiling, .struct_bytes = lay.r1_off + lay.r1_size};
    if (!ampk_open_reads((const uint8_t *)pi.sec, pi.count * sizeof(ampk_section), (const uint8_t *)&lay, sizeof(lay),
        (uint8_t *)&g_pending.reads, sizeof(g_pending.reads), (uint8_t *)g_pending.dst, sizeof(g_pending.dst)))
        return W_ERR(e, FORMAT, "package exceeds 128 wasm read requests");
    if (!wasm_ensure_slab_bytes(g_pending.struct_bytes))
        return W_ERR(e, MEMORY, "WebAssembly memory.grow failed in structure stage");
    uint8_t *slab = wasm_slab_base(), *r1 = slab + lay.r1_off;
    AMPK_MEMSET(slab, 0, (size_t)g_pending.struct_bytes);
    AMPK_MEMCPY(r1 + lay.meta_off, meta_copy, AMPK_META_PREFIX_BYTES);
    ampk_model *m = (ampk_model *)(void *)slab;
    m->pi = pi; m->pi.meta = r1 + lay.meta_off; m->lay = lay; m->slab_base = slab; m->slab_size = lay.slab_size;
    m->r0_bounce = slab + WASM_MODEL_BYTES;
    m->meta_sec = r1 + lay.meta_off; m->tensors_sec = r1 + lay.tensors_off; m->plan_sec = r1 + lay.plan_off; m->memplan_sec = r1 + lay.memplan_off;
    m->eff_ctx = lay.eff_ctx; m->eff_threads = 1u; m->weights_mode = AMPK_WEIGHTS_COPY;
    m->owned_bytes = m->budget_b = m->budget_b_cg = b.total_bytes;
    m->tier = tier;
    m->wasm_max_input = max_input;
    if (++g_generation == 0u) g_generation = 1u;
    *out_reads = g_pending.reads;
    g_pending.gen = g_generation;
    *out_generation = g_generation;
    return AMPK_OK;
}
static int complete_structure_stage(ampk_err *e) {
    uint8_t *slab = wasm_slab_base(); ampk_model *m = (ampk_model *)(void *)slab;
    uint8_t *r1 = slab + m->lay.r1_off; uint64_t meta_end = m->pi.sec[0].offset + m->pi.sec[0].size; int rc;
    if (meta_end > AMPK_PREFIX_BYTES && (rc = ampk_validate_meta_tail(r1 + m->lay.meta_off + AMPK_META_PREFIX_BYTES,
        meta_end - AMPK_PREFIX_BYTES, ampk_meta32(&m->pi, AMPK_M_VOCAB), ampk_meta32(&m->pi, AMPK_M_MODEL_KIND), e)) != AMPK_OK) return rc;
    if ((rc = ampk_validate_loaded_sections(m, r1, meta_end, e)) != AMPK_OK) return rc;
    if (ampk_wasm_retained_bytes() > g_pending.ceiling || m->budget_b > g_pending.ceiling)
        return W_ERR(e, MEMORY, "linear memory exceeded ceiling before bulk stage");
    if (!wasm_ensure_slab_bytes(m->lay.slab_size)) return W_ERR(e, MEMORY, "WebAssembly memory.grow failed in bulk stage");
    slab = wasm_slab_base(); m = (ampk_model *)(void *)slab;
    m->r2_static = slab + m->lay.r2_off; m->r3_kv = m->lay.r3_size ? (slab + m->lay.r3_off) : NULL; m->r4_scratch = slab + m->lay.r4_off;
    if (m->lay.wasm_ingress_size > 0u) { m->wasm_ingress_ptr = m->r4_scratch + m->lay.wasm_ingress_off; m->wasm_ingress_cap = (uint32_t)m->lay.wasm_ingress_size; }
    if (m->lay.r5_off > m->lay.r2_off) AMPK_MEMSET(m->r2_static, 0, (size_t)(m->lay.r5_off - m->lay.r2_off));
    return ampk_init_roles(m, e);
}
static int wasm_fail_pending(ampk_err *e, uint32_t gen, const char *msg) {
    ampk_wasm_open_abort(gen);
    return W_ERR(e, FORMAT, msg);
}
int ampk_wasm_open_write(uint32_t generation, uint32_t request, uint32_t offset, uint32_t len, ampk_err *e) {
    if (!generation || generation != g_pending.gen) return W_ERR(e, ARG, "stale or inactive wasm open generation");
    if (request >= g_pending.reads.count) return W_ERR(e, ARG, "wasm read request id out of range");
    const ampk_wasm_read_req *rq = &g_pending.reads.reqs[request];
    uint64_t *cursor = &g_pending.cursor[request];
    if (rq->stage == AMPK_WASM_STAGE_WEIGHTS && g_pending.struct_done != g_pending.reads.structural_count)
        return W_ERR(e, ARG, "WEIGHTS write before structural validation");
    if (!len || len > AMPK_WASM_STAGE_BYTES || offset != *cursor || len > rq->length - *cursor)
        return W_ERR(e, ARG, "invalid wasm write offset or length");
    if (rq->stage == AMPK_WASM_STAGE_GAP) {
        for (uint32_t i = 0; i < len; i++)
            if (g_wasm_stage[i]) return wasm_fail_pending(e, generation, "non-zero byte in package gap");
    } else if (rq->stage == AMPK_WASM_STAGE_STRUCT || rq->stage == AMPK_WASM_STAGE_WEIGHTS) {
        uint64_t lim = rq->stage == AMPK_WASM_STAGE_STRUCT ? g_pending.struct_bytes : g_pending.slab_bytes;
        uint64_t dst = g_pending.dst[request];
        if (dst > lim || offset > lim - dst || len > lim - dst - offset)
            return wasm_fail_pending(e, generation, "wasm write destination out of slab bounds");
        AMPK_MEMCPY(wasm_slab_base() + dst + offset, g_wasm_stage, len);
    }
    *cursor += len;
    if (rq->stage == AMPK_WASM_STAGE_STRUCT && *cursor == rq->length &&
        ++g_pending.struct_done == g_pending.reads.structural_count) {
        int rc = complete_structure_stage(e);
        if (rc) g_pending.gen = 0;
        return rc;
    }
    return AMPK_OK;
}
int ampk_wasm_open_finish(uint32_t generation, uint64_t final_length, ampk_model **out, ampk_err *e) {
    if (!out || !generation || generation != g_pending.gen)
        return W_ERR(e, ARG, "stale or inactive wasm open generation");
    if (!ptr_below_slab(out, sizeof(*out))) return W_ERR(e, ARG, "out pointer overlaps runtime slab");
    *out = NULL;
    if (g_pending.struct_done != g_pending.reads.structural_count)
        return wasm_fail_pending(e, generation, "structural stage incomplete");
    if (final_length != g_pending.file_size)
        return wasm_fail_pending(e, generation, "final length does not match header file size");
    for (uint32_t i = 0u; i < g_pending.reads.count; i++)
        if (g_pending.cursor[i] != g_pending.reads.reqs[i].length)
            return wasm_fail_pending(e, generation, "incomplete wasm read request");
    uint8_t *slab = wasm_slab_base(); ampk_model *m = (ampk_model *)(void *)slab;
    m->weights_base = slab + m->lay.r5_off; m->weights_size = m->lay.r5_size;
    m->state = AMPK_STATE_EMPTY; m->enc_state = AMPK_ENC_NONE; m->committed_pos = 0u;
    g_pending.gen = 0;
    g_open_model = m;
    *out = m;
    return AMPK_OK;
}
void ampk_wasm_open_abort(uint32_t gen) { if (gen == g_pending.gen) g_pending.gen = 0; }
void ampk_close(ampk_model *m) { if (m && m == g_open_model) g_open_model = NULL; }
int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    if (out) *out = NULL;
    uint8_t *stage = ampk_wasm_stage(), extra_b = 0u; uint64_t fsize = 0u, total = AMPK_PREFIX_BYTES, sz2 = 0u;
    static ampk_wasm_reads reads; uint32_t gen = 0u; size_t extra_n = 0u;
    int rc = wasm_reader_prefix(r, o, out, stage, &fsize, 1, "invalid reader", "invalid package size", e);
    if (rc != AMPK_OK || (rc = ampk_wasm_open_begin(stage, AMPK_PREFIX_BYTES, fsize, o, &reads, &gen, e)) != AMPK_OK) return rc;
    for (uint32_t i = 0u; i < reads.count; i++) {
        const ampk_wasm_read_req *rq = &reads.reqs[i];
        for (uint64_t pos = 0u, want; pos < rq->length; pos += want, total += want) {
            want = (rq->length - pos > AMPK_WASM_STAGE_BYTES) ? AMPK_WASM_STAGE_BYTES : (rq->length - pos);
            if (!ampk_read_exact(r, rq->offset + pos, stage, (size_t)want))
                return wasm_fail_pending(e, gen, "short read during wasm open");
            if ((rc = ampk_wasm_open_write(gen, rq->id, (uint32_t)pos, (uint32_t)want, e)) != AMPK_OK) goto fail;
        }
    }
    if (ampk_read_once(r, total, &extra_b, 1, &extra_n)) return wasm_fail_pending(e, gen, "EOF probe failed");
    uint64_t final_len = total + (uint64_t)extra_n;
    if (r->read_at) { if (r->size(r->ctx, &sz2) != 0) { rc = W_ERR(e, FORMAT, "final size query failed"); goto fail; } if (sz2 != fsize) final_len = sz2; }
    return ampk_wasm_open_finish(gen, final_len, out, e);
fail: ampk_wasm_open_abort(gen); return rc;
}
static int wasm_open_unsup(const ampk_open_opts *o, ampk_err *e) {
    int rc = check_metal_policy(o, e); return rc != AMPK_OK ? rc : W_ERR(e, UNSUPPORTED, "use ampk_wasi_open_fd or ampk_wasm_open_begin on WebAssembly");
}
int ampk_open_fd(int fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e) { (void)fd; (void)out; return wasm_open_unsup(o, e); }
int ampk_open_path(const char *path, const ampk_open_opts *o, ampk_model **out, ampk_err *e) { (void)path; (void)out; return wasm_open_unsup(o, e); }
#else
typedef int ampk_wasm_absent;
#endif
