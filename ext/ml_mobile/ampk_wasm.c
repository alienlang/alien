/* AMPK freestanding WebAssembly host runtime and two-stage async open protocol (Sections 7.5, 7.6, 7.9).
 * Cold (-Os), zero allocator/libc, fixed __heap_base initial extent, single memory.grow instruction. */
#include "ampk_rt_internal.h"
#if defined(__wasm__)
#include "ampk_meta_tail.h"

_Static_assert(sizeof(ampk_open_opts) == 56u && offsetof(ampk_open_opts, force_tier) == 44u &&
               offsetof(ampk_open_opts, metal_profile_policy) == 48u, "ampk_open_opts wasm32 ABI mismatch");

#define AMPK_WASM_CTL_BYTES 16384u
#define AMPK_WASM_MAX_PAGES 65535ull /* 4 GiB - 64 KiB: prevents 32-bit pointer wraparound */
#define W_ERR(e, c, m) ampk_set_err((e), AMPK_ERR_##c, (m))

extern unsigned char __heap_base;
static _Alignas(64) uint8_t g_wasm_stage[AMPK_WASM_STAGE_BYTES], g_wasm_ctl[AMPK_WASM_CTL_BYTES];

/* Weak freestanding memory intrinsics used when linking without libc or harness_wasm.c. */
__attribute__((weak)) void *memcpy(void *d, const void *s, size_t n) {
    uint8_t *dp = d; const uint8_t *sp = s; for (size_t i = 0u; i < n; i++) dp[i] = sp[i]; return d;
}
__attribute__((weak)) void *memmove(void *d, const void *s, size_t n) {
    uint8_t *dp = d; const uint8_t *sp = s;
    if ((uintptr_t)dp < (uintptr_t)sp) for (size_t i = 0u; i < n; i++) dp[i] = sp[i];
    else for (size_t i = n; i > 0u; i--) dp[i - 1u] = sp[i - 1u];
    return d;
}
__attribute__((weak)) void *memset(void *d, int v, size_t n) {
    uint8_t *dp = d; for (size_t i = 0u; i < n; i++) dp[i] = (uint8_t)v; return d;
}
__attribute__((weak)) int memcmp(const void *a, const void *b, size_t n) {
    const uint8_t *x = a, *y = b;
    for (size_t i = 0u; i < n; i++) if (x[i] != y[i]) return x[i] < y[i] ? -1 : 1;
    return 0;
}

typedef struct { uint32_t stage; uint64_t offset, length, cursor, dst_off; } wasm_req_state;
typedef struct {
    int active, failed, struct_validated;
    uint32_t gen, req_count, struct_count, struct_done, max_input;
    uint64_t file_size, budget_b, ceiling;
    const ampk_tier *tier;
    ampk_prefix_info pi;
    ampk_layout lay;
    wasm_req_state reqs[AMPK_WASM_MAX_READS];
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
    int ok = m && ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) == AMPK_KIND_VISION &&
             m->wasm_ingress_ptr && m->wasm_ingress_cap > 0u;
    if (out_cap) *out_cap = ok ? m->wasm_ingress_cap : 0u;
    return ok ? m->wasm_ingress_ptr : NULL;
}

/* Single open-path memory.grow instruction across the entire module (Sections 7.5, 7.9). */
__attribute__((noinline))
static int wasm_ensure_slab_bytes(uint64_t need_bytes) {
    uint64_t ip = wasm_initial_pages();
    if (ip >= AMPK_WASM_MAX_PAGES || need_bytes > (AMPK_WASM_MAX_PAGES - ip) * 65536ull) return 0;
    uint64_t tp = ip + ((need_bytes + 65535ull) >> 16), cp = (uint64_t)__builtin_wasm_memory_size(0);
    return tp <= cp || __builtin_wasm_memory_grow(0, (size_t)(tp - cp)) != (size_t)-1;
}

