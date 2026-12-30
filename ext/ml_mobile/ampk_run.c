/* AMPK reader, kernel and FP environment bridge for the model state machines in runtime/ampk_run_s.als. */
#include "ampk_rt_internal.h"

uint64_t ampk_per_thread_scratch(const ampk_prefix_info *pi);
size_t ampk_plan_work_bytes(const ampk_prefix_info *pi);
/* ampk_sample_s.als: logits, mask, history, scratch and sampling, then the texts that its samp_fail finds by offset. */
size_t ampk_sample_core(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW, AMPK_RO, uint64_t philox_pos, int32_t *out_token, ampk_err *e, const char *texts);
static const char sample_texts[] = "invalid sampling arguments\0sampler scratch too small\0non-finite logit in sampler\0all tokens masked";
typedef struct { uint64_t v[4], total; uint32_t memsize; uint8_t mem[32]; } ampk_xxh64_state;
AMPK_INTERNAL int64_t ampk_xxh64_e11_init(AMPK_RW), ampk_xxh64_e11_update(AMPK_RW, AMPK_RW, AMPK_RO), ampk_xxh64_e11_final(AMPK_RO);
AMPK_INTERNAL int64_t ampk_open_layout(uint8_t *l_base, int64_t l_len, const uint8_t *s_base, int64_t s_len,
    const uint8_t *m_base, int64_t m_len, const uint8_t *o_base, int64_t o_len, uint8_t *b_base, int64_t b_len);
AMPK_INTERNAL int64_t ampk_open_programs(const uint8_t *p_base, int64_t p_len, uint8_t *idx_base, int64_t idx_len,
    int64_t kind);
AMPK_INTERNAL int64_t ampk_run_init(AMPK_RW, AMPK_RW),
    ampk_run_sizes(AMPK_RO, AMPK_RW, AMPK_RW, int64_t region0, int64_t stack, int64_t scratch, int64_t work),
    ampk_run_step(AMPK_RW, AMPK_RW, int64_t rc), ampk_run_hash(AMPK_RW, AMPK_RO, void *buf, int64_t rc),
    ampk_run_reset(AMPK_RW, int64_t keep), ampk_run_vad_reset(AMPK_RO), ampk_run_profile(AMPK_RO), ampk_run_kv(AMPK_RO, int64_t i, int64_t *args),
    ampk_whisper_admit(ampk_model *m, const int32_t *toks, int64_t n);
AMPK_INTERNAL const float *ampk_run_vocab(AMPK_RO, int32_t *out);
#define MODEL_FULL(m) (m), (int64_t)sizeof(*(m))
#define MODEL(m) (m), (m) ? (int64_t)sizeof(*(m)) : 0
/* Messages 1..31 are statuses of the leaves (1..6 of ampk_open_layout). The leading digit is the ampk_err code, or 0
 * for the code of the failed call. */
static const char run_text[] =
    "1invalid weights mode\0" "1eff_ctx must be >= 1\0" "1vision max_input exceeds 4096\0" "2layout overflow\0"
    "2budget overflow\0" "3model exceeds 4 GiB WebAssembly linear memory limit\0" "1null model\0"
    "4model lacks text STEP program\0" "1Whisper encoder state not valid\0" "1invalid prefill state or token count\0"
    "1token id out of vocab range\0" "1token violates Whisper prompt grammar\0" "0STEP execution failed\0"
    "1model not in READY state or null output\0" "1invalid decode state or context full\0" "1Whisper header incomplete\0"
    "1Whisper header incomplete or already at end of text\0" "1keep_pos out of range\0"
    "4model lacks Whisper AUDIO_ENCODE program\0" "1invalid PCM input or sample count\0"
    "5non-finite PCM sample in audio_encode\0" "8PCM_IN role unavailable\0" "0AUDIO_ENCODE execution failed\0"
    "4model lacks VAD_STEP program\0" "1null pcm_512 or out_prob\0" "5non-finite PCM sample in vad_step\0"
    "8VAD roles unavailable\0" "0VAD_STEP execution failed\0" "5non-finite VAD output or state\0"
    "4model is not a VAD model\0" "2missing required program\0" "1invalid Whisper history\0" "1invalid reader\0"
    "2invalid package size\0" "2short prefix read\0" "2prefix validation failed\0" "2short read during hash verification\0"
    "2trailing bytes past file size\0" "2XXH64 hash mismatch\0" "4Whisper runtime not linked\0" "4vision runtime not linked\0"
    "0Metal argmax command buffer failed\0" "0Metal argmax failed";
