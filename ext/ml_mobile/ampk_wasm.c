/* AMPK Wasm32 C ABI adapter (Sections 7.5, 7.6, 7.9). Cold (-Oz). ampk_wasm_s.als owns the open protocol, slab, model
 * setup, synchronous driver and error text. This file runs the C validators and caller callbacks that it asks for.
 * It also has the WASI preview1 adapter, which imports fd_filestat_get and fd_pread. A browser module must link with
 * --gc-sections and an explicit export list, not --export-all. Otherwise it keeps the adapter and both imports. */
#include "ampk_rt_internal.h"
#if defined(__wasm__)
#define P(T, f, o, s) (offsetof(T, f) == (o) && sizeof(((const T *)0)->f) == (s))
_Static_assert(sizeof(ampk_section)==32 && P(ampk_section, kind, 0u, 4u) &&
    P(ampk_section, offset, 8u, 8u) && P(ampk_section, size, 16u, 8u) &&
    AMPK_WASM_MAX_READS==128 && AMPK_WASM_MAX_REQ_BYTES==67108864 &&
    sizeof(ampk_wasm_read_req)==24 && P(ampk_wasm_read_req, id, 0u, 4u) &&
    P(ampk_wasm_read_req, stage, 4u, 4u) && P(ampk_wasm_read_req, offset, 8u, 8u) &&
    P(ampk_wasm_read_req, length, 16u, 8u) && AMPK_WASM_STAGE_STRUCT==1 &&
    AMPK_WASM_STAGE_GAP==2 && AMPK_WASM_STAGE_OPTIONAL==3 && AMPK_WASM_STAGE_WEIGHTS==4 && AMPK_PREFIX_BYTES==1152 &&
    AMPK_META_PREFIX_BYTES==512 && AMPK_SLOTS==16 && P(ampk_wasm_reads, count, 0u, 4u) &&
    P(ampk_wasm_reads, structural_count, 4u, 4u) && P(ampk_wasm_reads, reqs, 8u, 3072u) &&
    65535ull*65536ull==4294901760ull, "ampk_open_reads ABI");
#undef P
AMPK_INTERNAL int64_t ampk_open_reads(const uint8_t *sec_base, int64_t sec_len, const uint8_t *lay_base,
    int64_t lay_len, uint8_t *out_base, int64_t out_len, uint8_t *dst_base, int64_t dst_len);