static int ptr_below_slab(const void *ptr, size_t n) {
    if (!ptr) return 1;
    uint64_t a = (uint64_t)(uintptr_t)ptr, base = ampk_wasm_initial_extent();
    return a < base && (uint64_t)n <= base - a;
}
static int spans_overlap(const void *a, size_t na, const void *b, size_t nb) {
    if (!a || !b || !na || !nb) return 0;
    uint64_t sa = (uint64_t)(uintptr_t)a, sb = (uint64_t)(uintptr_t)b;
    return sa < sb + (uint64_t)nb && sb < sa + (uint64_t)na;
}
static int check_metal_policy(const ampk_open_opts *o, ampk_err *e) {
    return (o && o->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY)
               ? W_ERR(e, ARG, "unknown metal_profile_policy") : AMPK_OK;
}
static inline int wasm_read_once(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n, size_t *got) {
    return r->read_at ? r->read_at(r->ctx, off, dst, n, got) : r->read_seq(r->ctx, dst, n, got);
}
static int wasm_read_exact(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t want) {
    for (size_t done = 0u, got = 0u; done < want; done += got) {
        got = 0u;
        if (wasm_read_once(r, off + done, dst + done, want - done, &got) != 0 || !got || got > want - done) return 0;
    }
    return 1;
}
static int wasm_reader_prefix(const ampk_reader *r, const ampk_open_opts *o, const void *out_p, uint8_t *dst,
                              uint64_t *out_fsize, int chk_min, const char *arg_msg, const char *sz_msg, ampk_err *e) {
    int rc = check_metal_policy(o, e);
    if (rc != AMPK_OK) return rc;
    if (!r || !r->size || (!r->read_at && !r->read_seq) || !out_p) return W_ERR(e, ARG, arg_msg);
    if (r->size(r->ctx, out_fsize) != 0 || (chk_min && *out_fsize < AMPK_PREFIX_BYTES)) return W_ERR(e, FORMAT, sz_msg);
    return wasm_read_exact(r, 0u, dst, AMPK_PREFIX_BYTES) ? AMPK_OK : W_ERR(e, FORMAT, "short prefix read");
}
static int wasm_validate_prefix_opts(const uint8_t *prefix, uint64_t fsize, const ampk_open_opts *o,
                                     ampk_prefix_info *pi, const ampk_tier **out_tier, ampk_err *e) {
    if (fsize < AMPK_PREFIX_BYTES || fsize >= AMPK_FILE_LIMIT_WASM32) return W_ERR(e, FORMAT, "invalid wasm32 package size");
    int rc = check_metal_policy(o, e);
    if (rc != AMPK_OK) return rc;
    const ampk_tier *t = NULL;
    if (o) {
        if (o->weights != AMPK_WEIGHTS_COPY) return W_ERR(e, UNSUPPORTED, "WebAssembly supports copy weights mode only");
        if (o->backend > AMPK_BACKEND_METAL_REQUIRED) return W_ERR(e, ARG, "unknown backend enum");
        if (o->backend == AMPK_BACKEND_METAL_REQUIRED) return W_ERR(e, UNSUPPORTED, "Metal backend unavailable on WebAssembly");
        if (o->force_tier && (!(t = ampk_find_tier(o->force_tier)) || !ampk_tier_supported(t, ampk_cpu_detect())))
            return W_ERR(e, UNSUPPORTED, "requested CPU tier unsupported in this wasm module");
    }
    if (out_tier) *out_tier = t ? t : ampk_select_tier(ampk_cpu_detect());
    ampk_diag diag;
    return ampk_validate_prefix(prefix, fsize, 0, pi, &diag) == AMPK_OK ? AMPK_OK : W_ERR(e, FORMAT, "prefix validation failed");
}
static int compute_wasm_budget(const ampk_prefix_info *pi, const ampk_open_opts *o,
                               ampk_layout *lay, ampk_budget_info *binfo, uint64_t *out_b, ampk_err *e) {
    ampk_open_opts eff = o ? *o : (ampk_open_opts){0};
    eff.threads = 1u; eff.weights = AMPK_WEIGHTS_COPY;
    ampk_budget_info bi;
    int rc = ampk_compute_layout(pi, &eff, (sizeof(ampk_model) + 63u) & ~(uint64_t)63u, 0u, lay, &bi, e);
    if (rc != AMPK_OK) return rc;
    uint64_t init_b = ampk_wasm_initial_extent(), max_b = AMPK_WASM_MAX_PAGES * 65536ull;
    if (init_b >= max_b || lay->slab_size > max_b - init_b)
        return W_ERR(e, MEMORY, "model exceeds 4 GiB WebAssembly linear memory limit");
    uint64_t total_b = init_b + lay->slab_size;
    if (out_b) *out_b = total_b;
    if (binfo) {
        uint64_t margin = (total_b / 20u < AMPK_MARGIN_FLOOR) ? AMPK_MARGIN_FLOOR : (total_b / 20u);
        if (o && o->margin_bytes > margin) margin = o->margin_bytes;
        bi.total_bytes = bi.owned_bytes = bi.cgroup_bytes = total_b;
        bi.measured_bytes = bi.mapped_weights_bytes = 0u;
        bi.margin_bytes = margin; bi.slab_bytes = lay->slab_size;
        bi.wasm_initial_extent = init_b; bi.wasm_retained_bytes = ampk_wasm_retained_bytes();
        *binfo = bi;
    }
    return AMPK_OK;
}