enum { RUN_NULL = 7, RUN_PROGRAM = 31, RUN_NO_SPEECH = 40, RUN_NO_VISION };
/* Finish an entry point: clear the roles a status names (bit 8 is Region 3), then report its message. */
AMPK_NOINLINE int run_end(ampk_model *m, ampk_err *e, int64_t status, int rc) {
    for (uint32_t r = 0, roles = (uint32_t)(status >> 8); roles; r++, roles >>= 1) {
        void *p = r ? m->role_ptr[r] : m->r3_kv; uint64_t n = r ? m->role_size[r] : m->lay.r3_size;
        if ((roles & 1u) && p && n) AMPK_MEMSET(p, 0, (size_t)n);
    }
    if (!(status & 255)) return AMPK_OK;
    const char *s = run_text; for (uint32_t k = status & 255; --k;) while (*s++) {}
    return ampk_set_err(e, *s == '0' ? rc : *s - '0', s + 1);
}
#define run_fail(e, k) run_end(NULL, (e), (k), 0)
AMPK_INTERNAL void ampk_xxh64_init(ampk_xxh64_state *s) { ampk_xxh64_e11_init(s, sizeof(*s)); }
AMPK_INTERNAL void ampk_xxh64_update(ampk_xxh64_state *s, const uint8_t *data, size_t len) { ampk_xxh64_e11_update(s, sizeof(s->v), (uint8_t *)s + sizeof(s->v), 44, data, (int64_t)len); }
AMPK_INTERNAL uint64_t ampk_xxh64_final(const ampk_xxh64_state *s) { return (uint64_t)ampk_xxh64_e11_final(s, sizeof(*s)); }
int ampk_read_exact(const ampk_reader *r, uint64_t off, uint8_t *dst, size_t n) {
    for (size_t done = 0u, got; done < n; done += got)
        if (ampk_read_once(r, off + done, dst + done, n - done, &got) || !got || got > n - done) return 0;
    return 1;
}
int ampk_verify_hash(const ampk_reader *r, ampk_err *e) {
    uint8_t buf[4096]; ampk_prefix_info pi; ampk_diag diag; ampk_xxh64_state st; int64_t s[6] = {0}, a, rc = 0; size_t extra = 0u;
    ampk_xxh64_init(&st);
    while ((a = ampk_run_hash(s, sizeof(s), r, r ? (int64_t)sizeof(*r) : 0, buf, rc))) switch (a) {
        case 1: rc = r->size(r->ctx, (uint64_t *)&s[1]); break;
        case 2: rc = ampk_read_exact(r, (uint64_t)s[0], buf, (size_t)s[3]); break;
        case 3: rc = ampk_validate_prefix(buf, (uint64_t)s[1], 0, &pi, &diag); break;
        case 4: ampk_xxh64_update(&st, buf, (size_t)s[3]); rc = 0; break;
        case 5: rc = ampk_read_once(r, (uint64_t)s[1], buf, 1u, &extra) || extra; break;
        default: rc = (int64_t)ampk_xxh64_final(&st); break;
    }
    return run_fail(e, s[5]);
}
int ampk_compute_layout(const ampk_prefix_info *pi, const ampk_open_opts *o, uint64_t base,
                        uint64_t stack_or_retained, ampk_layout *lay, ampk_budget_info *bi, ampk_err *e) {
    uint64_t sizes[13] = {0};
#if defined(__wasm__)
    sizes[11] = ampk_wasm_initial_extent();
#endif
    ampk_run_sizes(pi, sizeof(*pi), sizes, sizeof(sizes), lay, sizeof(*lay), (int64_t)base, (int64_t)stack_or_retained,
                   (int64_t)ampk_per_thread_scratch(pi), (int64_t)ampk_plan_work_bytes(pi));
    return run_fail(e, ampk_open_layout((void *)lay, sizeof(*lay), (const void *)sizes, sizeof(sizes), pi->meta, AMPK_META_PREFIX_BYTES,
        (const void *)(o ? o : &(ampk_open_opts){0}), sizeof(*o), (void *)bi, bi ? sizeof(*bi) : 0));
}
int ampk_init_roles(ampk_model *m, ampk_err *e) {
    int64_t a[3], bad = ampk_run_init(MODEL_FULL(m), a, sizeof(a));
    if (!bad && !ampk_open_programs((const uint8_t *)(uintptr_t)a[0], a[1], (uint8_t *)m + offsetof(ampk_model, step_first_op), 32, a[2])) bad = RUN_PROGRAM;
    return run_end(m, e, bad, 0);
}
#define AMPK_WEAK __attribute__((weak, noinline))
#if defined(AMPK_SPEECH_STRONG) || defined(AMPK_VISION_STRONG)
/* One GEMM or KV store: Tile of ampk_ops_speech_s.als and its pointers. test_abi_pins.aln compares the layouts. */
typedef struct {
    uint64_t base[4]; uint32_t kind, rows, outs, dim; float floor; uint32_t pad;
    const float *w, *bias, *x[32]; float *y[32];
} ampk_tile;
/* An operand: the first row of its view, the bytes from there to the end of its buffer or tensor, the row stride and the row count. */
typedef struct { void *at; int64_t room, stride, rows; } ampk_span;
/* ampk_ops_full_attn_s.als resolves and decodes PLAN operator k. The text and math leaves run a Tile and
 * its log floor. Then come the kernels that both encoders share. */
AMPK_INTERNAL const void *ampk_enc_op(const ampk_model *m, int64_t k, ampk_span *v, ampk_op_rec *r);
AMPK_INTERNAL int64_t ampk_gemm_tile(const ampk_tile *t, int64_t begin, int64_t end), ampk_math_e10_log10_tile(const ampk_tile *t);
AMPK_INTERNAL int ampk_full_attn(const ampk_model *m, const ampk_op_rec *r, const ampk_span *v, uint32_t rows),
    ampk_exec_encoder_common_op(const ampk_model *m, const ampk_op_rec *r, const ampk_span *v);
