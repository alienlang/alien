/* Sanitized ABI for ffi/m14_qdecode_hardening_cabi_test.aln. Keep the static
 * runtime helpers, fenv, atomics and private struct layouts in their real TU. */
#define main m14_qd_hardening_daemon_main
#include "alien_ml_rt.c"
#undef main
#include <fenv.h>

/* One isolated state per process. Calls are synchronous, including pool joins. */
static RtState *st;
static char code[64], msg[256];
static uint64_t out;
#define RESULT &out, code, msg, sizeof(msg)
#define SLOT(h) rt_lookup_handle(st, (h))
#define DATA(h) SLOT(h)->host_ptr
_Static_assert(RT_QD_TIER_SCALAR == 0 && RT_QD_TIER_AVX2 == 1 && RT_QD_TIER_VNNI512 == 2,
               "tier ids in Alien driver");
int qh_init(unsigned seed) {
    st = calloc(1, sizeof(*st));
    if (!st) return 0;
    st->dir_fd = st->lock_fd = -1;
    st->handle_seed = seed & RT_HANDLE_GEN_MASK;
    return 1;
}
void qh_close(void) {
    rt_qd_scratch_free(st);
    rt_host_pool_drain(st);
    rt_pool_destroy(&st->pool);
    free(st); st = NULL;
}
int qh_traps(int enable) {
    int mask = FE_INVALID | FE_OVERFLOW | FE_DIVBYZERO;
    return enable ? feenableexcept(mask) : fedisableexcept(mask);
}
int qh_avx2(void) { return RT_QD_HAVE_AVX2; }
int qh_vnni(void) { return RT_QD_HAVE_VNNI512; }
int qh_quant(float *x, int64_t n, int bias, int8_t *q, float *d, int32_t *c, int tier) {
    return rt_qd_quant_row(x, n, bias, q, d, c, tier);
}
int qh_ref(int fmt, float *x, int64_t n, uint8_t *raw) {
    return rt_qd_quantize_row_ref(fmt, x, n, raw);
}
int qh_rne(uint32_t bits) {
    float x; memcpy(&x, &bits, sizeof(x)); return rt_qd_rne(x);
}
int64_t qh_panels(int64_t n) { return rt_qd_alloc_panels(n); }
int64_t qh_panel_bytes(int fmt) { return rt_qd_panel_block_bytes(fmt); }
int qh_nr(void) { return RT_QD_NR; }
int64_t qh_active(void) { return st->active_handles; }
void qh_reset(void) { code[0] = msg[0] = 0; out = 0; }
const char *qh_code(void) { return code; }
const char *qh_msg(void) { return msg; }
uint64_t qh_out(void) { return out; }
uint64_t qh_alloc(int dt, int64_t n, int plain) {
    uint64_t h = 0;
    int rc = plain ? rt_alloc_slot(st, dt, n, &h, msg, sizeof(msg))
                   : rt_alloc_slot_ex(st, dt, n, false, &h, msg, sizeof(msg));
    return rc < 0 ? 0 : h;
}
void qh_drop(uint64_t h) { rt_free_slot_idx(st, rt_handle_slot(h)); }
void *qh_data(uint64_t h) { RtSlot *s = SLOT(h); return s ? s->host_ptr : NULL; }
int64_t qh_len(uint64_t h) { return SLOT(h)->numel; }
int qh_type(uint64_t h) { return SLOT(h)->dtype; }
void qh_kv(uint64_t h, int blocks, int heads, int bs, int hd) {
    RtSlot *s = SLOT(h);
    s->is_kv_pool = true;
    s->kv_meta = (KvPoolMeta){.num_blocks=blocks, .n_kv_heads=heads, .block_size=bs, .head_dim=hd};
}
int qh_pack(int w, const char *f, uint64_t raw, int64_t n, int64_t k, int heads) {
    return rt_qd_op_pack(st, w, f, SLOT(raw), n, k, heads, RESULT);
}
int qh_quantize(const char *f, uint64_t src, int64_t n, int64_t k) {
    return rt_qd_op_quantize(st, f, SLOT(src), n, k, RESULT);
}
int qh_gemm(const char *f, uint64_t src, uint64_t w, uint64_t s, int m, int64_t n, int64_t k) {
    return rt_qd_qgemm(st, f, SLOT(src), SLOT(w), SLOT(s), m, n, k, RESULT);
}
int qh_gather(const char *f, uint64_t w, uint64_t s, uint64_t i, int64_t n, int64_t k) {
    return rt_qd_op_gather(st, f, SLOT(w), SLOT(s), SLOT(i), n, k, RESULT);
}
int qh_verify(uint64_t d, uint64_t m, uint64_t k, int n, int logits) {
    return rt_op_llama_verify_f32(st, SLOT(d), SLOT(m), SLOT(k), n, logits, RESULT);
}
int qh_spec(uint64_t d, uint64_t m, int k, int n) {
    return rt_op_llama_spec_run(st, SLOT(d), SLOT(m), k, n, RESULT);
}
double qh_probe(float *x, int n) {
    float v = 0, sum = 0; int64_t i = -1; bool bad = false;
    rt_qd_exact_f32_probe(x, n, &v, &i, &sum, &bad);
    return sum;
}