int ampk_wasm_budget_prefix(const uint8_t *prefix, uint32_t prefix_len, uint64_t file_size,
                            const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e) {
    int rc = check_metal_policy(o, e);
    if (rc != AMPK_OK) return rc;
    if (!prefix || prefix_len != AMPK_PREFIX_BYTES || !out) return W_ERR(e, ARG, "invalid prefix or output buffer");
    ampk_prefix_info pi; ampk_layout lay;
    if ((rc = wasm_validate_prefix_opts(prefix, file_size, o, &pi, NULL, e)) != AMPK_OK) return rc;
    return compute_wasm_budget(&pi, o, &lay, out, NULL, e);
}
int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e) {
    uint8_t prefix[AMPK_PREFIX_BYTES]; uint64_t fsize = 0u;
    int rc = wasm_reader_prefix(r, o, out, prefix, &fsize, 0, "invalid arguments to ampk_budget",
                                "unable to query package size", e);
    return rc != AMPK_OK ? rc : ampk_wasm_budget_prefix(prefix, AMPK_PREFIX_BYTES, fsize, o, out, e);
}

static int add_span_to(wasm_pending_open *p, ampk_wasm_reads *out, uint64_t *cur, uint32_t stage,
                       uint64_t end, uint64_t dst_base, ampk_err *e) {
    if (end <= *cur) return AMPK_OK;
    uint64_t off = *cur, len = end - off;
    for (uint64_t pos = 0u; pos < len;) {
        if (p->req_count >= AMPK_WASM_MAX_READS) return W_ERR(e, FORMAT, "package exceeds 128 wasm read requests");
        uint64_t chunk = (len - pos > AMPK_WASM_MAX_REQ_BYTES) ? AMPK_WASM_MAX_REQ_BYTES : (len - pos);
        uint32_t id = p->req_count++;
        uint64_t dst = (stage == AMPK_WASM_STAGE_STRUCT || stage == AMPK_WASM_STAGE_WEIGHTS) ? (dst_base + pos) : 0u;
        p->reqs[id] = (wasm_req_state){stage, off + pos, chunk, 0u, dst};
        out->reqs[id] = (ampk_wasm_read_req){id, stage, off + pos, chunk};
        if (stage == AMPK_WASM_STAGE_STRUCT) p->struct_count++;
        pos += chunk;
    }
    *cur = end; return AMPK_OK;
}
static int build_read_plan(wasm_pending_open *p, ampk_wasm_reads *out, ampk_err *e) {
    AMPK_MEMSET(out, 0, sizeof(*out));
    p->req_count = p->struct_count = p->struct_done = 0u;
    uint64_t cur = AMPK_PREFIX_BYTES, meta_end = p->pi.sec[0].offset + p->pi.sec[0].size;
    int rc = add_span_to(p, out, &cur, AMPK_WASM_STAGE_STRUCT, meta_end,
                         p->lay.r1_off + p->lay.meta_off + AMPK_META_PREFIX_BYTES, e);
    for (uint32_t s = 1u; rc == AMPK_OK && s < p->pi.count; s++) {
        uint64_t soff = p->pi.sec[s].offset, ssz = p->pi.sec[s].size, dst = 0u;
        uint32_t k = p->pi.sec[s].kind, stage = AMPK_WASM_STAGE_STRUCT;
        if (k == AMPK_SEC_TENSORS) dst = p->lay.r1_off + p->lay.tensors_off;
        else if (k == AMPK_SEC_PLAN) dst = p->lay.r1_off + p->lay.plan_off;
        else if (k == AMPK_SEC_MEMPLAN) dst = p->lay.r1_off + p->lay.memplan_off;
        else if (k == AMPK_SEC_TOKENIZER) dst = p->lay.r1_off + p->lay.tok_off;
        else if (k == AMPK_SEC_WEIGHTS) { dst = p->lay.r5_off; stage = AMPK_WASM_STAGE_WEIGHTS; }
        else stage = AMPK_WASM_STAGE_OPTIONAL;
        rc = add_span_to(p, out, &cur, AMPK_WASM_STAGE_GAP, soff, 0u, e);
        if (rc == AMPK_OK) rc = add_span_to(p, out, &cur, stage, soff + ssz, dst, e);
    }
    if (rc == AMPK_OK) rc = add_span_to(p, out, &cur, AMPK_WASM_STAGE_GAP, p->file_size, 0u, e);
    if (rc == AMPK_OK) { out->count = p->req_count; out->structural_count = p->struct_count; }
    return rc;
}