#endif
#if !defined(AMPK_SPEECH_STRONG)
AMPK_WEAK int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *t, uint64_t l, ampk_err *e) { (void)m; (void)t; (void)l; return run_fail(e, RUN_NO_SPEECH); }
AMPK_WEAK int64_t ampk_whisper_admit(ampk_model *m, const int32_t *t, int64_t n) { (void)m; (void)t; (void)n; return RUN_NO_SPEECH; }
AMPK_WEAK int ampk_exec_logit_rules(ampk_model *m, uint32_t t) { (void)m; (void)t; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_audio_encode(void *m) { (void)m; return AMPK_ERR_UNSUPPORTED; }
AMPK_WEAK int ampk_exec_vad_step(void *m) { (void)m; return AMPK_ERR_UNSUPPORTED; }
#else
/* The typed leaf returns a diagnostic index. The public error object is output-only. */
AMPK_INTERNAL int ampk_whisper_meta_check(ampk_model *m, const uint8_t *tail, uint64_t len, uint64_t raw_len);
int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *tail, uint64_t n, ampk_err *e) {
    static const char errors[] = "Whisper META tail malformed\0Whisper META tail out of bounds\0"
        "duplicate Whisper META key\0Whisper META key misaligned\0Whisper EOT key must have 1 id\0"
        "Whisper SOT key must have 1 id\0Whisper PREV key must have 1 id\0Whisper NOTS key must have 1 id\0"
        "Whisper BLANK key must have 1 id\0Whisper FIRST_TS key must have 1 id\0Whisper SUPPRESS exceeds cap\0"
        "Whisper TRANSCRIBE key must have 1 id\0Whisper TRANSLATE key must have 1 id\0Whisper LANGUAGES count invalid\0"
        "Whisper SOLM key must have 1 id\0Whisper PARAMS key must have 3 values\0missing required Whisper META key\0"
        "partial multilingual Whisper META keys\0Whisper eot/first_ts ordering invalid\0"
        "Whisper blank token must be a text token\0Whisper control id outside [eot, first_ts)\0"
        "Whisper task id outside [eot, first_ts)\0Whisper language id outside [eot, first_ts)\0"
        "Whisper suppress id outside [eot, first_ts)\0Whisper logit-rule params out of range\0"
        "Whisper non-speech suppression unsupported in v1\0Whisper named token ids collide\0"
        "Whisper model requires family-4 TOKENIZER\0Whisper model missing META tail keys\0"
        "Whisper blank token bytes must be single space\0null model";
    /* Keep the checked slice in range even when the raw length has bit 63 set. */
    uint64_t len = n > 16777216u ? 16777216u : n;
    int k = ampk_whisper_meta_check(m, tail, len, n);
    return k ? ampk_set_listed_err(e, k == 31 ? AMPK_ERR_ARG : AMPK_ERR_FORMAT, errors, k - 1) : AMPK_OK;
}

/* Speech and VAD programs. Typed Alien-S can neither call C nor take a leaf's address, so this bridge owns the thread
 * pool callback, the GEMM and KV store calls, and the ops shared with the text and vision executors. */
typedef struct { uint32_t op, flags, mode, phase, items, floor; int64_t kv; uint64_t kv_size; uint32_t ints[12]; uint64_t views[12]; } ampk_speech_op;
AMPK_INTERNAL int64_t ampk_speech_begin(AMPK_RW, const ampk_model *m, int64_t vad), ampk_speech_step(AMPK_RW, AMPK_RW, AMPK_RO),
    ampk_speech_worker(AMPK_RO, void *tile, int64_t tid, void *work);
AMPK_INTERNAL int64_t ampk_speech_work(AMPK_RO, void *tile, AMPK_RW, AMPK_RO, AMPK_RW, AMPK_RW, AMPK_RW, int64_t *s, int64_t *args);
typedef struct { ampk_speech_op op; const ampk_model *m; float *arena; int64_t an; const float *weights; int64_t wn, i, count, first, vad, index; } speech_ctx;
static int speech_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const speech_ctx *c = (const speech_ctx *)p; const ampk_model *m = c->m; float work[2400]; ampk_tile t;
    int64_t sn = ampk_speech_worker(c, sizeof(*c), &t, tid, work); float *scratch = (float *)(uintptr_t)t.base[2];
    if (m->record_sp && m->pool && tid > 0u) m->record_sp(m->pool, tid, (uintptr_t)&work[0]);
    int64_t s[3] = {begin, end, 0}, w[4], a;
    while ((a = ampk_speech_work(c, sizeof(*c), &t, c->arena, c->an, c->weights, c->wn, scratch, sn, work, 2400, work + 1600, 800, s, w)) > 0) {
        int rc = a == 1 ? (int)ampk_gemm_tile(&t, 0, -1) : ampk_store_kv_row(m, (const float *)(uintptr_t)w[0], (uint8_t *)(uintptr_t)w[1], (uint32_t)w[2], (uint32_t)w[3]);
        if (rc != AMPK_OK) return rc;
        if (a == 1) ampk_math_e10_log10_tile(&t);
    }
    return (int)-a;
}
static int speech_program(const ampk_model *m, int vad) {
    speech_ctx c; int64_t a; ampk_speech_begin(&c, sizeof(c), m, vad);
    while ((a = ampk_speech_step(&c, sizeof(c), c.arena, c.an, c.weights, c.wn)) > 0) {
        int rc;
        if (a == 3) { ampk_op_rec r; ampk_span v[6]; ampk_enc_op(m, c.index, v, &r); rc = ampk_exec_encoder_common_op(m, &r, v); }
        else rc = a == 2 ? ampk_run_par(m, c.op.items, speech_worker, &c, 0) : speech_worker(&c, 0u, 0u, c.op.items);
        if (rc != AMPK_OK) return rc;
    }
    return (int)-a;
}
int ampk_exec_audio_encode(void *m) { return speech_program(m, 0); }
int ampk_exec_vad_step(void *m) { return speech_program(m, 1); }
#endif
#if defined(AMPK_VISION_STRONG)
/* ampk_ops_vision_s.als checks, resizes and runs the vision ops. C supplies what Typed Alien-S cannot call: the worker
 * pool with its F32 tiles, the shared encoder ops and the FP bracket. */