/* Native helpers whose types, compile-time guards or linkage require this TU. */
void *qh_png(uint8_t *rgb, unsigned w, unsigned h, size_t *n) {
    return rt_flx_png_encode(rgb, w, h, n);
}
void *qh_gif(uint8_t *rgb, unsigned f, unsigned w, unsigned h, unsigned delay, size_t *n) {
    return rt_vd_gif_encode(rgb, f, w, h, delay, n);
}
int qh_conf(const char *p, const char *k, char *v, size_t n) {
    return rt_llama3_conf_value(p, k, v, n);
}
int qh_sha(const char *p, char *hex) { return rt_sha256_file(p, hex); }
int qh_cached(const char *p, const char *q) { return rt_verify_cached_so(p, q); }
int qh_shm_create(const char *name, int mode) {
    return shm_open(name, O_RDWR | O_CREAT | O_EXCL, mode);
}
int qh_os(const char *name, int world, int bytes, int rank) {
    RtOsChan oc = {.W=world, .shm_bytes=bytes}; RtOsRec recs[2] = {0};
    snprintf(recs[0].shm_name, sizeof(recs[0].shm_name), "%s", name);
    return rt_os_open(&oc, RT_OS_T_HOST, recs, rank);
}
int qh_smp(int n, int cap, int add, int64_t *info) {
    RtCudaSamplingCtx c = {.n_grave=n, .cap_grave=cap};
    int rc = rt_smp_grave_reserve(&c, add);
    info[0] = c.cap_grave; info[1] = c.grave != NULL; info[2] = c.grave_uses != NULL;
    free(c.grave); free(c.grave_uses); return rc;
}
int qh_dcn(int n, int cap, int add, int64_t *info) {
    RtDcnProdCtx c = {.n_grave=n, .cap_grave=cap};
    int rc = rt_dcn_grave_reserve(info ? &c : NULL, add);
    if (info) { info[0] = c.cap_grave; info[1] = c.grave != NULL; }
    free(c.grave); return rc;
}
int qh_marks(unsigned n, unsigned cap, int64_t *info) {
    RtDistGraph dg = {.n_marks=n, .cap_marks=cap};
    int rc = rt_dg_null_marks(&dg);
    info[0] = dg.cap_marks; info[1] = dg.marks != NULL; info[2] = dg.coll_pg != NULL;
    info[3] = dg.n_marks; free(dg.marks); free(dg.coll_pg); return rc;
}
int qh_sites(int n, int cap) {
    RtCgPatch p = {.n_sites=n, .cap_sites=cap}; return rt_cgp_grow_sites(&p);
}
void *qh_node(int n, int cap) {
    RtCgPatch p = {.n_nodes=n, .cap_nodes=cap}; return rt_cgp_new_node(&p, NULL, 0);
}
RtState *qh_graph(void) { return calloc(1, sizeof(RtState)); }
int qh_pin(RtState *s, int id, int n, int cap, int pool, size_t bytes) {
    s->cgraphs[id].n_pinned_pool = n; s->cgraphs[id].cap_pinned_pool = cap;
    return rt_cgraph_pin(s, id, pool, bytes);
}
int qh_add_ref(RtState *s, int id, int n, int cap, int ref) {
    s->cgraphs[id].n_owned = n; s->cgraphs[id].cap_owned = cap;
    return rt_cgraph_add_ref(s, id, ref);
}
int qh_owned(RtState *s, int id) {
    s->cu.is_capturing = true; s->cu.capturing_gid = id; return rt_cgraph_reserve_owned(s);
}
int qh_log(RtState *s, int n, int cap, int slot, size_t bytes) {
    s->cg_alloc_log.active = true; s->cg_alloc_log.n = n; s->cg_alloc_log.cap = cap;
    rt_cg_alloc_log_note(s, slot, bytes); return s->cg_alloc_log.overflow;
}
int64_t qh_header(const char *name, int len, int dt, int dim, int bytes,
                  int rn, int sn, uint8_t *h, int cap) {
    RtStWriterRec r = {.name_len=len, .rank=1, .shape={dim}};
    struct { RtStWriteSlot s; char nm[4]; } p = {{dt, dim, bytes}, {0}};
    memcpy(p.nm, name, sizeof(p.nm));
    return st_as_writer_emit_header((const uint8_t *)&r, rn, (const uint8_t *)&p, sn, h, cap);
}
int qh_wav(uint8_t *wav, size_t n, const uint8_t **data, uint64_t *ns, int *fmt, unsigned *hz) {
    return rt_omni_parse_wav(wav, n, data, ns, fmt, hz);
}
int qh_dir(const char *p) { return open(p, O_RDONLY | O_DIRECTORY | O_CLOEXEC); }
int qh_kind(const char *p) {
    struct stat sb;
    if (lstat(p, &sb)) return -1;
    return S_ISLNK(sb.st_mode) ? 1 : S_ISREG(sb.st_mode) ? 2 : 0;
}
int qh_delta(int fd, const char *leaf, int d, int elem, uint8_t *buf, size_t cap) {
    RtEtbeDeltaSlot s = {.pref.dirfd=fd, .D=d, .elem_bytes=elem, .pinned_buf=buf, .pinned_cap=cap};
    snprintf(s.pref.leaf, sizeof(s.pref.leaf), "%s", leaf);
    return rt_etbe_write_slot(&s, msg, 128);
}