int ampk_wasm_open_begin(const uint8_t *prefix, uint32_t prefix_len, uint64_t file_size,
                         const ampk_open_opts *o, ampk_wasm_reads *out_reads,
                         uint32_t *out_generation, ampk_err *e) {
    if (g_open_model || g_pending.active) return W_ERR(e, ARG, "another model is open or an open is pending");
    if (!prefix || prefix_len != AMPK_PREFIX_BYTES || !out_reads || !out_generation)
        return W_ERR(e, ARG, "invalid arguments to ampk_wasm_open_begin");
    if (!ptr_below_slab(out_reads, sizeof(*out_reads)) || !ptr_below_slab(out_generation, sizeof(*out_generation)) ||
        !ptr_below_slab(e, sizeof(*e)) ||
        spans_overlap(out_reads, sizeof(*out_reads), out_generation, sizeof(*out_generation)))
        return W_ERR(e, ARG, "output buffers overlap runtime slab or each other");
    if (!o || o->memory_ceiling == 0u) return W_ERR(e, ARG, "WebAssembly open requires a non-zero memory_ceiling");
    int rc = check_metal_policy(o, e);
    if (rc != AMPK_OK) return rc;
    if (file_size < AMPK_PREFIX_BYTES || file_size >= AMPK_FILE_LIMIT_WASM32)
        return W_ERR(e, FORMAT, "invalid wasm32 package size");
    uint8_t pcopy[AMPK_PREFIX_BYTES]; AMPK_MEMCPY(pcopy, prefix, AMPK_PREFIX_BYTES);
    const ampk_tier *tier = NULL; ampk_prefix_info pi; ampk_layout lay; uint64_t budget_b = 0u;
    if ((rc = wasm_validate_prefix_opts(pcopy, file_size, o, &pi, &tier, e)) != AMPK_OK) return rc;
    if (pi.idx[AMPK_SEC_WEIGHTS] < 0) return W_ERR(e, FORMAT, "missing WEIGHTS section");
    if ((rc = compute_wasm_budget(&pi, o, &lay, NULL, &budget_b, e)) != AMPK_OK) return rc;
    uint64_t cur_bytes = ampk_wasm_retained_bytes();
    if ((cur_bytes > budget_b ? cur_bytes : budget_b) > o->memory_ceiling)
        return W_ERR(e, MEMORY, "max(retained memory, B) exceeds host memory ceiling");
    static wasm_pending_open tmp_pending; static ampk_wasm_reads tmp_reads;
    AMPK_MEMSET(&tmp_pending, 0, sizeof(tmp_pending));
    tmp_pending.pi = pi; tmp_pending.lay = lay; tmp_pending.file_size = file_size;
    tmp_pending.budget_b = budget_b; tmp_pending.ceiling = o->memory_ceiling;
    tmp_pending.tier = tier; tmp_pending.max_input = o->max_input ? o->max_input : 2048u;
    if ((rc = build_read_plan(&tmp_pending, &tmp_reads, e)) != AMPK_OK) return rc;
    uint64_t struct_bytes = lay.r1_off + lay.r1_size;
    if (!wasm_ensure_slab_bytes(struct_bytes)) return W_ERR(e, MEMORY, "WebAssembly memory.grow failed in structure stage");
    g_pending = tmp_pending;
    uint8_t *slab = wasm_slab_base(), *r1 = slab + lay.r1_off;
    AMPK_MEMSET(slab, 0, (size_t)struct_bytes);
    AMPK_MEMCPY(r1 + lay.meta_off, pcopy + AMPK_META_OFFSET, AMPK_META_PREFIX_BYTES);
    ampk_model *m = (ampk_model *)(void *)slab;
    m->pi = pi; m->pi.meta = r1 + lay.meta_off; m->lay = lay;
    m->slab_base = slab; m->slab_size = lay.slab_size;
    m->r0_bounce = slab + ((sizeof(ampk_model) + 63u) & ~(uint64_t)63u);
    m->meta_sec = r1 + lay.meta_off; m->tensors_sec = r1 + lay.tensors_off;
    m->plan_sec = r1 + lay.plan_off; m->memplan_sec = r1 + lay.memplan_off;
    m->eff_ctx = lay.eff_ctx; m->eff_threads = 1u; m->weights_mode = AMPK_WEIGHTS_COPY;
    m->owned_bytes = m->budget_b = m->budget_b_cg = budget_b;
    m->tier = tier; m->wasm_max_input = g_pending.max_input;
    if (++g_generation == 0u) g_generation = 1u;
    g_pending.gen = g_generation; g_pending.active = 1;
    *out_reads = tmp_reads; *out_generation = g_generation;
    return AMPK_OK;
}