AMPK_INTERNAL int64_t ampk_vis_request(AMPK_RW, ampk_model *m, const uint8_t *rgb, int64_t len, int64_t w, int64_t h, int64_t stride, int64_t outputs),
    ampk_vis_resize(AMPK_RW, AMPK_RW, AMPK_RW, AMPK_RO, AMPK_RW), ampk_vis_action(const ampk_model *m, const void *o, const ampk_span *v, int64_t *args),
    ampk_vis_patch(int64_t *p, void *tile, const ampk_model *m, const void *o, const ampk_span *v, AMPK_RO, AMPK_RW),
    ampk_vis_op(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW, AMPK_RW, int64_t sin, int64_t sout), ampk_enc_finite(const float *x, int64_t n);
static int vis_tile_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) { (void)tid; return (int)ampk_gemm_tile(p, begin, end); }
/* The leaf gathers each batch of patches and fills its tile. C runs the pool, which a leaf cannot call. */
AMPK_NOINLINE int vis_patch_embed(const ampk_model *m, const void *o, const ampk_span *v) {
    ampk_tile t; int64_t p = 0, n;
    while ((n = ampk_vis_patch(&p, &t, m, o, v, v[0].at, v[0].room / 4, m->r4_scratch, (int64_t)(m->lay.r4_size / 4u))) > 0) {
        int rc = ampk_run_par(m, (uint32_t)n, vis_tile_worker, &t, 0);
        if (rc != AMPK_OK) return rc;
    }
    return (int)-n;
}
int ampk_exec_image_encode(ampk_model *m) {
    int rc = AMPK_OK;
    for (uint32_t i = 0u; i < m->image_op_count && rc == AMPK_OK; i++) {
        ampk_op_rec r; ampk_span v[6]; const void *o = ampk_enc_op(m, (int64_t)m->image_first_op + i, v, &r);
        int64_t w[11], a = ampk_vis_action(m, o, v, w);
        rc = a == 1 ? vis_patch_embed(m, o, v) : a == 2 ? ampk_full_attn(m, &r, v, 1u) : !a ? ampk_exec_encoder_common_op(m, &r, v)
           : (int)ampk_vis_op(o, 64, (const void *)(uintptr_t)w[9], AMPK_META_PREFIX_BYTES, (const void *)(uintptr_t)w[0], w[1],
                 (const void *)(uintptr_t)w[0], w[2], (const void *)(uintptr_t)w[3], w[4], (void *)(uintptr_t)w[5], w[6],
                 (void *)(uintptr_t)w[10], 256, w[7], w[8]);
    }
    return rc;
}
/* VisImage of ampk_ops_vision_s.als: the request it admits, and the spans the program runs over. */
typedef struct { ampk_model *m; const uint8_t *rgb; int64_t len; uint32_t st[8]; uint8_t *ws, *rgb_in, *emb; int64_t ws_size, emb_size, dim, n; } vis_image;
static int vis_image_program(void *p) {
    vis_image *c = (vis_image *)p;
    int rc = -(int)ampk_vis_resize(c->st, sizeof(c->st), c->ws, c->ws_size, c->ws, c->ws_size, c->rgb, c->len, c->rgb_in, c->n);
    if (rc == AMPK_OK) rc = ampk_exec_image_encode(c->m);
    return rc != AMPK_OK ? rc : (int)ampk_enc_finite((const float *)(const void *)c->emb, c->dim);
}
int ampk_image_embed(ampk_model *m, const uint8_t *rgb, size_t len, int32_t w, int32_t h, int32_t stride, const float **oe, int32_t *od, ampk_err *e) {
    static const char errors[] = "model lacks vision IMAGE_ENCODE program\0invalid image size or null output\0image exceeds max_input\0"
        "null image or invalid row stride\0image buffer shorter than its extent\0image span outside the WebAssembly ingress buffer";
    vis_image c; int64_t bad = ampk_vis_request(&c, sizeof(c), m, rgb, (int64_t)len, w, h, stride, oe && od);
    if (bad < 0) return run_fail(e, RUN_NULL);
    if (bad) return ampk_set_listed_err(e, bad == 1 ? AMPK_ERR_UNSUPPORTED : AMPK_ERR_ARG, errors, bad - 1);
    int rc = ampk_fenv_call(vis_image_program, &c);
    if (rc != AMPK_OK) { AMPK_MEMSET(c.emb, 0, (size_t)c.emb_size); return ampk_set_err(e, rc, "IMAGE_ENCODE execution failed"); }
    *oe = (const float *)(const void *)c.emb; *od = (int32_t)c.dim; return AMPK_OK;
}
#else
int ampk_image_embed(ampk_model *m, const uint8_t *rgb, size_t l, int32_t w, int32_t h, int32_t s, const float **oe, int32_t *od, ampk_err *e) { (void)rgb; (void)l; (void)w; (void)h; (void)s; (void)oe; (void)od; return run_fail(e, m ? RUN_NO_VISION : RUN_NULL); }
#endif
#if defined(AMPK_SPEECH_STRONG) || defined(AMPK_VISION_STRONG)
/* Pool adapter of the Typed Alien-S attention leaf. Only profiles with an encoder build it, so text doesn't carry it. */
enum { AMPK_FA_STACK_BOUND = 12288 }; /* the most stack that the callback uses in any build, with its scratch and its leaf */
AMPK_INTERNAL int64_t ampk_full_attn_rows(AMPK_RO, AMPK_RO, AMPK_RO, AMPK_RW, AMPK_RO, AMPK_RW, AMPK_RW, int64_t begin, int64_t end, float scale);
typedef struct { int64_t stride[4], rows, heads, kv_heads, head_dim, t_src; } fa_geom;
typedef struct { const ampk_model *m; const ampk_span *v; fa_geom g; float scale; int64_t n; } fa_ctx;
AMPK_INTERNAL int64_t ampk_enc_plan(AMPK_RW, const ampk_model *m, const ampk_op_rec *r, const ampk_span *v, int64_t rows);
_Static_assert(AMPK_FA_STACK_BOUND + 2500 <= 16384, "attention stays on the stack that touch_stack in ampk_pool_s.als maps");
/* The stack-usage audit gives this callback its own frame ceiling. */
#if defined(__clang__)
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wframe-larger-than"
#endif
static AMPK_COLD_OP int fa_worker(void *p, uint32_t tid, uint32_t begin, uint32_t end) {
    const fa_ctx *c = (const fa_ctx *)p; struct { float packed[1300], sums[1024]; } w;
    /* Count from the caller's stack pointer, because redzones, spills and outgoing arguments lie below the scratch. */
    if (c->m->record_sp && c->m->pool && tid > 0u) c->m->record_sp(c->m->pool, tid, (uintptr_t)__builtin_dwarf_cfa() - AMPK_FA_STACK_BOUND);
    return (int)ampk_full_attn_rows(c->v[0].at, c->v[0].room, c->v[1].at, c->v[1].room, c->v[2].at, c->v[2].room, c->v[3].at, c->v[3].room,
        &c->g, sizeof(c->g), w.packed, sizeof(w.packed), w.sums, sizeof(w.sums), begin, end, c->scale);
}
#if defined(__clang__)
#pragma clang diagnostic pop
#endif
/* Attend `rows` query rows of operand 0 over the T_src rows of the key and value operands 1 and 2. */
AMPK_INTERNAL AMPK_COLD_OP int ampk_full_attn(const ampk_model *m, const ampk_op_rec *r, const ampk_span *v, uint32_t rows) {
    fa_ctx c; ampk_enc_plan(&c, sizeof(c), m, r, v, rows); return ampk_run_par(m, (uint32_t)c.n, fa_worker, &c, 0);
}
/* Run an op with the same semantics in the speech and vision encoders, as the leaf plans it. */
AMPK_INTERNAL AMPK_COLD_OP int ampk_exec_encoder_common_op(const ampk_model *m, const ampk_op_rec *r, const ampk_span *v) {
    fa_ctx c; int64_t a = ampk_enc_plan(&c, sizeof(c), m, r, v, 0);
    return a == 1 ? ampk_exec_ops(m, r, 0u, (uint32_t)c.n, 1) : a == 2 ? ampk_run_par(m, (uint32_t)c.n, fa_worker, &c, 0) : AMPK_ERR_UNSUPPORTED;
}
#endif
/* RunCtx of ampk_run_s.als, then the FP environment and token that only this loop touches. The leaf decides
 * every step of an entry point. This loop makes the calls it names, because a leaf can call neither C kernels
 * nor the function pointers of a model, and reports the status it leaves. */