/* Mapped file ownership transfers to rt_qd_pack_mapped_fd, not to the raw worker. */
int qh_open(const char *p) { return open(p, O_RDWR | O_CREAT | O_TRUNC, 0600); }
void *qh_map(int fd, size_t n) {
    void *p = mmap(NULL, n, PROT_READ, MAP_PRIVATE, fd, 0);
    return p == MAP_FAILED ? NULL : p;
}
int qh_file(const char *f, const char *p, int n, int k, uint64_t sc) {
    return rt_qd_op_pack_file(st, f, p, 0, n, k, 0, SLOT(sc), RESULT);
}
int qh_mapped(int fd, void *mm, int len, int fmt, int n, int nb, int np, uint64_t sc) {
    return rt_qd_pack_mapped_fd(st, fd, mm, len, 0, fmt, 0, len, n, nb, 0, np, np,
                                np * nb * rt_qd_panel_block_bytes(fmt), n, SLOT(sc), RESULT);
}
int qh_sigbus_init(void) { return rt_sigbus_init(); }
int qh_worker(void *mm, int fmt, int n, int nb, int np, uint8_t *w, uint16_t *s) {
    RtQdPackTask pt = {.f=fmt, .raw=mm, .n=n, .nb=nb, .np=np, .w=w, .s=s, .use_sigbus=true};
    atomic_init(&pt.bad, false); atomic_init(&pt.sigbus, false);
    rt_qd_pack_worker(&pt, 0, 1);
    return atomic_load_explicit(&pt.sigbus, memory_order_relaxed);
}

/* Marshal the driver's single-layer descriptor and independently sized scratch
 * arrays through the real private fast-worker structs and function pointer. */
