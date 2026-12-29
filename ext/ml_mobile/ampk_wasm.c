/* AMPK Wasm32 validator and callback boundary (Sections 7.5, 7.6, 7.9). Cold (-Oz).
 * runtime/ampk_wasm_s.als owns the protocol, control buffer and diagnostics. Wasm32 Alien-S cannot yet
 * call linked C validators or indirect reader callbacks. tests/ml_mobile/mlm_abi_pins.aln pins the shared ABI.
 * The WASI preview1 adapter imports fd_filestat_get and fd_pread. Browser modules must link with
 * --gc-sections and an explicit export list, not --export-all, to discard the adapter and both imports. */
#include "ampk_rt_internal.h"
#if defined(__wasm__)
/* One synchronous transfer, shared with the leaf. */
typedef struct {
    uint64_t size, off, total;
    size_t buf, got;
    uint32_t n, gen, req, pos, kind, seq, state, pass, width, height;
    size_t model, out_w, out_h;
} ampk_wasm_io;
typedef int64_t ampk_wasm_step_fn(uint8_t *, int64_t, uint8_t *, int64_t, const uint32_t *, uint32_t *, ptrdiff_t);
AMPK_INTERNAL ampk_wasm_step_fn ampk_wasm_s_step, ampk_wasm_s_image_step;
/* Unlike the retained extent, the initial extent depends only on the linker-defined heap base. */
AMPK_INTERNAL uint64_t ampk_wasm_initial_extent(void) __attribute__((const));
AMPK_INTERNAL int64_t ampk_wasm_s_prefix(size_t tier_ok, size_t validate_rc), ampk_wasm_s_section(int64_t k),
    ampk_wasm_s_admit(size_t begin, const uint8_t *prefix, size_t n, uint64_t size, const uint32_t *opts, uint8_t *out, uint32_t *gen, uint32_t *err),
    ampk_wasm_s_begin(int64_t planned, uint64_t size, const uint8_t *prefix, int64_t prefix_len, const uint32_t *opts, const uint8_t *prep, int64_t prep_len,
        uint8_t *slab, int64_t slab_len, uint8_t *reads, int64_t reads_len, uint32_t *gen),
    ampk_wasm_s_write(size_t gen, size_t request, size_t offset, size_t n, const uint8_t *stage, int64_t stage_len, uint8_t *slab, int64_t slab_len),
    ampk_wasm_s_bulk(uint8_t *slab, int64_t slab_len), ampk_wasm_s_move(AMPK_RW, AMPK_RO), ampk_wasm_s_fill(AMPK_RW, size_t v), ampk_wasm_s_compare(AMPK_RO, AMPK_RO);
AMPK_INTERNAL ptrdiff_t ampk_wasm_s_settle(size_t gen, ptrdiff_t rc), ampk_wasm_s_stat(size_t rc, const uint8_t *record, int64_t record_len, uint64_t *out);
AMPK_INTERNAL int32_t ampk_wasm_s_end(ampk_err *err, int64_t verdict);
int ampk_validate_tensors(const uint8_t *sec, uint64_t len, const ampk_prefix_info *pi, ampk_diag *diag);
int ampk_validate_plan_full(const uint8_t *plan, uint64_t plan_len, const uint8_t *memplan, uint64_t memplan_len, const uint8_t *tensors, uint64_t tensors_len,
    const ampk_prefix_info *pi, void *work, size_t work_bytes, ampk_diag *diag);
AMPK_INTERNAL int64_t ampk_view_tail(const uint8_t *s_base, int64_t s_len, int64_t vocab, int64_t kind);
AMPK_INTERNAL int64_t ampk_open_reads(const uint8_t *sec_base, int64_t sec_len, const uint8_t *lay_base,
    int64_t lay_len, uint8_t *out_base, int64_t out_len, uint8_t *dst_base, int64_t dst_len);