typedef struct {
    int64_t kind, phase, n, rc, status, pos, done, k, last, args[10];
    ampk_model *m; const void *a; void *b, *d; ampk_err *e; ampk_fenv_saved env; int32_t tok;
} run_ctx;
static int run_entry(run_ctx *c) {
    ampk_model *m = c->m; int64_t a, rc = 0, *w = c->args;
    while ((a = ampk_run_step(c, offsetof(run_ctx, env), MODEL(m), rc))) switch (a) {
        case 1: rc = ampk_whisper_admit(m, (const int32_t *)(uintptr_t)w[0], w[1]); break;
        case 2: ampk_fenv_enter(&c->env); rc = 0; break;
        case 3: ampk_fenv_leave(&c->env); rc = 0; break;
        case 4: rc = ampk_exec_step(m, (uint32_t)c->pos, (uint32_t)c->k, (int)c->last); break;
#if !defined(__wasm__)
        case 5: rc = m->metal_exec_step(m, (uint32_t)c->pos, (uint32_t)c->k, (int)c->last); break;
        case 7: rc = m->metal_sample_argmax(m, (int32_t *)(uintptr_t)w[9]); break;
#endif
        case 6: rc = (int64_t)ampk_sample_core((const void *)(uintptr_t)w[0], w[1], (const void *)(uintptr_t)w[2], w[3],
                        (const void *)(uintptr_t)w[4], w[5], (void *)(uintptr_t)w[6], w[7], c->a, (int64_t)sizeof(ampk_sampling),
                        (uint64_t)w[8], (int32_t *)(uintptr_t)w[9], c->e, sample_texts); break;
        case 8: rc = ampk_fenv_call(ampk_exec_audio_encode, m); break;
        default: rc = ampk_fenv_call(ampk_exec_vad_step, m); break;
    }
    return c->status ? run_end(m, c->e, c->status, (int)c->rc) : (int)c->rc;
}
int ampk_prefill(ampk_model *m, const int32_t *t, int32_t n, ampk_err *e) { run_ctx c = {.n = n, .m = m, .a = t, .e = e}; return run_entry(&c); }
int ampk_append(ampk_model *m, int32_t token, ampk_err *e) { return ampk_prefill(m, &token, 1, e); }
int ampk_sample(ampk_model *m, const ampk_sampling *s, int32_t *out, ampk_err *e) { run_ctx c = {.kind = 1, .m = m, .a = s, .b = out, .e = e}; return run_entry(&c); }
int ampk_decode(ampk_model *m, const ampk_sampling *s, int32_t *out, ampk_err *e) { run_ctx c = {.kind = 2, .m = m, .a = s, .b = out, .e = e, .tok = -1}; c.d = &c.tok; return run_entry(&c); }
int ampk_reset(ampk_model *m, int32_t keep_pos, ampk_err *e) { return run_end(m, e, ampk_run_reset(MODEL(m), keep_pos), 0); }
const float *ampk_logits(const ampk_model *m, int32_t *out) { return ampk_run_vocab(MODEL(m), out); }
uint64_t ampk_test_model_kv_hash(const ampk_model *m) {
    ampk_xxh64_state st; ampk_xxh64_init(&st); int64_t i = 0, w[2];
    for (; ampk_run_kv(MODEL(m), i, w); i++) ampk_xxh64_update(&st, (const uint8_t *)(uintptr_t)w[0], (size_t)w[1]);
    return i ? ampk_xxh64_final(&st) : 0u;
}
int ampk_audio_encode(ampk_model *m, const float *pcm, int32_t n, ampk_err *e) { run_ctx c = {.kind = 3, .n = n, .m = m, .a = pcm, .e = e}; return run_entry(&c); }
int ampk_vad_step(ampk_model *m, const float *pcm, float *out, ampk_err *e) { run_ctx c = {.kind = 4, .m = m, .a = pcm, .b = out, .e = e}; return run_entry(&c); }
int ampk_vad_reset(ampk_model *m, ampk_err *e) { return run_end(m, e, ampk_run_vad_reset(MODEL(m)), 0); }
uint32_t ampk_metal_active_profile(const ampk_model *m) { return (uint32_t)ampk_run_profile(MODEL(m)); }