typedef struct { ampk_prefix_info pi; ampk_layout lay; ampk_budget_info b; const ampk_tier *tier; } wasm_prep;
_Static_assert(sizeof(ampk_open_opts) == 56 && sizeof(ampk_model) == 3656 && offsetof(wasm_prep, tier) == 960, "ABI");
extern uint8_t ampk_wasm_s_ctl[16384], ampk_wasm_s_plan[4104], ampk_wasm_s_text[4096];
static _Alignas(64) uint8_t g_stage[AMPK_WASM_STAGE_BYTES];
#define SLAB ((uint8_t *)(uintptr_t)ampk_wasm_initial_extent())
#define SLAB_SPAN SLAB, (int64_t)(65535ull * 65536u - ampk_wasm_initial_extent())
#define BYTES(p) (uint8_t *)(p), sizeof(*(p))
__attribute__((weak)) void *memcpy(void *d, const void *s, size_t n) { ampk_wasm_s_move(d, n, s, n); return d; }
__attribute__((weak)) void *memmove(void *d, const void *s, size_t n) { ampk_wasm_s_move(d, n, s, n); return d; }
__attribute__((weak)) void *memset(void *d, int v, size_t n) { ampk_wasm_s_fill(d, n, v); return d; }
__attribute__((weak)) int memcmp(const void *a, const void *b, size_t n) { return ampk_wasm_s_compare(a, n, b, n); }
static int end(ampk_err *e, int64_t v) { return v ? ampk_set_err(e, v & 15, (const char *)ampk_wasm_s_text + (v >> 4)) : AMPK_OK; }
uint8_t *ampk_wasm_stage(void) { return g_stage; }
uint8_t *ampk_wasm_ctl_buf(uint32_t *cap) { if (cap) *cap = sizeof(ampk_wasm_s_ctl); return ampk_wasm_s_ctl; }
uint8_t *ampk_wasm_image_ingress(uint32_t *cap) { return ampk_wasm_s_ingress(SLAB_SPAN, cap); }
/* Size one package. begin also starts its open, and then out receives the read plan instead of the budget. */
static int admit(int begin, const uint8_t *prefix, uint32_t n, uint64_t size, const ampk_open_opts *o, void *out,
                 uint32_t *gen, ampk_err *e) {
    wasm_prep p;
    ampk_diag d;
    int rc = end(e, ampk_wasm_s_admit(begin, prefix, n, size, (uint32_t *)o, out, gen, (uint32_t *)e));
    if (rc) return rc;
    p.tier = o && o->force_tier ? ampk_find_tier(o->force_tier) : ampk_select_tier(ampk_cpu_detect());
    rc = end(e, ampk_wasm_s_prefix(p.tier && ampk_tier_supported(p.tier, ampk_cpu_detect()),
                                   ampk_validate_prefix(prefix, size, 0, &p.pi, &d)));
    if (rc || (rc = ampk_compute_layout(&p.pi, o, (sizeof(ampk_model) + 63u) & ~63u, ampk_wasm_retained_bytes(),
                                        &p.lay, begin ? &p.b : out, e)) || !begin) return rc;
    int64_t planned = ampk_open_reads((uint8_t *)p.pi.sec, p.pi.count * sizeof(ampk_section), BYTES(&p.lay),
                                      ampk_wasm_s_plan, 3080, ampk_wasm_s_plan + 3080, 1024);
    return end(e, ampk_wasm_s_begin(planned, size, prefix, n, (uint32_t *)o, BYTES(&p), SLAB_SPAN, out, 3080, gen));
}
int ampk_wasm_budget_prefix(const uint8_t *prefix, uint32_t prefix_len, uint64_t file_size, const ampk_open_opts *o,
                            ampk_budget_info *out, ampk_err *e) {
    return admit(0, prefix, prefix_len, file_size, o, out, NULL, e);
}
int ampk_wasm_open_begin(const uint8_t *prefix, uint32_t prefix_len, uint64_t file_size, const ampk_open_opts *o,
                         ampk_wasm_reads *out_reads, uint32_t *out_generation, ampk_err *e) {
    return admit(1, prefix, prefix_len, file_size, o, out_reads, out_generation, e);
}
int ampk_wasm_open_write(uint32_t generation, uint32_t request, uint32_t offset, uint32_t len, ampk_err *e) {
    int64_t v = ampk_wasm_s_write(generation, request, offset, len, g_stage, sizeof(g_stage), SLAB_SPAN);
    if (v >= 0) return end(e, v);
    ampk_model *m = (ampk_model *)(void *)SLAB;
    uint64_t meta_end = m->pi.sec[0].offset + m->pi.sec[0].size;
    int rc = meta_end <= AMPK_PREFIX_BYTES ? AMPK_OK :
        ampk_validate_meta_tail(m->meta_sec + AMPK_META_PREFIX_BYTES, meta_end - AMPK_PREFIX_BYTES,
                                ampk_meta32(&m->pi, AMPK_M_VOCAB), ampk_meta32(&m->pi, AMPK_M_MODEL_KIND), e);
    if (!rc) rc = ampk_validate_loaded_sections(m, SLAB + m->lay.r1_off, meta_end, e);
    if (!rc) rc = end(e, ampk_wasm_s_bulk(SLAB_SPAN));
    if (!rc) rc = ampk_init_roles(m, e);
    return ampk_wasm_s_settle(generation, rc);
}
int ampk_wasm_open_finish(uint32_t generation, uint64_t final_length, ampk_model **out, ampk_err *e) {
    return end(e, ampk_wasm_s_finish(generation, final_length, (uint32_t *)(void *)out));
}
void ampk_wasm_open_abort(uint32_t generation) { ampk_wasm_s_abort(generation); }
void ampk_close(ampk_model *m) { ampk_wasm_s_close((uint8_t *)m); }
/* Perform the effects of one synchronous budget, open or image load. The leaf chooses each from the last status. */
int ampk_wasm_run(struct ampk_wasm_io *io, const ampk_reader *r, const ampk_open_opts *o, void *out, ampk_err *e,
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
        default: return end(e, op);
    }
}
int ampk_budget(const ampk_reader *r, const ampk_open_opts *o, ampk_budget_info *out, ampk_err *e) {
    uint8_t prefix[AMPK_PREFIX_BYTES];
    return ampk_wasm_run(&(ampk_wasm_io){.buf = (size_t)prefix}, r, o, out, e, ampk_wasm_s_step);
}
int ampk_open_reader(const ampk_reader *r, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    return ampk_wasm_run(&(ampk_wasm_io){.kind = 1, .buf = (size_t)g_stage}, r, o, out, e, ampk_wasm_s_step);
}
int ampk_open_fd(int fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    return (void)fd, (void)out, end(e, ampk_wasm_s_unsupported((uint32_t *)o));
}
int ampk_open_path(const char *path, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    return (void)path, ampk_open_fd(-1, o, out, e);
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