static int complete_structure_stage(ampk_err *e) {
    uint8_t *slab = wasm_slab_base(); ampk_model *m = (ampk_model *)(void *)slab;
    uint8_t *r1 = slab + m->lay.r1_off; uint64_t meta_end = m->pi.sec[0].offset + m->pi.sec[0].size;
    int rc;
    if (meta_end > AMPK_PREFIX_BYTES &&
        (rc = ampk_validate_meta_tail(r1 + m->lay.meta_off + AMPK_META_PREFIX_BYTES,
                                      meta_end - AMPK_PREFIX_BYTES, ampk_meta32(&m->pi, AMPK_M_VOCAB),
                                      ampk_meta32(&m->pi, AMPK_M_MODEL_KIND), e)) != AMPK_OK) return rc;
    if ((rc = ampk_validate_loaded_sections(m, r1, meta_end, e)) != AMPK_OK) return rc;
    if (ampk_wasm_retained_bytes() > g_pending.ceiling || g_pending.budget_b > g_pending.ceiling)
        return W_ERR(e, MEMORY, "linear memory exceeded ceiling before bulk stage");
    if (!wasm_ensure_slab_bytes(m->lay.slab_size)) return W_ERR(e, MEMORY, "WebAssembly memory.grow failed in bulk stage");
    slab = wasm_slab_base(); m = (ampk_model *)(void *)slab;
    m->r2_static = slab + m->lay.r2_off;
    m->r3_kv = m->lay.r3_size ? (slab + m->lay.r3_off) : NULL;
    m->r4_scratch = slab + m->lay.r4_off;
    if (m->lay.wasm_ingress_size > 0u) {
        m->wasm_ingress_ptr = m->r4_scratch + m->lay.wasm_ingress_off;
        m->wasm_ingress_cap = (uint32_t)m->lay.wasm_ingress_size;
    }
    if (m->lay.r5_off > m->lay.r2_off) AMPK_MEMSET(m->r2_static, 0, (size_t)(m->lay.r5_off - m->lay.r2_off));
    return ampk_init_roles(m, e);
}
static int wasm_pending_ok(uint32_t gen, ampk_err *e) {
    return (g_pending.active && !g_pending.failed && gen == g_pending.gen)
               ? AMPK_OK : W_ERR(e, ARG, "stale or inactive wasm open generation");
}
static int wasm_fail_pending(ampk_err *e, int rc, const char *msg) {
    g_pending.failed = 1; g_pending.active = 0; return ampk_set_err(e, rc, msg);
}