#if !defined(__wasm__)
_Static_assert(sizeof(void *) == 8u, "ampk_metal_meta_s.als reads LP64 records");
/* Runtime shader qualification pins. The emulator checks the actual embedded bytes. */
#define AMPK_METAL_MSL_XXH64 0xfe531c1c59f8b074ULL
#define AMPK_MTL_COMPILE_TAG "safe-precise-nocontract"
/* The rejection reasons and the injected command failures that C names. ampk_metal_s.als lists all reasons. */
enum { AMPK_MTL_OK = 0, AMPK_MTL_REJ_FOOTPRINT = 27, AMPK_MTL_CMD_ERR_STEP = 1, AMPK_MTL_CMD_ERR_SAMPLE = 2 };
/* A qualification row, whose FTZ rules and envelope only the leaves read, and what a test injects: a host identity, a row or table, a device. */
typedef struct {
    const char *device_model_prefix, *gpu_family, *os_build; uint64_t msl_hash; const char *compile_opts_tag; uint64_t allowance_bytes;
    uint32_t profile, highest_apple_gpu_family; const char *mtl_device_name; uint8_t ftz[8]; uint64_t env[6];
} ampk_metal_qual_entry;
typedef struct {
    int active; const char *device_model, *os_build; int is_ios_on_mac, has_override_entry, skip_msl_hash_check, has_live_device_mock;
    uint32_t live_gpu_family; const char *live_device_name; ampk_metal_qual_entry override_entry; const ampk_metal_qual_entry *custom_table; size_t custom_table_count;
} ampk_metal_test_env;
typedef void (*ampk_metal_create_cb_fn)(void *ctx); typedef int (*ampk_metal_footprint_hook_fn)(void *ctx, uint64_t *out_bytes);
/* Section 8.4 Metal metadata boundary. ampk_metal_meta_s.als owns qualification, eligibility, stats and the emulated init and commands.
 * C keeps the blocking open and hook mutexes, the host probe, and every call into a test callback. */