typedef struct { ampk_prefix_info pi; ampk_layout lay; ampk_budget_info b; const ampk_tier *tier; } wasm_prep;
_Static_assert(sizeof(ampk_open_opts) == 56 && sizeof(ampk_model) == 3656 && offsetof(wasm_prep, tier) == 960, "ABI");
extern uint8_t ampk_wasm_s_plan[4104];
/* C reserves sparse BSS; Alien-S Wasm objects currently materialize static-buf zeros and cap them at 4 MiB. */
static _Alignas(64) uint8_t g_stage[AMPK_WASM_STAGE_BYTES];
uint8_t *ampk_wasm_stage(void) { return g_stage; }
#define SLAB ((uint8_t *)(uintptr_t)ampk_wasm_initial_extent())
#define SLAB_SPAN SLAB, (int64_t)(65535ull * 65536u - ampk_wasm_initial_extent())
#define BYTES(p) (uint8_t *)(p), sizeof(*(p))
__attribute__((weak)) void *memcpy(void *d, const void *s, size_t n) { ampk_wasm_s_move(d, n, s, n); return d; }
__attribute__((weak)) void *memmove(void *d, const void *s, size_t n) { ampk_wasm_s_move(d, n, s, n); return d; }
__attribute__((weak)) void *memset(void *d, int v, size_t n) { ampk_wasm_s_fill(d, n, v); return d; }
__attribute__((weak)) int memcmp(const void *a, const void *b, size_t n) { return ampk_wasm_s_compare(a, n, b, n); }
/* Size one package. begin also starts its open, and then out receives the read plan instead of the budget. */
static int admit(int begin, const uint8_t *prefix, uint32_t n, uint64_t size, const ampk_open_opts *o, void *out,
                 uint32_t *gen, ampk_err *e) {
    wasm_prep p;
    ampk_diag d;
    int rc = ampk_wasm_s_end(e, ampk_wasm_s_admit(begin, prefix, n, size, (uint32_t *)o, out, gen, (uint32_t *)e));
    if (rc) return rc;
    p.tier = o && o->force_tier ? ampk_find_tier(o->force_tier) : ampk_select_tier(ampk_cpu_detect());
    rc = ampk_wasm_s_end(e, ampk_wasm_s_prefix(p.tier && ampk_tier_supported(p.tier, ampk_cpu_detect()),
                                   ampk_validate_prefix(prefix, size, 0, &p.pi, &d)));
    if (rc || (rc = ampk_compute_layout(&p.pi, o, (sizeof(ampk_model) + 63u) & ~63u, ampk_wasm_retained_bytes(),
                                        &p.lay, begin ? &p.b : out, e)) || !begin) return rc;
    int64_t planned = ampk_open_reads((uint8_t *)p.pi.sec, p.pi.count * sizeof(ampk_section), BYTES(&p.lay),
                                      ampk_wasm_s_plan, 3080, ampk_wasm_s_plan + 3080, 1024);
    return ampk_wasm_s_end(e, ampk_wasm_s_begin(planned, size, prefix, n, (uint32_t *)o, BYTES(&p), SLAB_SPAN, out, 3080, gen));
}
int ampk_wasm_budget_prefix(const uint8_t *prefix, uint32_t prefix_len, uint64_t file_size, const ampk_open_opts *o,
                            ampk_budget_info *out, ampk_err *e) {
    return admit(0, prefix, prefix_len, file_size, o, out, NULL, e);
}
int ampk_wasm_open_begin(const uint8_t *prefix, uint32_t prefix_len, uint64_t file_size, const ampk_open_opts *o,
                         ampk_wasm_reads *out_reads, uint32_t *out_generation, ampk_err *e) {
    return admit(1, prefix, prefix_len, file_size, o, out_reads, out_generation, e);
}
/* Validate the loaded structure. The leaf holds the text of section error k: 1 to 9 are those of ampk_view_tail, 10 is TENSORS, 11 PLAN or MEMPLAN. */
static int structure(ampk_model *m, ampk_err *e) {
    enum { SEC_TENSORS = 2, SEC_TOKENIZER = 6 };
    const ampk_section *sec = m->pi.sec; const int *at = m->pi.idx; const ampk_layout *l = &m->lay; uint8_t *r1 = SLAB + l->r1_off; ampk_diag d;
    uint64_t end = sec[0].offset + sec[0].size, tail = end > AMPK_PREFIX_BYTES ? end - AMPK_PREFIX_BYTES : 0u, tensors = sec[at[SEC_TENSORS]].size;
    const uint8_t *meta = m->meta_sec + AMPK_META_PREFIX_BYTES; uint32_t kind = ampk_meta32(&m->pi, AMPK_M_MODEL_KIND);
    int64_t bad = tail ? ampk_view_tail(meta, (int64_t)tail, ampk_meta32(&m->pi, AMPK_M_VOCAB), kind) : 0;
    if (!bad && ampk_validate_tensors(m->tensors_sec, tensors, &m->pi, &d)) bad = 10;
    if (!bad && ampk_validate_plan_full(m->plan_sec, sec[at[AMPK_SEC_PLAN]].size, m->memplan_sec, sec[at[AMPK_SEC_MEMPLAN]].size, m->tensors_sec, tensors,
                                        &m->pi, r1 + l->plan_work_off, (size_t)l->plan_work_size, &d)) bad = 11;
    if (bad) return ampk_wasm_s_end(e, ampk_wasm_s_section(bad));
    if (at[SEC_TOKENIZER] >= 0) {
        int rc = ampk_validate_tokenizer(&m->pi, r1 + l->tok_off, sec[at[SEC_TOKENIZER]].size, r1 + l->rank_bmp_off, l->rank_bmp_size,
                                         r1 + l->trie_off, l->trie_size, &m->tok, e);
        if (rc) return rc;
        ampk_tok_build_vocab_idx(&m->tok, r1 + l->vocab_idx_off, l->vocab_idx_size);
        m->has_tok = 1u;
    }
    return kind == AMPK_KIND_WHISPER ? ampk_whisper_parse_meta(m, meta, tail, e) : AMPK_OK;
}
int ampk_wasm_open_write(uint32_t generation, uint32_t request, uint32_t offset, uint32_t len, ampk_err *e) {
    int64_t v = ampk_wasm_s_write(generation, request, offset, len, g_stage, sizeof(g_stage), SLAB_SPAN);
    if (v >= 0) return ampk_wasm_s_end(e, v);
    ampk_model *m = (ampk_model *)(void *)SLAB;
    int rc = structure(m, e);
    if (!rc) rc = ampk_wasm_s_end(e, ampk_wasm_s_bulk(SLAB_SPAN));
    if (!rc) rc = ampk_init_roles(m, e);
    return ampk_wasm_s_settle(generation, rc);
}
/* Perform the effects of one synchronous budget, open or image load. The leaf chooses each from the last status. */
static int ampk_wasm_run(ampk_wasm_io *io, const ampk_reader *r, const ampk_open_opts *o, void *out, ampk_err *e,
    ampk_wasm_step_fn *step) {
    int rc = !r || !r->size ? 0 : r->read_at ? 1 : r->read_seq ? 2 : 0;
    for (int64_t op;;) switch (op = step(BYTES(io), SLAB_SPAN, (const uint32_t *)o, out, rc)) {
        case -1: rc = r->size(r->ctx, &io->size); break;
        case -2: rc = !ampk_read_exact(r, io->off, (uint8_t *)io->buf, io->n); break;
        case -3: rc = ampk_read_once(r, io->off, (uint8_t *)io->buf, 1u, &io->got); break;
        case -4: rc = admit(io->kind, (uint8_t *)io->buf, AMPK_PREFIX_BYTES, io->size, o,
                            io->kind ? ampk_wasm_s_plan : out, &io->gen, e); break;
        case -5: rc = ampk_wasm_open_write(io->gen, io->req, io->pos, io->n, e); break;
        case -6: return rc;
        default: return ampk_wasm_s_end(e, op);
    }
}
int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e) {
    uint8_t prefix[AMPK_PREFIX_BYTES];
    return ampk_wasm_run(&(ampk_wasm_io){.buf = (size_t)prefix}, r, o, out, e, ampk_wasm_s_step);
}
int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    return ampk_wasm_run(&(ampk_wasm_io){.kind = 1, .buf = (size_t)g_stage}, r, o, out, e, ampk_wasm_s_step);
}
#define WASI(n) __attribute__((import_module("wasi_snapshot_preview1"), import_name(n))) extern
WASI("fd_filestat_get") uint32_t wasi_fd_filestat_get(int32_t fd, uint8_t *record);
WASI("fd_pread") uint32_t wasi_fd_pread(int32_t fd, const size_t *iov, uint32_t count, uint64_t off, size_t *got);
static int wasi_size(void *fd, uint64_t *out) {
    uint8_t record[64] = {0};
    return ampk_wasm_s_stat(wasi_fd_filestat_get(*(int32_t *)fd, record), record, sizeof(record), out);
}
static int wasi_read(void *fd, uint64_t off, uint8_t *dst, size_t n, size_t *got) {
    return (int)wasi_fd_pread(*(int32_t *)fd, (size_t[2]){(size_t)dst, n}, 1u, off, got);
}
/* Present a descriptor as an ampk_reader. */
#define FD_READER(fd) ((fd) < 0 ? NULL : &(ampk_reader){wasi_read, NULL, wasi_size, &(fd)})
int ampk_wasi_open_fd(int32_t fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    return ampk_wasm_run(&(ampk_wasm_io){.kind = 2, .buf = (size_t)g_stage}, FD_READER(fd), o, out, e, ampk_wasm_s_step);
}
int ampk_wasi_load_image_rgb8(int32_t fd, ampk_model *m, int32_t *out_w, int32_t *out_h, ampk_err *e) {
    _Alignas(4) uint8_t header[16];
    ampk_wasm_io io = {.buf = (size_t)header, .model = (size_t)m, .out_w = (size_t)out_w, .out_h = (size_t)out_h};
    return ampk_wasm_run(&io, FD_READER(fd), NULL, NULL, e, ampk_wasm_s_image_step);
}
#endif