RtQdLlamaSpec *qh_new_spec(void) { return calloc(1, sizeof(RtQdLlamaSpec)); }
void qh_fast(RtQdLlamaSpec *s, int64_t *dd, uint64_t *kv, int32_t *meta, int64_t *tokens,
             int threads, int steps, int64_t *info) {
    s->n_layers = dd[0]; s->d = dd[1]; s->ff = dd[2]; s->nh = dd[3]; s->nk = dd[4];
    s->hd = dd[5]; s->kw = s->nk * s->hd; s->v = dd[6]; s->n_pos = dd[7];
    s->width = dd[8]; s->bs = dd[9]; s->invd = 1.0f / s->d;
    uint32_t eps = dd[10], scale = dd[11]; memcpy(&s->eps, &eps, 4);
    s->emb_fp = DATA(dd[13]); s->final_norm_w = DATA(dd[14]); s->lm_mode = dd[12];
    s->lm_fp = DATA(dd[15]); s->cos_tab = DATA(dd[17]); s->sin_tab = DATA(dd[18]);
    s->min_num_blocks = SLOT(kv[0])->kv_meta.num_blocks;
    RtQdLlamaLayer *l = &s->layers[0];
    l->norm1_w = DATA(dd[19]); l->norm2_w = DATA(dd[28]);
    l->fq = l->fo = l->fg = l->fd = RT_QD_Q8_0;
    l->qw_q = DATA(dd[20]); l->sc_q = DATA(dd[21]); l->qw_k = DATA(dd[22]); l->sc_k = DATA(dd[23]);
    l->qw_v = DATA(dd[24]); l->sc_v = DATA(dd[25]); l->qw_o = DATA(dd[26]); l->sc_o = DATA(dd[27]);
    l->qw_g = DATA(dd[29]); l->sc_g = DATA(dd[30]); l->qw_u = DATA(dd[31]); l->sc_u = DATA(dd[32]);
    l->qw_d = DATA(dd[33]); l->sc_d = DATA(dd[34]);
    l->k_pool = DATA(kv[0]); l->v_pool = DATA(kv[1]); memcpy(&l->attn_scale, &scale, 4);
    RtQdFastCtx ctx = {
        .sp=s, .tier=rt_qd_tier(), .meta=meta, .meta_width=s->width, .n_steps=steps, .out_toks=tokens,
        .nb_d=1, .nb_ff=1, .pq=1, .pk=1, .qkv_tot=3, .ff_pairs=1, .kv_stride=s->bs * s->hd,
        .sctx={.v=s->v, .n_pos=s->n_pos, .width=s->width, .meta_width=s->width, .bs=s->bs,
               .min_blocks=s->min_num_blocks},
        .b={.x=(float[32]){0}, .h=(float[32]){0}, .r=(float[32]){0}, .q=(float[32]){0},
            .att=(float[32]){0}, .k=(float[32]){0}, .v=(float[32]){0}, .mlp=(float[32]){0},
            .logits=(float[18]){0}, .kv_undo=(float[64]){0},
            .qa_d=(int8_t[32]){0}, .da_d=(float[4]){0}, .corr_d=(int32_t[4]){0},
            .qa_ff=(int8_t[32]){0}, .da_ff=(float[4]){0}, .corr_ff=(int32_t[4]){0}}
    };
    rt_pool_init(&st->pool);
    rt_pool_run(&st->pool, threads, rt_qd_llama_fast_worker, &ctx);
    info[0] = ctx.out_status; info[1] = ctx.out_count;
}

/* Accessors for the private plan ABI. No serialized offsets in the driver. */
RtPlanOp *qh_ops(int n) { return calloc(n, sizeof(RtPlanOp)); }
void qh_op(RtPlanOp *ops, int i, int kind, const char *sub) {
    static const RtPlanOpKind kinds[] = {POP_COPY_STRIDED, POP_FILL, POP_EW_BINARY, POP_GATHER,
        POP_REDUCE_AXIS, POP_EW_UNARY, POP_QGEMM, POP_CONCAT2, POP_CAST, POP_PAGED_ATTN_APPEND,
        POP_GEMM, POP_EW_TERNARY};
    ops[i].kind = kinds[kind];
    snprintf(ops[i].sub_op, sizeof(ops[i].sub_op), "%s", sub);
}
void qh_ref_at(RtPlanOp *ops, int i, int j, int kind, int id, uint64_t h) {
    ops[i].refs[j] = (RtPlanRef){kind, id, h};
}
void qh_dtype(RtPlanOp *ops, int i, int dt, int v) {
    ops[i].dtype = dt; ops[i].scalar.val.i32 = v;
}
void qh_dim(RtPlanOp *ops, int i, int j, int v) { ops[i].dims[j] = v; }
void qh_stride(RtPlanOp *ops, int i, int j, int n, int in, int out_st) {
    ops[i].shape[j] = n; ops[i].in_st[j] = in; ops[i].out_st[j] = out_st;
}
void qh_param(RtPlanOp *ops, int i, double v) { ops[i].fparams[0] = v; }
int qh_match(RtPlanOp *ops, int n, int inputs, int *regs, int bs, int meta, uint64_t *kv,
             RtQdLlamaSpec *s) {
    RtCompiledPlan p = {.n_inputs=inputs, .n_outputs=2, .n_ops=n, .ops=ops, .out_regs=regs};
    return rt_qd_match_llama_plan(st, &p, bs, meta, kv, 2, s);
}