int ampk_wasm_open_write(uint32_t generation, uint32_t request, uint32_t offset, uint32_t len, ampk_err *e) {
    int rc = wasm_pending_ok(generation, e);
    if (rc != AMPK_OK) return rc;
    if (request >= g_pending.req_count) return W_ERR(e, ARG, "wasm read request id out of range");
    wasm_req_state *rq = &g_pending.reqs[request];
    if (rq->stage == AMPK_WASM_STAGE_WEIGHTS && !g_pending.struct_validated)
        return W_ERR(e, ARG, "WEIGHTS write before structural validation");
    if (!len || len > AMPK_WASM_STAGE_BYTES || (uint64_t)offset != rq->cursor || (uint64_t)len > rq->length - rq->cursor)
        return W_ERR(e, ARG, "invalid wasm write offset or length");
    if (rq->stage == AMPK_WASM_STAGE_GAP) {
        for (uint32_t i = 0u; i < len; i++)
            if (g_wasm_stage[i] != 0u) return wasm_fail_pending(e, AMPK_ERR_FORMAT, "non-zero byte in package gap");
    } else if (rq->stage == AMPK_WASM_STAGE_STRUCT || rq->stage == AMPK_WASM_STAGE_WEIGHTS) {
        uint64_t lim = (rq->stage == AMPK_WASM_STAGE_STRUCT)
                           ? (g_pending.lay.r1_off + g_pending.lay.r1_size) : g_pending.lay.slab_size;
        if (rq->dst_off > lim || (uint64_t)offset > lim - rq->dst_off || (uint64_t)len > lim - rq->dst_off - offset)
            return wasm_fail_pending(e, AMPK_ERR_FORMAT, "wasm write destination out of slab bounds");
        AMPK_MEMCPY(wasm_slab_base() + rq->dst_off + offset, g_wasm_stage, len);
    }
    rq->cursor += len;
    if (rq->stage == AMPK_WASM_STAGE_STRUCT && rq->cursor == rq->length &&
        ++g_pending.struct_done == g_pending.struct_count) {
        if ((rc = complete_structure_stage(e)) != AMPK_OK) { g_pending.failed = 1; g_pending.active = 0; return rc; }
        g_pending.struct_validated = 1;
    }
    return AMPK_OK;
}
int ampk_wasm_open_finish(uint32_t generation, uint64_t final_length, ampk_model **out, ampk_err *e) {
    int rc = wasm_pending_ok(generation, e);
    if (rc != AMPK_OK) return rc;
    if (!out) return W_ERR(e, ARG, "stale or inactive wasm open generation");
    if (!ptr_below_slab(out, sizeof(*out))) return W_ERR(e, ARG, "out pointer overlaps runtime slab");
    *out = NULL;
    if (!g_pending.struct_validated) return wasm_fail_pending(e, AMPK_ERR_FORMAT, "structural stage incomplete");
    if (final_length != g_pending.file_size)
        return wasm_fail_pending(e, AMPK_ERR_FORMAT, "final length does not match header file size");
    for (uint32_t i = 0u; i < g_pending.req_count; i++)
        if (g_pending.reqs[i].cursor != g_pending.reqs[i].length)
            return wasm_fail_pending(e, AMPK_ERR_FORMAT, "incomplete wasm read request");
    uint8_t *slab = wasm_slab_base(); ampk_model *m = (ampk_model *)(void *)slab;
    m->weights_base = slab + m->lay.r5_off; m->weights_size = m->lay.r5_size;
    m->state = AMPK_STATE_EMPTY; m->enc_state = AMPK_ENC_NONE; m->committed_pos = 0u;
    g_pending.active = 0; g_open_model = m; *out = m;
    return AMPK_OK;
}
void ampk_wasm_open_abort(uint32_t gen) { if (g_pending.active && gen == g_pending.gen) { g_pending.active = 0; g_pending.failed = 1; } }
void ampk_close(ampk_model *m) { if (m && m == g_open_model) g_open_model = NULL; }