#if __STDC_HOSTED__ == 1 && !defined(AMPK_FREESTANDING) && __has_include(<pthread.h>)
#include <pthread.h>
static pthread_mutex_t g_mtl_open_mu = PTHREAD_MUTEX_INITIALIZER, g_mtl_hook_mu = PTHREAD_MUTEX_INITIALIZER;
AMPK_INTERNAL void ampk_metal_open_lock(void) { pthread_mutex_lock(&g_mtl_open_mu); } AMPK_INTERNAL void ampk_metal_open_unlock(void) { pthread_mutex_unlock(&g_mtl_open_mu); }
AMPK_NOINLINE void mtl_hlock(void) { pthread_mutex_lock(&g_mtl_hook_mu); } AMPK_NOINLINE void mtl_hunlock(void) { pthread_mutex_unlock(&g_mtl_hook_mu); }
#define MTL_LOCKED(body) do { mtl_hlock(); body; mtl_hunlock(); } while (0)
#else
AMPK_INTERNAL void ampk_metal_open_lock(void) {} AMPK_INTERNAL void ampk_metal_open_unlock(void) {}
#define MTL_LOCKED(body) do { body; } while (0)
#endif
/* The hook state that ampk_mtl_hook owns. C holds its mutex and makes every call into a test callback. */
static uint64_t g_mtl[30];
AMPK_INTERNAL int64_t ampk_mtl_hook(uint64_t *s, int64_t op, int64_t a, int64_t b, int64_t c, void *out);
static int64_t mtl_hook(int64_t op, int64_t a, int64_t b, void *out) { int64_t r; MTL_LOCKED(r = ampk_mtl_hook(g_mtl, op, a, b, 0, out)); return r; }
AMPK_INTERNAL void ampk_metal_test_set_env_hook(const ampk_metal_test_env *e) { mtl_hook(0, (int64_t)(uintptr_t)e, 0, NULL); }
AMPK_INTERNAL void ampk_metal_test_set_max_buf_hook(uint64_t v) { mtl_hook(1, (int64_t)v, 0, NULL); }
AMPK_INTERNAL void ampk_metal_test_set_cmd_err_hook(uint32_t a, int b) { mtl_hook(2, a, b, NULL); }
AMPK_INTERNAL void ampk_metal_test_set_create_cb(ampk_metal_create_cb_fn a, void *b) { mtl_hook(3, (int64_t)(uintptr_t)a, (int64_t)(uintptr_t)b, NULL); }
AMPK_INTERNAL void ampk_metal_test_set_footprint_hook(ampk_metal_footprint_hook_fn a, void *b) { mtl_hook(4, (int64_t)(uintptr_t)a, (int64_t)(uintptr_t)b, NULL); }
AMPK_INTERNAL uint64_t ampk_metal_test_get_max_buf_hook(void) { return (uint64_t)mtl_hook(5, 0, 0, NULL); }
AMPK_INTERNAL int ampk_metal_test_has_footprint_hook(void) { return (int)mtl_hook(6, 0, 0, NULL); }
AMPK_INTERNAL int ampk_metal_test_skip_msl_hash(void) { return (int)mtl_hook(7, 0, 0, NULL); }
AMPK_INTERNAL int ampk_metal_test_consume_cmd_err(uint32_t t) { return (int)mtl_hook(8, t, 0, NULL); }
AMPK_INTERNAL void ampk_metal_test_notify_create(void) { uint64_t w[2]; mtl_hook(9, 26, 0, w); if (w[0]) ((ampk_metal_create_cb_fn)(uintptr_t)w[0])((void *)(uintptr_t)w[1]); }
AMPK_INTERNAL int ampk_metal_test_measure_footprint(uint64_t *o) { uint64_t w[2]; mtl_hook(9, 28, 0, w); return w[0] && o ? ((ampk_metal_footprint_hook_fn)(uintptr_t)w[0])((void *)(uintptr_t)w[1], o) : 0; }
AMPK_INTERNAL int ampk_metal_test_get_live_device_mock(uint32_t *f, const char **n) { return (int)mtl_hook(10, (int64_t)(uintptr_t)f, (int64_t)(uintptr_t)n, NULL); }
#if defined(__APPLE__)
#if __has_include(<TargetConditionals.h>)
#include <TargetConditionals.h>
#endif
#if (defined(TARGET_OS_IPHONE) && TARGET_OS_IPHONE) || defined(__ENVIRONMENT_IPHONE_OS_VERSION_MIN_REQUIRED__)
#define MTL_HW_MODEL "hw.machine"
#else
#define MTL_HW_MODEL "hw.model"
#endif
int sysctlbyname(const char *, void *, size_t *, void *, size_t);
static void mtl_probe_id(const char *key, char *out) { size_t len = 63u; out[sysctlbyname(key, out, &len, NULL, 0u) == 0 && len < 64u ? len : 0u] = 0; }
#endif
/* The state of ampk_mtl_init_next and the answers of the hooks it asks for. */
typedef struct { uint64_t step, bytes, before, limits[2], max_buf; const char *name; uint32_t family; int mock, ok, fp, skip; } mtl_init_io;
AMPK_INTERNAL int64_t ampk_mtl_prefix_report(const ampk_prefix_info *, int64_t, int64_t, const ampk_budget_info *, const ampk_open_opts *, ampk_metal_qual_entry *, ampk_budget_info *, uint64_t, const char *, const ampk_metal_test_env *, uint32_t *),
    ampk_mtl_init_next(ampk_model *, const ampk_metal_qual_entry *, mtl_init_io *, uint64_t, const char *), ampk_mtl_sample_argmax(const ampk_model *, void *, int32_t *);
