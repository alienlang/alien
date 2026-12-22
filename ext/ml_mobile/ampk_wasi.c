/* AMPK shipped WASI preview1 glue (Sections 7.6, 7.9, 7.11): raw fd_filestat_get + fd_pread
 * imports, two-stage ampk_wasm_open_* driver, and validated raw RGB8 image-ingress reader. Cold (-Os). */
#include "ampk_rt_internal.h"
#if defined(__wasm__) && defined(AMPK_WASI)

#define WASI_ERR(e, c, m) ampk_set_err((e), AMPK_ERR_##c, (m))
typedef struct { uint32_t buf, buf_len; } wasi_iovec;

__attribute__((import_module("wasi_snapshot_preview1"), import_name("fd_filestat_get")))
extern uint32_t wasi_fd_filestat_get(int32_t fd, uint8_t *stat_buf);
__attribute__((import_module("wasi_snapshot_preview1"), import_name("fd_pread")))
extern uint32_t wasi_fd_pread(int32_t fd, const wasi_iovec *iovs, uint32_t iovs_len, uint64_t off, uint32_t *nread);

static int wasi_stat_size(int32_t fd, uint64_t *out_size) {
    uint8_t st[64]; AMPK_MEMSET(st, 0, sizeof(st));
    if (wasi_fd_filestat_get(fd, st) != 0u || st[16] != 4u) return 0; /* 4 == regular_file */
    *out_size = ampk_le64(st + 32u); return 1;
}
static int wasi_pread_exact(int32_t fd, uint64_t off, uint8_t *dst, uint32_t n) {
    for (uint32_t done = 0u, got = 0u; done < n; done += got) {
        wasi_iovec iov = {(uint32_t)(uintptr_t)(dst + done), n - done}; got = 0u;
        if (wasi_fd_pread(fd, &iov, 1u, off + (uint64_t)done, &got) != 0u || !got || got > n - done) return 0;
    }
    return 1;
}
static int wasi_stat_and_hdr(int32_t fd, uint8_t *dst, uint32_t n, uint64_t *fsize,
                             const char *sz_msg, const char *rd_msg, ampk_err *e) {
    if (!wasi_stat_size(fd, fsize) || *fsize < (uint64_t)n) return WASI_ERR(e, FORMAT, sz_msg);
    return wasi_pread_exact(fd, 0u, dst, n) ? AMPK_OK : WASI_ERR(e, FORMAT, rd_msg);
}

int ampk_wasi_open_fd(int32_t fd, const ampk_open_opts *o, ampk_model **out, ampk_err *e) {
    if (out) *out = NULL;
    if (o && o->metal_profile_policy > AMPK_METAL_POLICY_STRICT_ONLY) return WASI_ERR(e, ARG, "unknown metal_profile_policy");
    if (fd < 0 || !out) return WASI_ERR(e, ARG, "invalid WASI fd or output");
    uint8_t *stage = ampk_wasm_stage(); uint64_t fsize = 0u, final_size = 0u;
    int rc = wasi_stat_and_hdr(fd, stage, AMPK_PREFIX_BYTES, &fsize, "invalid WASI package file", "short WASI prefix read", e);
    if (rc != AMPK_OK) return rc;
    static ampk_wasm_reads reads; uint32_t gen = 0u;
    if ((rc = ampk_wasm_open_begin(stage, AMPK_PREFIX_BYTES, fsize, o, &reads, &gen, e)) != AMPK_OK) return rc;
    for (int pass = 0; pass < 2; pass++) {
        for (uint32_t i = 0u; i < reads.count; i++) {
            const ampk_wasm_read_req *rq = &reads.reqs[i];
            if ((rq->stage == AMPK_WASM_STAGE_STRUCT) != (pass == 0)) continue;
            for (uint64_t pos = 0u; pos < rq->length;) {
                uint64_t rem = rq->length - pos;
                uint32_t chunk = (rem > AMPK_WASM_STAGE_BYTES) ? AMPK_WASM_STAGE_BYTES : (uint32_t)rem;
                if (!wasi_pread_exact(fd, rq->offset + pos, stage, chunk)) { rc = WASI_ERR(e, FORMAT, "short WASI fd_pread"); goto fail; }
                if ((rc = ampk_wasm_open_write(gen, rq->id, (uint32_t)pos, chunk, e)) != AMPK_OK) goto fail;
                pos += chunk;
            }
        }
    }
    if (!wasi_stat_size(fd, &final_size)) { rc = WASI_ERR(e, FORMAT, "final WASI filestat failed"); goto fail; }
    return ampk_wasm_open_finish(gen, final_size, out, e);
fail:
    ampk_wasm_open_abort(gen); return rc;
}

/* Section 7.6 validated WASI raw RGB8 image-ingress reader ("AMPKRGB8" + LE u32 w, h + 3*w*h bytes). */
int ampk_wasi_load_image_rgb8(int32_t fd, ampk_model *m, int32_t *out_w, int32_t *out_h, ampk_err *e) {
    if (fd < 0 || !m || !out_w || !out_h) return WASI_ERR(e, ARG, "invalid WASI image args");
    *out_w = *out_h = 0;
    if (!ampk_wasm_is_open_model(m)) return WASI_ERR(e, ARG, "model is not the open WebAssembly model");
    m->wasm_ingress_valid = 0u;
    uint32_t cap = 0u; uint8_t *ing = ampk_wasm_image_ingress(&cap);
    if (!ing || !cap || m->wasm_ingress_ptr != ing) return WASI_ERR(e, UNSUPPORTED, "model has no WebAssembly image ingress buffer");
    uint8_t hdr[16]; uint64_t fsize = 0u;
    int rc = wasi_stat_and_hdr(fd, hdr, 16u, &fsize, "invalid RGB8 image file", "short RGB8 header read", e);
    if (rc != AMPK_OK) return rc;
    if (ampk_le64(hdr) != 0x384247524B504D41ull) return WASI_ERR(e, FORMAT, "bad RGB8 magic");
    uint32_t w = ampk_le32(hdr + 8u), h = ampk_le32(hdr + 12u), max_in = m->wasm_max_input ? m->wasm_max_input : 2048u;
    if (!w || !h || w > max_in || h > max_in) return WASI_ERR(e, FORMAT, "RGB8 dimensions out of max_input bounds");
    uint64_t payload = 3ull * (uint64_t)w * (uint64_t)h;
    if (payload != fsize - 16u || payload > (uint64_t)cap)
        return WASI_ERR(e, FORMAT, "RGB8 payload size mismatch or exceeds ingress capacity");
    if (!wasi_pread_exact(fd, 16u, ing, (uint32_t)payload)) {
        AMPK_MEMSET(ing, 0, (size_t)payload); return WASI_ERR(e, FORMAT, "truncated RGB8 payload read");
    }
    m->wasm_ingress_valid = 1u; *out_w = (int32_t)w; *out_h = (int32_t)h;
    return AMPK_OK;
}
#else
typedef int ampk_wasi_absent;
#endif