int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    if (out) *out = NULL;
    uint8_t *stage = ampk_wasm_stage(); uint64_t fsize = 0u, total = AMPK_PREFIX_BYTES;
    int rc = wasm_reader_prefix(r, o, out, stage, &fsize, 1, "invalid reader", "invalid package size", e);
    if (rc != AMPK_OK) return rc;
    static ampk_wasm_reads reads; uint32_t gen = 0u;
    if ((rc = ampk_wasm_open_begin(stage, AMPK_PREFIX_BYTES, fsize, o, &reads, &gen, e)) != AMPK_OK) return rc;
    for (uint32_t i = 0u; i < reads.count; i++) {
        const ampk_wasm_read_req *rq = &reads.reqs[i];
        for (uint64_t pos = 0u; pos < rq->length;) {
            uint64_t rem = rq->length - pos;
            size_t want = (rem > AMPK_WASM_STAGE_BYTES) ? AMPK_WASM_STAGE_BYTES : (size_t)rem;
            if (!wasm_read_exact(r, rq->offset + pos, stage, want)) { rc = W_ERR(e, FORMAT, "short read during wasm open"); goto fail; }
            if ((rc = ampk_wasm_open_write(gen, rq->id, (uint32_t)pos, (uint32_t)want, e)) != AMPK_OK) goto fail;
            pos += want; total += want;
        }
    }
    uint8_t extra_b = 0u; size_t extra_n = 0u;
    if (wasm_read_once(r, total, &extra_b, 1u, &extra_n) != 0) { rc = W_ERR(e, FORMAT, "EOF probe failed"); goto fail; }
    uint64_t final_len = total + (uint64_t)extra_n;
    if (r->read_at) {
        uint64_t sz2 = 0u;
        if (r->size(r->ctx, &sz2) != 0) { rc = W_ERR(e, FORMAT, "final size query failed"); goto fail; }
        if (sz2 != fsize) final_len = sz2;
    }
    return ampk_wasm_open_finish(gen, final_len, out, e);
fail:
    ampk_wasm_open_abort(gen); return rc;
}

static int wasm_open_unsup(const ampk_open_opts *o, ampk_err *e) {
    int rc = check_metal_policy(o, e);
    return rc != AMPK_OK ? rc : W_ERR(e, UNSUPPORTED, "use ampk_wasi_open_fd or ampk_wasm_open_begin on WebAssembly");
}
int ampk_open_fd(int fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e) { (void)fd; (void)out; return wasm_open_unsup(o, e); }
int ampk_open_path(const char *path, const ampk_open_opts *o, ampk_model **out, ampk_err *e) { (void)path; (void)out; return wasm_open_unsup(o, e); }
#else
typedef int ampk_wasm_absent;
#endif