AMPK_INTERNAL void *ampk_mtl_begin_cmd(const ampk_model *); AMPK_INTERNAL void ampk_mtl_close(ampk_model *);
/* No device is qualified yet: the built-in table has no rows. */
AMPK_INTERNAL const ampk_metal_qual_entry *ampk_metal_qual_table(size_t *count) { static ampk_metal_qual_entry table[1]; if (count) *count = 0u; return table; }
AMPK_INTERNAL int ampk_metal_prefix_eligible(const ampk_prefix_info *pi, uint32_t w, int ios, const ampk_budget_info *cpu, const ampk_open_opts *o, ampk_metal_qual_entry *qe, ampk_budget_info *b, uint32_t *r) {
    ampk_metal_test_env env; char dev[64], os[64]; int64_t probe = mtl_hook(11, 0, 0, &env);
#if defined(__APPLE__)
    if (probe) { mtl_probe_id(MTL_HW_MODEL, dev); mtl_probe_id("kern.osversion", os); }
#else
    probe = 0;
#endif
    ampk_mtl_hook(g_mtl, 12, probe ? (int64_t)(uintptr_t)dev : 0, (int64_t)(uintptr_t)os, (int64_t)(uintptr_t)ampk_metal_qual_table(NULL), &env);
    return (int)ampk_mtl_prefix_report(pi, w, ios, cpu, o, qe, b, AMPK_METAL_MSL_XXH64, AMPK_MTL_COMPILE_TAG, &env, r);
}
#if !defined(__APPLE__)
AMPK_INTERNAL int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *oc, ampk_err *e) {
    static const char errors[] = "invalid Metal init arguments\0invalid Metal qualification profile or binding\0plan outside Metal eligibility or envelope\0"
        "Metal MSL hash or compile options tag mismatch\0Metal init footprint query failed\0live Metal device family or name mismatch\0Metal init footprint allowance overflow\0"
        "weight span exceeds Metal maxBufferLength\0slab exceeds Metal maxBufferLength\0Metal init footprint exceeded allowance";
    int64_t rc; if (oc) *oc = 0;
    if (!m || !qe) return ampk_set_err(e, AMPK_ERR_ARG, errors);
    ampk_metal_open_lock();
    mtl_init_io io = {0}; mtl_hook(13, 0, 0, &io);
    while ((rc = ampk_mtl_init_next(m, qe, &io, AMPK_METAL_MSL_XXH64, AMPK_MTL_COMPILE_TAG)) < 0) {
        if (rc == -1) { io.ok = ampk_metal_test_measure_footprint(&io.bytes); continue; }
        if (oc) *oc = 1;
        ampk_metal_test_notify_create();
        mtl_hook(14, 0, 0, &io);
    }
    ampk_metal_open_unlock();
    return rc ? ampk_set_listed_err(e, rc >> 8 == AMPK_MTL_REJ_FOOTPRINT ? AMPK_ERR_MEMORY : AMPK_ERR_UNSUPPORTED, errors, rc & 255) : AMPK_OK;
}
static void *mtl_begin_cmd(const ampk_model *m, uint32_t target) { void *ctrl = ampk_mtl_begin_cmd(m); return ctrl && !ampk_metal_test_consume_cmd_err(target) ? ctrl : NULL; }
AMPK_INTERNAL int ampk_metal_exec_step(ampk_model *m, uint32_t p, uint32_t n, int rt) { return mtl_begin_cmd(m, AMPK_MTL_CMD_ERR_STEP) ? ampk_exec_step(m, p, n, rt) : AMPK_ERR_BACKEND; }
AMPK_INTERNAL int ampk_metal_sample_argmax(ampk_model *m, int32_t *ot) { void *ctrl = ot ? mtl_begin_cmd(m, AMPK_MTL_CMD_ERR_SAMPLE) : NULL; return ctrl ? (int)ampk_mtl_sample_argmax(m, ctrl, ot) : AMPK_ERR_BACKEND; }
#elif !defined(AMPK_METAL_APPLE_STRONG)
__attribute__((weak)) AMPK_INTERNAL int ampk_metal_init(ampk_model *m, const ampk_metal_qual_entry *qe, int *oc, ampk_err *e) { (void)m; (void)qe; if (oc) *oc = 0; return ampk_set_err(e, AMPK_ERR_UNSUPPORTED, "ampk_metal_host_s.o not linked"); }
__attribute__((weak)) AMPK_INTERNAL int ampk_metal_exec_step(ampk_model *m, uint32_t p, uint32_t n, int rt) { (void)m; (void)p; (void)n; (void)rt; return AMPK_ERR_BACKEND; }
__attribute__((weak)) AMPK_INTERNAL int ampk_metal_sample_argmax(ampk_model *m, int32_t *ot) { (void)m; (void)ot; return AMPK_ERR_BACKEND; }
__attribute__((weak)) AMPK_INTERNAL void ampk_metal_close(ampk_model *m) { ampk_mtl_close(m); }
#endif
#undef MTL_LOCKED
#endif
